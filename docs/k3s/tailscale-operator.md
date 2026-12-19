# jonuc의 Tailscale Kubernetes Operator

Operator는 로컬 `kubectl`의 API 접속과 Tailnet 전용 Ingress를 담당한다. 아래 명령은 저장소의 `k3s/`에서 PowerShell로 실행한다.

## kubectl 접속

새 기기에서 `tailscale configure kubeconfig tailscale-operator`를 실행하면 컨텍스트 `tailscale-operator.tail2c2b4.ts.net`이 등록된다.

- **연결 실패** — `tag:k8s-operator`의 TCP 443 접근이 필요하다. Operator가 중단된 경우 [SSH 복구 절차](#최초-설치와-복구)를 따른다.
- **권한 오류** — [API 프록시](https://tailscale.com/docs/kubernetes-operator/api-server-access)는 태그가 지정된 기기에 별도 ID를 사용한다. `kubectl auth whoami` 결과를 [관리자 계정](../../k3s/tailscale/clusterrolebinding.yaml)과 대조한다.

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

## OAuth 갱신

[OAuth 자격 증명](../../k3s/tailscale/oauth/sealed-secret.yaml)을 갱신할 때는 클라이언트 ID와 시크릿을 [함께 암호화](kubeseal.md)하고 동기화를 확인한다.

```powershell
kubectl apply -k ./tailscale/oauth
kubectl -n tailscale wait --for=condition=Synced sealedsecret/operator-oauth --timeout=60s
```

## 최초 설치와 복구

새 클러스터에서는 [관리 콘솔 설정](#tailscale-관리-콘솔-설정)을 확인하고 [기존 복호화 키를 복원](kubeseal.md#컨트롤러-설치와-복구)한다. 프록시가 중단된 동안에는 SSH로 OAuth 동기화를 확인한 뒤 Operator를 설치한다.

```powershell
kubectl create namespace tailscale --dry-run=client -o yaml |
  ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml apply -f -
kubectl kustomize ./tailscale/oauth | ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml apply -f -
ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml -n tailscale wait --for=condition=Synced sealedsecret/operator-oauth --timeout=60s
if ($LASTEXITCODE) { throw 'OAuth Secret 동기화에 실패했다.' }
kubectl kustomize ./tailscale | ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml apply -f -
```

업그레이드에 실패하면 `kube-system`의 `helm-install-tailscale-operator` Job 로그와 Helm 릴리스 이력을 확인한다. HelmChart를 삭제하면 릴리스도 제거될 수 있으므로 롤백할 때는 이전 버전과 설정을 복원해 다시 적용한다.

## Ingress 주의사항

[Jellyfin 예시](../../k3s/jellyfin/ingress.yaml)의 ExternalDNS 주석은 Tailnet 주소가 Pi-hole에 등록되는 것을 막는다.

HTTPS 리디렉션은 프록시에서 처리한다. 백엔드는 HTTP 요청을 받으므로 자체적으로 HTTPS 리디렉션을 켜면 루프가 생긴다. ProxyGroup에서 80번 포트 요청이 멈추면 [관련 이슈](https://github.com/tailscale/tailscale/issues/19932)를 확인한다. [Tailscale Ingress 문서](https://tailscale.com/docs/kubernetes-operator/ingress)
