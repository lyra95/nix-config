# zot

`jonuc`의 개인용 OCI 레지스트리다. [내장 웹 UI](https://zot.tail2c2b4.ts.net)와 Docker 클라이언트가 같은 Tailnet HTTPS 주소를 사용한다. zot v2.1.24 Pod 하나와 `local-path` PVC 하나로 동작한다. 웹 UI와 이미지 검색을 활성화했다. [zot 공식 설정 문서](https://zotregistry.dev/v2.1.24/admin-guide/admin-configuration/)

## 사용

웹 UI와 `docker login`에서 사용자 이름 `admin`을 사용한다. 비밀번호는 [SealedSecret](sealed-secret.yaml)에서 복호화된 `zot-auth` Secret의 `initial-password`에 있다. `nix-config/k3s` 디렉터리에서 PowerShell로 클립보드로 복사할 수 있다.

```powershell
$encoded = ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml -n zot get secret zot-auth '-o=jsonpath={.data.initial-password}'
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encoded)) | Set-Clipboard
docker login zot.tail2c2b4.ts.net -u admin
```

이미지 이름은 `zot.tail2c2b4.ts.net/<저장소>:<태그>` 형식이다. 예를 들어 `zot.tail2c2b4.ts.net/tools/alpine:3.23`으로 태그한 뒤 해당 이름으로 push하거나 pull할 수 있다.

## 배포 및 복구

`zot` 네임스페이스를 준비한 뒤 `nix-config/k3s` 디렉터리에서 적용한다. [Sealed Secrets 컨트롤러](../../docs/k3s/kubeseal.md)가 `zot-auth` Secret을 생성한다.

```powershell
kubectl kustomize ./zot |
  ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml apply --dry-run=server -f -
kubectl kustomize ./zot |
  ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml apply -f -
ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml -n zot rollout status deployment/zot
```

새 클러스터에서는 [네임스페이스](namespace.yaml)를 먼저 생성한 뒤 위 명령을 실행한다. 비밀번호를 바꿀 때는 `htpasswd -nB admin`으로 bcrypt 항목을 생성해 `htpasswd`와 `initial-password`를 함께 다시 암호화한다. [Cosmic의 이미지 Pull 인증 정보](../cosmic/sealed-secret.yaml)도 같은 계정이면 함께 갱신한다. PVC나 네임스페이스를 삭제하면 현재 `local-path`의 회수 정책에 따라 이미지 데이터도 삭제된다. PVC의 30Gi는 용량 요청이며 노드 디스크 사용량을 제한하지 않는다. [zot 인증 문서](https://zotregistry.dev/v2.1.24/articles/authn-authz/)
