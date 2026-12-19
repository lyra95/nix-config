# jonuc의 K3s 기본 구성 요소

2026-12-06에 K3s `v1.36.5+k3s1`에서 확인했다. 재구축할 때 CoreDNS, metrics-server, local-path-provisioner, ServiceLB는 K3s 기본 구성을 사용한다. [K3s 기본 구성 요소](https://docs.k3s.io/installation/packaged-components), [Traefik 설치 이력](traefik.md)

## 최초 설치 흔적

CoreDNS와 local-path-provisioner Deployment는 2024-05-26 12:10:00 UTC에, metrics-server Deployment는 그 1초 뒤에 생성됐다. 각각의 AddOn이 같은 시각에 생성됐고, 소스는 모두 K3s 서버의 `/var/lib/rancher/k3s/server/manifests/` 아래에 있다. 확인한 이미지 태그는 현재 버전이다.

| 구성 요소 | AddOn에 기록된 소스 | 현재 이미지 태그 |
| --- | --- | --- |
| CoreDNS | `coredns.yaml` | `1.14.7` |
| metrics-server | `metrics-server/metrics-server-deployment.yaml` 외 Service, APIService, RBAC 매니페스트 | `v0.9.0` |
| local-path-provisioner | `local-storage.yaml` | `v0.0.37` |

## 운영과 재구축에 필요한 설정

- **CoreDNS**는 `kube-system/kube-dns`에서 `10.43.0.10`으로 서비스되고 클러스터 도메인은 `cluster.local`이다. 다른 질의는 CoreDNS 컨테이너의 `/etc/resolv.conf`로 전달한다. `coredns-custom` ConfigMap은 없다. CoreDNS에 별도 전달 규칙이나 존을 추가할 때는 이 ConfigMap을 사용한다. 저장소의 Pi-hole은 별도 DNS 서비스이며, 현재 Corefile에는 Pi-hole을 직접 지정한 전달 규칙이 없다. [CoreDNS 사용자 설정](https://docs.k3s.io/advanced#coredns-custom-configuration-imports)
- **metrics-server**는 `v1beta1.metrics.k8s.io` APIService가 `Available=True`이고, `kubectl top node`에서 `jonuc`의 CPU와 메모리 사용량을 읽을 수 있었다. 재구축 후 메트릭을 읽을 수 없으면 APIService 상태와 kubelet TCP 10250 접근부터 확인한다. [K3s 네트워크 요구 사항](https://docs.k3s.io/installation/requirements#networking)
- **local-path-provisioner**는 기본 StorageClass `local-path`를 제공한다. 정책은 `Delete`, 바인딩 모드는 `WaitForFirstConsumer`, 노드의 기본 저장 경로는 `/var/lib/rancher/k3s/storage`다. 현재 PV와 PVC는 없다. Anki와 Calibre는 Deployment에 지정된 `hostPath`를 직접 쓰므로 재구축 시 해당 호스트 디렉터리의 데이터를 별도로 복원해야 한다. [K3s 로컬 스토리지](https://docs.k3s.io/add-ons/storage#setting-up-the-local-storage-provider)
- **ServiceLB**는 K3s에 내장된 컨트롤러다. LoadBalancer Service마다 `kube-system`에 `svclb-*` DaemonSet을 만들고 노드의 해당 포트를 사용한다. 최초 Traefik용 DaemonSet은 2024-05-26 12:10:54 UTC, Pi-hole용은 2024-06-01 12:03:43 UTC에 생성됐다. 둘 다 현재 `rancher/klipper-lb:v0.4.17`을 실행한다. Traefik은 TCP 80/443, Pi-hole은 TCP 8080과 TCP/UDP 53을 사용한다. 두 서비스의 외부 IP는 노드 `jonuc`의 ExternalIP인 `100.87.197.90`이다. 노드에 ServiceLB 허용 또는 풀 선택 라벨은 없다. 재구축 후 외부 IP가 없으면 노드 주소와 `svclb-*` Pod 상태, 포트 충돌을 확인한다. [K3s ServiceLB](https://docs.k3s.io/networking/networking-services#service-load-balancer)

## 다시 확인할 명령

`ssh jo@jonuc`로 접속해서 실행한다.

```bash
k() { kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml "$@"; }

k -n kube-system get addon coredns local-storage metrics-server-deployment -o yaml
k -n kube-system get deployment coredns metrics-server local-path-provisioner -o wide
k -n kube-system get configmap coredns cluster-dns coredns-custom --ignore-not-found -o yaml
k get apiservice v1beta1.metrics.k8s.io
k top node
k get storageclass local-path -o yaml
k -n kube-system get configmap local-path-config -o yaml
k get pv,pvc -A
k get service -A --field-selector spec.type=LoadBalancer -o wide
k -n kube-system get daemonset -o wide
k get node jonuc -o wide
```
