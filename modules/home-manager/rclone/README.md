# rclone

`jonuc`에서만 자동 마운트한다. `home`과 `work`에는 rclone만 설치한다.

| Remote | 마운트 경로 |
| --- | --- |
| [gdrive](docs/gdrive.md) | `~/Cloud/GoogleDrive` |
| [dropbox](docs/dropbox.md) | `~/Cloud/Dropbox` |
| [onedrive](docs/onedrive.md) | `~/Cloud/OneDrive` |
| [icloud](docs/icloud.md) | `~/Cloud/iCloud` |
| [mybox](docs/mybox.md) | `~/Cloud/MYBOX` |
| [backblaze](docs/backblaze.md) | `~/Cloud/Backblaze` |

## NAS 로컬 설정

`jo` 사용자의 `~/.config/rclone/rclone.conf`에 계정 설정과 갱신된 토큰을 보관한다.
기존 파일이 있으면 그대로 사용한다. 파일 권한은 `600`으로 유지하고 Git에 추가하지 않는다.
Home Manager는 마운트 서비스만 관리하며 VFS 디스크 캐시는 끈다.

## 최초 설정 또는 파일 유실 시 복구

브라우저 인증이 필요한 드라이브는 Windows에서 SSH 터널로 접속한다. [iCloud Drive](docs/icloud.md)는 일반 SSH 접속으로 설정할 수 있다.

```powershell
ssh -L 53682:127.0.0.1:53682 jo@jonuc
```

NAS의 저장소 루트에서 [설정 예시](rclone.conf.example)를 복사한다. 기존 파일은 덮어쓰지 않는다.

```bash
mkdir -p -m 700 ~/.config/rclone
(umask 077; cp -n modules/home-manager/rclone/rclone.conf.example ~/.config/rclone/rclone.conf)
```

필요한 드라이브만 재인증한다. 브라우저 인증 질문에는 `y`를 선택하고 출력된 URL을 Windows 브라우저에서 연다.

- Dropbox — `rclone config reconnect dropbox:`
- OneDrive — `rclone config reconnect onedrive:` 실행 후 사용할 드라이브를 선택한다.
- Google Drive — NAS의 `~/.config/rclone/rclone.conf`에 개인 OAuth 클라이언트의 `client_id`와 `client_secret`을 채운 뒤 `rclone config reconnect gdrive:`를 실행한다.
- MYBOX — Windows의 Taildrive 공유를 사용한다. NAS에서 별도 OAuth 인증 없이 `rclone lsd mybox:`로 연결을 확인한다.
- Backblaze B2 — [버킷 전용 키와 별칭](docs/backblaze.md)을 설정한다. 브라우저 인증은 필요 없다.

인증을 마친 뒤 마운트를 시작한다. 로컬 설정에 없는 remote는 건너뛴다.

```bash
rclone listremotes
systemctl --user start rclone-mount:@{gdrive,dropbox,onedrive,icloud,mybox,backblaze}.service
findmnt -t fuse.rclone
```

## 재인증

접근 권한이 만료되면 같은 SSH 터널에서 해당 remote만 재인증한다.

```bash
rclone config reconnect onedrive:
systemctl --user restart rclone-mount:@onedrive.service
```
