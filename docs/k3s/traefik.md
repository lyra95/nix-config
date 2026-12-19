# jonuc의 Traefik

2026-12-06 확인. Traefik은 K3s가 관리하는 기본 AddOn이다. 앱별 Ingress 매니페스트는 각 앱 디렉터리에 둔다. 확인 시점에 클러스터에 배포된 Ingress는 Anki와 Calibre 두 개였다.

## 설치 근거와 이력

- 2024-05-26 12:10:02 UTC에 `kube-system`의 `AddOn/traefik`, `HelmChart/traefik`, `HelmChart/traefik-crd`가 동시에 생성됐다. CoreDNS AddOn은 그보다 2초 먼저 생성됐다.
- AddOn의 `spec.source`는 `/var/lib/rancher/k3s/server/manifests/traefik.yaml`이다. K3s가 시작할 때 작성하는 기본 매니페스트이며, Helm 컨트롤러는 K3s API 서버의 `/static/charts/`에서 차트를 가져와 설치한다.
- Helm의 첫 Traefik 리비전은 같은 날 12:10:52 UTC에 설치 완료됐다. 차트는 `21.2.1+up21.2.0`, 실제 이미지 태그는 `2.9.10`이었다. 최초 K3s 버전과 설치 명령은 확인하지 못했다.
- Helm 이력상 2024-09-24에 v2.10.5, 2026-02-18에 v2.11.10, 2026-02-27에 v3.6.6으로 올라갔다.
- 확인 시점의 K3s는 `v1.36.5+k3s1`이다. Traefik 차트는 `40.1.5+up40.1.0`이며, 실제 Pod는 `rancher/mirrored-library-traefik:3.7.13`을 실행한다. Helm 이력의 `APP VERSION`은 차트 메타데이터인 `v3.7.1`이고, 실행 버전은 HelmChart의 이미지 태그와 Pod에서 확인한다.

## 재구축과 설정 변경

- K3s 서버에서 기본 Traefik을 활성화한 상태로 설치한 뒤 앱 매니페스트를 적용한다. 기본 IngressClass는 `traefik`이고 현재 Anki와 Calibre가 이 클래스에 의존한다.
- K3s ServiceLB가 Traefik 서비스의 TCP 80/443을 노드에 연결한다. 확인 시점의 외부 IP는 `100.87.197.90`이다.
- 확인 시점에 별도의 `HelmChartConfig`는 없다. 설정을 바꿀 때는 `kube-system/traefik`이라는 `HelmChartConfig`를 별도 매니페스트로 관리한다. K3s가 시작할 때 기본 `traefik.yaml`을 다시 쓰므로 설정 변경은 그 파일 밖에 둔다.

## 다시 확인할 명령

`ssh jo@jonuc`로 접속해서 실행한다.

```bash
kc=/etc/rancher/k3s/k3s.yaml
k() { kubectl --kubeconfig="$kc" "$@"; }

k get nodes
k -n kube-system get addon/traefik -o yaml
k -n kube-system get helmchart/traefik helmchart/traefik-crd -o yaml
k -n kube-system get helmchartconfig
helm --kubeconfig "$kc" -n kube-system history traefik
helm --kubeconfig "$kc" -n kube-system history traefik-crd
k -n kube-system get pods -l app.kubernetes.io/name=traefik -o wide
k -n kube-system get deployment/traefik -o jsonpath='{.spec.template.spec.containers[*].image}{"\n"}'
k -n kube-system get service/traefik
k get ingressclass
k get ingress -A
```

공식 문서: [Traefik Ingress Controller](https://docs.k3s.io/networking/networking-services#traefik-ingress-controller), [K3s Helm](https://docs.k3s.io/add-ons/helm), [K3s v1.36.5 릴리스 노트](https://docs.k3s.io/release-notes/v1.36.X#release-v1365k3s1).
