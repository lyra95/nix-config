# jonuc의 KubeRestic

[84285d3](https://github.com/lyra95/KubeRestic/tree/84285d3/deploy)의 배포 파일을 기준으로 한다. 업데이트할 때는 Linux amd64 이미지를 커밋의 짧은 SHA로 Zot에 푸시하고 `deployment.yaml`의 `&image`를 갱신한다. 같은 커밋의 CLI로 `k3s/`에서 생성 파일을 갱신하고 변경 사항을 검토한 뒤 Git에 포함한다.

```powershell
kuberestic generate crd -o kuberestic/backupplans.generated.yaml
kuberestic generate namespace-rbac -o kuberestic-rbac/rbac.generated.yaml
kuberestic generate plan-rbac -f forgejo/backup/plan.yaml -o forgejo/backup/rbac.generated.yaml
kubectl kustomize kuberestic
kubectl kustomize forgejo
```

## 앱 추가와 권한 관리

1. 앱의 `backup/plan.yaml`에 저장소, rclone 설정 경로와 `passwordSecretRef`를 지정한다. [Sealed Secrets 절차](../../docs/k3s/kubeseal.md)에 따라 앱 네임스페이스의 `backup-password` Secret에 `restic-password` 키를 봉인해 `backup/sealed-secret.yaml`로 저장한다.
2. 위의 Forgejo 예시처럼 계획마다 `plan-rbac`를 실행한다. 앱의 Kustomization에 `namespace`를 지정하고 `backup`을 포함한다. `backup/kustomization.yaml`에서 공통 리소스 `../../kuberestic-rbac`를 네임스페이스당 한 번 포함한다. 앱별 SealedSecret, 생성된 Role과 RoleBinding, BackupPlan도 포함한다. 중지할 워크로드가 없으면 해당 Role과 RoleBinding은 생략한다.
3. 렌더링 결과에서 워커 계정은 앱 네임스페이스에, 컨트롤러 계정은 `kuberestic-system`에 속하는지 확인한다. Deployment 접근 권한은 중지할 대상 이름으로 제한한다. 호스트 파일에 접근할 수 있는 BackupPlan 수정 권한과 워커 계정 사용 권한을 제한한다.
4. 계획 변경 시 권한을 다시 생성하고 불필요해진 파일과 참조를 제거한다. 삭제할 때는 예약을 중지하고 실행 중인 작업이 끝난 뒤 계획과 해당 권한을 제거한다. 네임스페이스의 마지막 계획을 삭제할 때 공통 리소스 참조도 제거한다.

## 배포 전 확인

1. Zot에 익명 읽기 정책을 먼저 반영한다. Zot은 설정 변경 시 Pod를 재생성하므로 이미지 다운로드가 잠시 중단될 수 있다.
2. 업데이트 시 새 CRD를 컨트롤러보다 먼저 적용한다. `kuberestic-system`에서 컨트롤러와 CRD, 웹훅을 준비한다. CRD가 Established이고 컨트롤러가 Ready인지 확인한다. KubeRestic CRD와 웹훅이 준비되면 `kubectl apply -k forgejo`처럼 앱 단위로 적용한다. BackupPlan 승인 시 같은 네임스페이스의 Deployment를 조회하므로 Deployment가 먼저 생성되어야 한다.
3. Forgejo 백업 예약이 활성화되어 있다. 복구 시에는 앱을 적용하기 전에 해당 BackupPlan의 `spec.suspend`를 `true`로 설정하고 복구 검증이 끝나면 예약을 재개한다.

기존 Restic 비밀번호를 유지하고 jonuc의 `/home/jo/.config/rclone/rclone.conf`에 Dropbox를 설정한다. 새 노드에서 복구할 때는 Sealed Secrets 키를 먼저 복원한다. 키와 원격 인증 정보는 Forgejo와 이 백업 저장소에 의존하지 않고 확보할 수 있어야 한다. 기존 저장소를 다시 초기화하지 않는다.

각 앱은 기존 저장소의 비밀번호 값을 유지하되 각 네임스페이스의 Secret을 사용한다. 노드의 rclone 파일은 공용이다. Telegram Secret은 컨트롤러만 마운트한다.

## 작업 제한과 알림

백업, 정리, 검사 Job은 각각 기본 24시간이 지나면 종료된다. 계획의 `spec.jobTimeoutSeconds`로 조정한다. 각 앱은 사전 검증 후 Deployment를 중지하고 읽기 전용으로 마운트한 원본을 직접 백업한다. 원격 업로드와 `restic forget`이 끝나면 앱을 재시작한다. `maxDowntime: 10m`에 도달하면 작업을 중단하고 복구를 시도한다. Pod 종료와 재기동이 지연되면 실제 중단 시간은 10분을 넘을 수 있다.

## 스냅샷 경로와 보존 정책

복원 전에 `restic snapshots`의 경로를 확인한다. 직접 백업의 경로는 `/source`이며, 이전 복사 방식의 백업과 Backrest 이관본은 `/snapshots/<앱>`이다. 아래 복구 절차에서 이전 스냅샷을 사용할 때는 복원 대상 아래의 `source/` 대신 `snapshots/<앱>/`을 사용한다.

`restic forget`은 호스트와 경로별로 일 7개, 주 4개, 월 6개 정책을 적용한다. 새 백업이 늘어도 이전 경로의 스냅샷은 별도 그룹으로 유지된다.

`PlanInvalid`가 오면 `kubectl -n <앱> get bplan <앱> -o yaml`에서 `status.message`를 확인한다. 복구 지연이 계속되면 30분 간격으로 알림이 반복된다. 백업 워커가 종료 코드 90을 반환하면 스냅샷 생성 후 보존 정책 적용이 실패한 것이므로 새 백업을 실행하기 전에 스냅샷 목록을 확인한다.

노드가 꺼져서 작업이 시작되지 않으면 Telegram 알림도 오지 않는다. 전환 후 외부에서 `status.lastBackupTime`을 점검한다.

## Forgejo

[Forgejo 계획](../forgejo/backup/plan.yaml)은 매일 04:00에 `/home/jo/data/forgejo`를 `rclone:dropbox:Backups/forgejo`로 백업한다. 일요일 06:00에 정리하고 07:00에 전체 검사한다. 모두 한국 시간이다. 백업 중에는 Forgejo 접속이 중단된다.

```sh
restic -r rclone:dropbox:Backups/forgejo snapshots --host kuberestic --tag backup-plan=forgejo/forgejo
restic -r rclone:dropbox:Backups/forgejo restore <ID> --verify --target <빈-경로>
```

복원본의 `source/`에서 `gitea/conf/app.ini`와 `gitea/gitea.db`를 확인한다. SQLite의 DB, WAL, SHM은 함께 다룬다. `PRAGMA integrity_check` 결과가 `ok`인지 확인하고 `git/repositories/` 아래 각 저장소에서 `git fsck --full`을 실행한다. `git/lfs/`의 각 파일에 대해 SHA-256 해시가 DB의 `lfs_meta_object.oid`와 일치하는지 확인한다.

운영 복구 시 예약을 일시 정지하고 진행 중인 작업이 끝나면 Deployment를 중지한다. 기존 데이터를 별도 보관한 뒤 소유권과 권한을 유지해 복원본을 `/home/jo/data/forgejo/`로 옮긴다. 재기동 후 `/api/healthz`, 로그인, Git 및 LFS 다운로드를 확인하고 예약을 재개한다.

## Backrest 이관 기록

2026-12-27에 Forgejo 8개의 원본을 유지하면서 KubeRestic 호스트명과 태그를 가진 복사본을 만들었다. Forgejo의 ID 대응표는 jonuc의 `/home/jo/.local/state/kuberestic/forgejo-20261227.ids`에 있다. 기존 Backrest 상태 디렉터리는 `/home/jo/data/backrest`에 보관한다.

일 7개, 주 4개, 월 6개 보존 정책은 호스트가 `kuberestic`이고 해당 계획의 태그가 있는 스냅샷에만 적용된다. 원본이 참조하는 데이터는 prune 후에도 유지된다. 이관을 반복하면 보존 정책으로 정리한 복사본이 다시 생길 수 있다.
