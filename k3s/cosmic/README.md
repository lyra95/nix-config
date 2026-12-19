# Cosmic

[Cosmic의 Compose](https://github.com/P0nk/Cosmic/blob/fec53bc7714dc0f1ae3f50b2986cdf2727e0912a/docker-compose.yml)를 `jonuc`용 Kustomize 구성으로 옮겼다. 서버는 zot에 푸시한 `cosmic:fec53bc77`의 다이제스트와 이미지에 들어 있는 `scripts/`, `wz/`를 사용한다. [config.yaml](config.yaml)은 ConfigMap으로 만들어 `/opt/server/config.yaml`에 마운트한다. 설정 파일을 수정하고 Kustomize를 다시 적용하면 새 ConfigMap으로 Pod가 교체된다.

단일 복제본 StatefulSet에서 Cosmic과 MySQL 8.4를 같은 Pod에 둔다. MySQL은 사이드카로 먼저 시작해 `cosmic` DB와 계정을 초기화한다. DB 접속이 확인되면 Cosmic이 시작되어 스키마를 마이그레이션한다. Cosmic은 `127.0.0.1:3306`으로 접속하고, MySQL 데이터는 StatefulSet의 10Gi `local-path` PVC에 저장된다. Pod를 교체할 때 Cosmic과 MySQL이 함께 재시작된다. [Kubernetes 사이드카 문서](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/) · [MySQL 컨테이너 문서](https://hub.docker.com/_/mysql)

게임 서버에는 `jonuc`의 LAN IPv4 `192.168.1.194`로 접속한다. K3s ServiceLB가 로그인 TCP 8484와 채널 TCP 7575–7577을 노드에서 같은 번호로 연다. [K3s ServiceLB 문서](https://docs.k3s.io/networking/networking-services#how-servicelb-works)

## 최초 배포

`nix-config/k3s` 디렉터리에서 PowerShell로 네임스페이스를 먼저 적용한다.

```powershell
$cluster = @('jo@jonuc', 'kubectl', '--kubeconfig=/etc/rancher/k3s/k3s.yaml')
Get-Content -Raw cosmic/namespace.yaml | ssh @cluster apply -f -
```

Cosmic의 `DB_PASS`와 MySQL 사이드카의 `MYSQL_PASSWORD`는 `1234`다. MySQL의 `root` 계정도 이 값을 사용한다. 이미지 Pull에 사용하는 `zot-pull`은 [SealedSecret](sealed-secret.yaml)으로 배포한다. [Sealed Secrets 컨트롤러](../../docs/k3s/kubeseal.md)가 먼저 실행 중이어야 한다. zot 로그인 정보를 변경할 때는 `kubernetes.io/dockerconfigjson` 타입과 `.dockerconfigjson` 키를 유지해 다시 암호화한다.

```powershell
kubectl kustomize ./cosmic | ssh @cluster apply --dry-run=server -f -
kubectl kustomize ./cosmic | ssh @cluster apply -f -
ssh @cluster -n cosmic rollout status statefulset/cosmic --timeout=5m
ssh @cluster -n cosmic logs cosmic-0 -c cosmic --tail=30

$ipv4 = '192.168.1.194'
8484, 7575, 7576, 7577 | ForEach-Object { Test-NetConnection -ComputerName $ipv4 -Port $_ }
```

Cosmic용 GMS v83 클라이언트 실행 파일의 사본을 HxD로 열어 가이드에 나온 접속 주소 세 곳에 `192.168.1.194`를 입력한다. 게임 클라이언트에서 로그인과 채널 이동을 확인한다. `jonuc`의 LAN 주소가 바뀌면 [config.yaml](config.yaml)의 `HOST`, `LANHOST`, `LOCALHOST`와 클라이언트 접속 주소를 갱신한다. [Cosmic 클라이언트 안내](https://github.com/P0nk/Cosmic-client#edit-client-ip)

MySQL 비밀번호는 빈 PVC에서 초기화할 때 설정된다. 기존 PVC를 복원할 때는 `config.yaml`과 StatefulSet의 비밀번호를 해당 DB의 계정에 맞춘다.
