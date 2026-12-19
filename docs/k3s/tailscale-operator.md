# jonuc의 Tailscale Kubernetes Operator

`jonuc`의 Tailscale Kubernetes Operator는 앱별 Ingress에 Tailnet 내부 HTTPS 주소를 제공하고 Kubernetes API 요청을 프록시한다.

## Tailscale 관리 콘솔 설정

[Access controls](https://console.tailscale.com/admin/acls/file)의 `tagOwners`에 아래 두 항목이 있다. Operator는 `tag:k8s-operator`로 등록되고, 이 태그가 소유한 `tag:k8s`를 Ingress 프록시에 부여한다.

```json
{
  "tagOwners": {
    "tag:k8s-operator": [],
    "tag:k8s": ["tag:k8s-operator"]
  }
}
```

[Trust credentials](https://console.tailscale.com/admin/settings/trust-credentials)에 Operator 전용 OAuth 클라이언트가 있다. 콘솔의 권한과 태그 설정은 다음과 같다.

| 콘솔 메뉴 | 권한 | Add tags |
| --- | --- | --- |
| General → Services | Write | `tag:k8s-operator` |
| Devices → Core | Write | `tag:k8s-operator` |
| Keys → Auth Keys | Write | `tag:k8s-operator` |

Tailnet에서 MagicDNS와 HTTPS 인증서를 사용한다. [Operator 공식 문서](https://tailscale.com/docs/kubernetes-operator/install-operator)

## Operator 배포와 업데이트

Operator는 `tailscale` 네임스페이스의 `operator-oauth` Secret에서 `client_id`와 `client_secret`을 읽는다. [OAuth SealedSecret](../../k3s/tailscale/oauth/sealed-secret.yaml)은 HelmChart가 있는 `kube-system`과 네임스페이스가 달라 별도로 배포한다. [Sealed Secrets 컨트롤러](kubeseal.md)와 기존 복호화 키가 먼저 준비되어야 한다.

OAuth 자격 증명을 갱신할 때는 두 키를 함께 암호화하고 다음 명령으로 적용한다.

```powershell
kubectl apply -k ./tailscale/oauth
kubectl -n tailscale wait --for=condition=Synced sealedsecret/operator-oauth --timeout=60s
```

`nix-config/k3s` 디렉터리에서 [HelmChart](../../k3s/tailscale/helmchart.yaml)와 [관리자 권한 바인딩](../../k3s/tailscale/clusterrolebinding.yaml)을 함께 적용한다.

```powershell
kubectl apply -k ./tailscale
```

최초 배포 시 또는 Operator 장애로 API 프록시에 연결할 수 없을 때는 SSH로 적용한다. 처음에는 `tailscale` 네임스페이스를 만든 뒤 OAuth 동기화를 확인하고 Operator를 설치한다.

```powershell
kubectl create namespace tailscale --dry-run=client -o yaml |
  ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml apply -f -
kubectl kustomize ./tailscale/oauth | ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml apply -f -
ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml -n tailscale wait --for=condition=Synced sealedsecret/operator-oauth --timeout=60s
if ($LASTEXITCODE) { throw 'OAuth Secret 동기화에 실패했다.' }
kubectl kustomize ./tailscale | ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml apply -f -
```

업그레이드에 실패하면 `kube-system`의 `helm-install-tailscale-operator` Job 로그와 Helm 릴리스 이력을 확인한다. HelmChart를 삭제하면 릴리스도 제거될 수 있으므로 롤백할 때는 이전 버전과 설정을 복원해 다시 적용한다.

## kubectl 접속

클라이언트에서 Operator(`tag:k8s-operator`)의 TCP 443 포트에 접근할 수 있어야 한다. [API 프록시](https://tailscale.com/docs/kubernetes-operator/api-server-access)는 Tailscale 사용자로 Kubernetes API를 호출한다. [ClusterRoleBinding](../../k3s/tailscale/clusterrolebinding.yaml)에 지정한 계정으로 로그인한 개인 기기에는 클러스터 전체 관리 권한이 부여된다. 태그가 지정된 기기는 별도 ID를 사용한다.

Tailscale에 연결한 기기에서 첫 번째 명령으로 로컬 kubeconfig에 컨텍스트를 추가하고 선택한다. 현재 컨텍스트가 `tailscale-operator.tail2c2b4.ts.net`인지, 사용자 이름이 관리자 계정과 일치하는지 확인한다.

```powershell
tailscale configure kubeconfig tailscale-operator
kubectl config current-context
kubectl auth whoami
kubectl auth can-i '*' '*' --all-namespaces
kubectl get nodes
```

Operator가 재시작하는 동안에는 프록시 연결이 끊길 수 있다. 연결이 복구되지 않으면 SSH로 배포 상태를 확인한다.

```powershell
ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml -n tailscale rollout status deployment/operator
```

## 앱별 Tailscale Ingress

앱의 Kustomize 구성에 아래 예시처럼 Ingress를 추가한다. Ingress와 대상 Service는 같은 네임스페이스에 둔다.

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-app-tailnet
  annotations:
    external-dns.kubernetes.io/controller: tailscale
    tailscale.com/http-redirect: "true"
spec:
  ingressClassName: tailscale
  tls:
    - hosts:
        - my-app
  defaultBackend:
    service:
      name: my-app
      port:
        name: http
```

- `tls.hosts`에는 Tailnet에서 사용할 짧은 이름을 넣는다. Operator가 MagicDNS 이름과 HTTPS 인증서를 관리한다.
- `defaultBackend.service`는 앱의 Service 이름과 포트 이름을 참조한다.
- `external-dns.kubernetes.io/controller: tailscale`은 이 Ingress를 ExternalDNS의 Pi-hole 동기화 대상에서 제외한다.
- `tailscale.com/http-redirect: "true"`는 프록시의 80번 포트에서 HTTPS로 `301` 리디렉션을 보낸다. 백엔드로는 계속 HTTP로 전달하므로 백엔드가 자체 HTTPS 리디렉션을 하면 루프가 생긴다. ProxyGroup Ingress에서는 80번 요청이 멈추는 [이슈](https://github.com/tailscale/tailscale/issues/19932)가 열려 있다.

배포 예시는 [Jellyfin의 Ingress](../../k3s/jellyfin/ingress.yaml)다. 다른 앱도 각 Ingress에 원하는 이름을 지정하고, 실제 접속 주소는 `kubectl get ingress`의 `ADDRESS`에서 확인한다. [Tailscale Ingress 문서](https://tailscale.com/docs/kubernetes-operator/ingress)

[Anki](../../k3s/anki/kustomization.yaml)와 [Calibre](../../k3s/calibre/kustomization.yaml)는 Traefik과 Tailscale을 함께 사용한다. 두 앱의 Kustomize 구성에는 Traefik용 `ingress-old.yaml`과 Tailscale용 `ingress.yaml`이 모두 포함된다.
