# OneDrive

[설정 예시](../rclone.conf.example)를 NAS에 복사한 뒤 `rclone config reconnect onedrive:`를 실행한다.
[rclone 기본 OAuth 클라이언트](https://rclone.org/onedrive/#configuration)를 사용하므로 클라이언트 ID와 시크릿은 비워 둔다.

Microsoft 계정 인증 후 **OneDrive Personal or Business**를 선택한다.
사용할 드라이브와 URL을 확인하고 승인하면 `drive_id`와 `drive_type`이 로컬 설정에 저장된다.
`rclone lsd onedrive:`로 접근을 확인한다.
