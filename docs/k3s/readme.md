# jonuc의 K3s 운영 가이드

로컬 `kubectl`은 Tailscale Operator를 통해 `jonuc`에 접속한다. 매니페스트 경로는 저장소의 `k3s/` 기준이다.

| 작업 | 시작할 곳 |
| --- | --- |
| 새 기기에서 접속하거나 API 연결 복구 | [kubectl 접속](tailscale-operator.md#kubectl-접속) |
| 앱 수정 및 배포 | [매니페스트 작성 규칙](../coding-style/k3s.md) · [DNS 변경](#dns-변경) |
| 비밀번호 또는 인증 키 변경 | [앱 Secret 생성과 변경](kubeseal.md#앱-secret-생성과-변경) · [Operator OAuth 갱신](tailscale-operator.md#oauth-갱신) |
| 레지스트리와 게임 서버 운영 | [zot 로그인과 비밀번호 변경](../../k3s/zot/README.md) · [Cosmic 배포와 접속](../../k3s/cosmic/README.md) |
| 서버 교체 또는 장애 대응 | [클러스터 복구](#클러스터-복구) · [증상별 점검](#증상별-점검) |
| Anki, Calibre, Forgejo 백업과 복원 | [KubeRestic 운영 가이드](../../k3s/kuberestic/README.md) |

## DNS 변경

Pi-hole과 ExternalDNS의 공통 네임스페이스는 [상위 Kustomization](../../k3s/dns/kustomization.yaml)에서 지정하므로 항상 `./dns`에서 빌드한다.

- 레코드가 반영되지 않으면 `kubectl -n dns logs deployment/external-dns --tail=50`을 확인하고 `pi-hole-external`의 외부 IP로 직접 질의한다.
- [Tailnet 전용 Ingress](tailscale-operator.md#ingress-주의사항)는 Pi-hole 동기화 대상에서 제외한다.

## 클러스터 복구

`jonuc`은 CoreDNS, metrics-server, local-path-provisioner, ServiceLB, Traefik을 K3s 기본 구성으로 사용한다. 기본 IngressClass는 `traefik`이다.

- **데이터** — 앱별 `hostPath`와 `local-path` PVC는 복원 경로가 다르다. PVC의 기본 저장 경로는 `/var/lib/rancher/k3s/storage`이며 회수 정책은 `Delete`다.
- **API 접속** — [기존 Sealed Secrets 키](kubeseal.md#컨트롤러-설치와-복구)를 복원해야 Operator의 OAuth 자격 증명을 복호화할 수 있다. 일반 빌드와 diff 출력에는 개인키가 포함될 수 있다. 프록시가 준비되기 전에는 [SSH로 Operator를 설치](tailscale-operator.md#최초-설치와-복구)한다.
- **Cosmic** — [zot](../../k3s/zot/README.md)에 서버 이미지가 있어야 한다. 기존 MySQL PVC를 복원한다면 [DB 계정 설정](../../k3s/cosmic/README.md#배포와-복구)도 맞춘다.

## 증상별 점검

프록시가 끊겼다면 `ssh jo@jonuc`로 접속해 아래 명령의 `kubectl` 대신 `kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml`을 사용한다.

| 증상 | 먼저 확인할 내용 |
| --- | --- |
| Pod에서 이름 해석 실패 | `kubectl -n kube-system get configmap coredns -o yaml`로 전달 대상을 확인한다. 기존 CoreDNS는 Pi-hole을 직접 지정하지 않고 컨테이너의 `/etc/resolv.conf`를 사용했다. [사용자 설정](https://docs.k3s.io/advanced#coredns-custom-configuration-imports)은 `coredns-custom`에 둔다. |
| LoadBalancer 외부 IP 누락 | ServiceLB가 만든 `kube-system`의 `svclb-*` Pod가 노드의 다른 프로세스와 같은 포트를 사용하는지 확인한다. |
| Traefik 설정이 재시작 후 사라짐 | K3s는 시작할 때 기본 `traefik.yaml`을 다시 쓴다. 변경 사항은 별도의 [HelmChartConfig](https://docs.k3s.io/add-ons/helm)로 `kube-system/traefik`에 적용한다. |
| Traefik 버전이 Helm 이력과 다름 | Helm의 `APP VERSION`은 차트 메타데이터다. 실제 이미지는 `kubectl -n kube-system get pods -l app.kubernetes.io/name=traefik -o jsonpath='{.items[*].spec.containers[*].image}'`로 확인한다. |
