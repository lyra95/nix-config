# jonuc의 KubeRestic

[cda9c08](https://github.com/lyra95/KubeRestic/tree/cda9c08/deploy)의 배포 파일을 기준으로 한다. 업데이트할 때는 Linux amd64 이미지를 커밋의 짧은 SHA로 Zot에 푸시하고, `deployment.yaml`의 `&image`와 해당 이미지의 `crd` 출력인 `backupplans.generated.yaml`을 함께 갱신한다.

각 앱의 Kustomization에 `backup.yaml`이 포함된다. `k3s/`에서 다음 경로를 확인한다.

```powershell
kubectl kustomize zot
kubectl kustomize kuberestic
kubectl kustomize forgejo
```

## 배포 전 확인

1. Zot에 익명 읽기 정책을 먼저 반영한다. Zot은 설정 변경 시 Pod를 재생성하므로 이미지 다운로드가 잠시 중단될 수 있다.
4. 세 앱의 백업 예약이 모두 활성화되어 있다. 복구 시에는 앱을 적용하기 전에 해당 BackupPlan의 `spec.suspend`를 `true`로 설정하고 복구 검증이 끝나면 예약을 재개한다.

기존 Restic 비밀번호를 유지하고 jonuc의 `/home/jo/.config/rclone/rclone.conf`에 Dropbox와 OneDrive를 설정한다. 새 노드에서 복구할 때는 Sealed Secrets 키를 먼저 복원한다. 키와 원격 인증 정보는 Forgejo와 이 백업 저장소에 의존하지 않고 확보할 수 있어야 한다. 기존 저장소를 다시 초기화하지 않는다.

워커는 공유 Secret에서 Restic 비밀번호만 읽고 jonuc의 rclone 파일을 사용한다. Telegram Secret은 컨트롤러만 마운트한다. 계획 작성자는 호스트 파일에 접근할 수 있으므로 BackupPlan 수정 권한과 워커 계정 사용 권한을 제한한다.

## 워커 권한

신규 앱은 중앙 `rbac.yaml`에 해당 네임스페이스의 컨트롤러 RoleBinding을 추가하고 허용할 Deployment 이름을 확인한다. 공유 비밀번호가 필요하면 `kuberestic-credentials` RoleBinding에 그 네임스페이스의 `kuberestic-worker.<계획명>` 계정을 추가한다. `deployment.yaml`의 `MANAGED_WORKER_NAMESPACES`에도 네임스페이스를 추가한다. 컨트롤러를 배포한 뒤 앱의 BackupPlan을 적용한다.

계획 삭제 시 워커 계정과 RoleBinding은 함께 삭제된다. 공유 비밀번호 접근 권한은 중앙에서 직접 제거한다. 이름을 재사용하기 전에 기존 권한을 확인한다.

수동 계정으로 되돌릴 때는 먼저 예약을 일시 정지하고 진행 중인 작업이 끝날 때까지 기다린다. KubeRestic 배포 버전의 `deploy/worker/rbac.yaml`을 앱 네임스페이스에 적용한다. 중앙 컨트롤러 권한은 유지하고 `kuberestic-credentials` RoleBinding에 해당 네임스페이스의 `kuberestic-worker` 계정을 추가한다. 해당 네임스페이스를 `MANAGED_WORKER_NAMESPACES`에서 `ROLLBACK_WORKER_NAMESPACES`로 옮긴다. `status.managedWorker`가 false이고 CronJob이 수동 계정을 사용하는지 확인한 뒤 롤백 설정과 기존 계획별 계정의 공유 권한을 제거하고 예약을 재개한다.

## 작업 제한과 알림

백업, 정리, 검사 Job은 각각 기본 24시간이 지나면 종료된다. 계획의 `spec.jobTimeoutSeconds`로 조정한다. 세 앱은 사전 검증 후 Deployment를 중지하고 읽기 전용으로 마운트한 원본을 직접 백업한다. 원격 업로드와 `restic forget`이 끝나면 앱을 재시작한다. `maxDowntime: 10m`에 도달하면 작업을 중단하고 복구를 시도한다. Pod 종료와 재기동이 지연되면 실제 중단 시간은 10분을 넘을 수 있다.

## 스냅샷 경로와 보존 정책

복원 전에 `restic snapshots`의 경로를 확인한다. 직접 백업의 경로는 `/source`이며, 이전 복사 방식의 백업과 Backrest 이관본은 `/snapshots/<앱>`이다. 아래 복구 절차에서 이전 스냅샷을 사용할 때는 복원 대상 아래의 `source/` 대신 `snapshots/<앱>/`을 사용한다.

`restic forget`은 호스트와 경로별로 일 7개, 주 4개, 월 6개 정책을 적용한다. 새 백업이 늘어도 이전 경로의 스냅샷은 별도 그룹으로 유지된다.

`PlanInvalid`가 오면 `kubectl -n <앱> get bplan <앱> -o yaml`에서 `status.message`를 확인한다. 복구 지연이 계속되면 30분 간격으로 알림이 반복된다. 백업 워커가 종료 코드 90을 반환하면 스냅샷 생성 후 보존 정책 적용이 실패한 것이므로 새 백업을 실행하기 전에 스냅샷 목록을 확인한다.

노드가 꺼져서 작업이 시작되지 않으면 Telegram 알림도 오지 않는다. 전환 후 외부에서 `status.lastBackupTime`을 점검한다.

## Forgejo

[Forgejo 계획](../forgejo/backup.yaml)은 매일 04:00에 `/home/jo/data/forgejo`를 `rclone:dropbox:Backups/forgejo`로 백업한다. 일요일 06:00에 정리하고 07:00에 전체 검사한다. 모두 한국 시간이다. 백업 중에는 Forgejo 접속이 중단된다.

```sh
restic -r rclone:dropbox:Backups/forgejo snapshots --host kuberestic --tag backup-plan=forgejo/forgejo
restic -r rclone:dropbox:Backups/forgejo restore <ID> --verify --target <빈-경로>
```

복원본의 `source/`에서 `gitea/conf/app.ini`와 `gitea/gitea.db`를 확인한다. SQLite의 DB, WAL, SHM은 함께 다룬다. `PRAGMA integrity_check` 결과가 `ok`인지 확인하고 `git/repositories/` 아래 각 저장소에서 `git fsck --full`을 실행한다. `git/lfs/`의 각 파일에 대해 SHA-256 해시가 DB의 `lfs_meta_object.oid`와 일치하는지 확인한다.

운영 복구 시 예약을 일시 정지하고 진행 중인 작업이 끝나면 Deployment를 중지한다. 기존 데이터를 별도 보관한 뒤 소유권과 권한을 유지해 복원본을 `/home/jo/data/forgejo/`로 옮긴다. 재기동 후 `/api/healthz`, 로그인, Git 및 LFS 다운로드를 확인하고 예약을 재개한다.

## Backrest 이관 기록


일 7개, 주 4개, 월 6개 보존 정책은 호스트가 `kuberestic`이고 해당 계획의 태그가 있는 스냅샷에만 적용된다. 원본이 참조하는 데이터는 prune 후에도 유지된다. 이관을 반복하면 보존 정책으로 정리한 복사본이 다시 생길 수 있다.
