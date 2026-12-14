# 네이버 MYBOX

Windows 호스트 `home`에서 MYBOX 탐색기의 가상 드라이브 `N:\`를 [Taildrive](https://tailscale.com/docs/features/taildrive)로 공유한다. Windows가 켜져 있고 MYBOX와 Tailscale이 연결되어 있어야 한다.

```powershell
tailscale drive share mybox N:\
tailscale drive list
```

`jonuc`의 `~/.config/rclone/rclone.conf`에 [설정 예시](../rclone.conf.example)의 `[mybox]` 섹션을 추가한다. Taildrive 접근 권한은 Tailscale 정책에서 관리한다.

```bash
rclone lsd mybox:
systemctl --user restart rclone-mount:@mybox.service
mountpoint ~/Cloud/MYBOX
```
