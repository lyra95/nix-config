# Backblaze B2

[Backblaze 콘솔](https://secure.backblaze.com/app_keys.htm)에서 마운트할 버킷에만 접근할 수 있는 Application Key를 발급한다. 조회만 필요하면 Read Only, 업로드도 필요하면 Read and Write를 선택한다.

`jonuc`의 `~/.config/rclone/rclone.conf`에 아래 두 섹션을 추가한다. `account`에는 발급받은 키의 ID를 넣는다. 실제 키와 버킷 이름은 NAS에만 보관한다.

```ini
[b2]
type = b2
account = <applicationKeyId>
key = <applicationKey>

[backblaze]
type = alias
remote = b2:<bucket-name>
```

`backblaze:`는 지정한 버킷의 루트를 가리킨다. Home Manager 설정을 적용한 뒤 확인한다.

```bash
rclone lsf backblaze:
systemctl --user restart rclone-mount:@backblaze.service
mountpoint ~/Cloud/Backblaze
```
