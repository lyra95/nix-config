# Dropbox

[설정 예시](../rclone.conf.example)를 NAS에 복사한 뒤 `rclone config reconnect dropbox:`를 실행한다.
[rclone 기본 OAuth 클라이언트](https://rclone.org/dropbox/#configuration)를 사용하므로 별도 클라이언트 설정은 필요 없다.
인증 후 `rclone lsd dropbox:`로 접근을 확인한다.
