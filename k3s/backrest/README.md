# jonuc의 Backrest

명령은 저장소의 `k3s/`에서 실행한다. 세 Plan은 같은 Restic 비밀번호를 사용하며 각 저장소에서 성공한 날짜 7개, 주 4개, 월 6개에 해당하는 스냅샷을 함께 보존한다. 시간은 한국 시간 기준이다.

| Plan | Restic 저장소 | 매일 백업 | 미사용 데이터 정리 | 전체 검사 |
|---|---|---|---|---|
| Forgejo | `rclone:dropbox:Backups/forgejo` | 04:00 | 일요일 06:00 | 일요일 07:00 |
| Anki | `rclone:dropbox:Backups/anki` | 04:30 | 월요일 06:00 | 월요일 07:00 |
| Calibre | `rclone:onedrive:Backups/calibre` | 05:00 | 화요일 06:00 | 화요일 07:00 |

전체 검사는 서비스를 중지하지 않고 저장소 구조와 각 원격의 모든 Restic 데이터 팩을 읽어 무결성을 확인한다.

## 배포

Forgejo, Anki, Calibre의 네임스페이스와 데이터 디렉터리, Sealed Secrets 컨트롤러를 먼저 준비한다. 새 노드에서는 [기존 키 복구 절차](../../docs/k3s/kubeseal.md)를 따른다. `sealed-secret.yaml`과 이 파일을 복호화할 개인키는 Forgejo나 이 백업을 거치지 않고도 구할 수 있어야 한다. 기존 Restic 저장소를 사용할 때 Restic 비밀번호를 새로 생성하지 않는다.

```powershell
if ((kubectl config current-context) -ne 'tailscale-operator.tail2c2b4.ts.net') { throw '컨텍스트 확인 필요' }
ssh jo@jonuc 'sudo install -d -m 700 /home/jo/data/backrest'
kubectl apply -f backrest/namespace.yaml
kubectl apply -f backrest/rbac/
kubectl apply -k backrest
kubectl -n backrest rollout status deployment/backrest
```

RBAC는 대상 앱 네임스페이스에 속하므로 Backrest의 Kustomize 루트와 따로 적용한다. [관리 화면](https://backrest.tail2c2b4.ts.net)에 `jo`로 로그인한다. 아래 명령은 관리자 비밀번호를 화면에 출력하지 않고 클립보드에 복사한다.

```powershell
$value = kubectl -n backrest get secret backrest -o jsonpath='{.data.admin-password}'
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($value)) | Set-Clipboard
```

배포 전에 jonuc의 `/home/jo/.config/rclone/rclone.conf`에 `dropbox:`와 `onedrive:`를 설정하고 `rclone lsf dropbox:Backups/ --dirs-only`와 `rclone lsf onedrive:Backups/ --dirs-only`로 기존 저장소 접근을 확인한다. Calibre Restic 저장소는 `rclone:onedrive:Backups/calibre`에 이미 옮겨져 있어야 한다. 새 노드에서는 기존 Dropbox와 OneDrive 계정에 다시 인증해야 한다. Backrest는 설정 파일 하나를 읽기 전용으로 마운트한다. 파일에 등록된 모든 원격의 인증 정보를 읽을 수 있으므로 Pod 접근 권한을 제한한다. 읽기 전용은 설정 파일에만 적용되며 원격 데이터는 변경할 수 있다.

운영 설정은 `config.json`에서 변경한다. UI에서는 실행, 기록 확인, 복원을 할 수 있다. 호스트에서 rclone 설정 파일을 교체하거나 Secret을 변경하면 `kubectl -n backrest rollout restart deployment/backrest`를 실행한다. 파일 단위 마운트는 교체 이전 파일을 계속 참조할 수 있다.

원격 액세스 토큰이 만료되면 rclone이 갱신한 토큰을 메모리에서 사용한다. 읽기 전용 마운트라 파일에 갱신 결과를 저장할 때 경고가 발생할 수 있다. 스냅샷 조회까지 실패하면 호스트의 해당 원격 인증을 확인하고 Backrest를 재시작한다.

## 동작과 장애 대응

- Plan의 시작 Hook은 `forgejo.sh`, `anki.sh` 또는 `calibre.sh`를 실행한다. 각 스크립트가 앱별 필수 파일과 디렉터리를 확인한 후 공통 스크립트 `prepare-backup.sh`를 호출한다. 원본 검증이 실패하면 앱을 중지하지 않는다.
- 공통 스크립트는 대상 앱만 1개에서 0개로 축소하고 Pod가 사라지면 읽기 전용 원본을 `/snapshots/<app>`으로 복사한다. 즉시 1개로 복구하고 rollout을 확인한 후 Restic이 복사본을 각 원격으로 전송한다. 임시 복사본은 다음 실행에서 교체되며 Pod를 삭제하면 사라진다.
- Calibre는 `/home/jo/data/calibre/config` 전체를 보존한다. 도서 파일, `Calibre Library/metadata.db`, Calibre-Web Automated의 `cwa/app.db`와 `cwa/cwa.db`를 확인한 뒤 복사하는 동안 데스크톱과 웹 서비스를 함께 중지한다. 자동 가져오기 대기 폴더인 `/home/jo/data/calibre/ingest`는 백업에서 제외한다.
- Anki는 `/home/jo/data/anki`의 컬렉션과 미디어를 함께 보존한다. 복사 및 Pod 초기화 동안 동기화가 중단된다. 재시작할 때 init 컨테이너가 Anki를 설치하므로 패키지 다운로드가 가능해야 한다.
- `prepare-backup.sh`는 앱 중지 전에 `/state/restart-<namespace>.<app>` 파일을 만든다. 복사 성공 여부와 관계없이 `restart-pending.sh`를 호출해 해당 앱을 재시작한다. rollout이 성공한 뒤에만 표시 파일을 삭제한다.
- Backrest 기동 시 `restart-pending.sh`가 남은 표시 파일을 모두 처리한다. 기존 `/state/restart-forgejo-forgejo`도 인식한다. 복구가 막히면 백업 작업이 멈췄는지 확인하고 `kubectl -n forgejo scale deployment/forgejo --replicas=1`로 복구한다.
- 작업 오류와 스냅샷 경고는 Telegram으로 보낸다. 노드나 Backrest 자체가 꺼져 실행하지 못한 작업은 외부 모니터가 있어야 감지할 수 있다.

## 복원

UI에서 스냅샷을 고르고 별도 경로에 복원한다. CLI로 확인할 때도 매번 빈 임시 경로를 쓴다. 아래 명령에서 `-r` 다음 값은 표의 대상별 Restic 저장소로 바꾼다.

```powershell
kubectl -n backrest exec deployment/backrest -c backrest -- restic -r rclone:dropbox:Backups/forgejo --password-file /secrets/restic-password snapshots
kubectl -n backrest exec deployment/backrest -c backrest -- sh -ec 'dir=$(mktemp -d); echo "$dir"; restic -r rclone:dropbox:Backups/forgejo --password-file /secrets/restic-password restore latest --verify --target "$dir"'
```

복원된 데이터는 임시 경로의 `snapshots/forgejo/`에 있다. 운영 복구 시 예약 작업을 일시 정지하고 Forgejo Pod를 중지한 후 기존 데이터를 별도 보관한다. 복원본을 소유권과 권한을 유지해 jonuc의 `/home/jo/data/forgejo/`에 옮긴다. SQLite의 DB, WAL, SHM 파일을 한 세트로 취급한다. Forgejo를 다시 시작하고 로그인과 Git 및 LFS 다운로드를 확인한 뒤 예약을 재개한다.

Anki는 동기화를 중지하고 기존 데이터를 따로 보관한 뒤 `snapshots/anki/` 전체를 `/home/jo/data/anki/`에 복원한다. 계정별 컬렉션과 미디어를 같은 시점으로 복구한다. Anki Pod를 다시 시작한 후 클라이언트에서 동기화 방향을 확인한다.

Calibre는 예약 작업과 Deployment를 중지하고 기존 데이터를 별도 보관한 뒤 `snapshots/calibre/`의 내용을 숨김 파일과 권한까지 포함해 `/home/jo/data/calibre/config/`에 복원한다. 도서와 `cwa/`를 같은 시점으로 복원한다. 자동 가져오기 폴더는 빈 디렉터리로 준비한다. 재시작 후 데스크톱의 서재와 웹 로그인, 다운로드를 확인한다. 전환 전 스냅샷은 [Calibre 전환 절차](../calibre/README.md)를 따른다.

## 서비스 추가

대상별로 `rbac/`의 Role과 RoleBinding, 읽기 전용 원본 마운트, Plan을 추가한다. 앱별 검증을 `<app>.sh`에 작성하고 `kustomization.yaml`의 ConfigMap에 등록한 다음 Plan의 시작 Hook에서 호출한다. `prepare-backup.sh <namespace> <app>`은 단일 복제본 Deployment와 같은 이름의 `app` 라벨을 전제로 한다. 기동 시 복구 대상은 표시 파일에서 자동으로 찾는다. 별도 저장소를 쓸 때는 저장 경로와 알림 문구도 구분한다.
