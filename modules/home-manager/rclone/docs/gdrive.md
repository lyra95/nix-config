# Google Drive

## Google Cloud Console 설정

Google Cloud에서 개인 모드로 `personal-mode-app` 프로젝트를 만들고 Google Drive API를 활성화했다.
OAuth 클라이언트 유형은 **데스크톱 앱**으로 설정하고 클라이언트 JSON을 다운로드했다.

- 프로젝트 ID `avid-willow-517716-h5`
- 프로젝트 번호 `216802743835`

## NAS 설정

[설정 예시](../rclone.conf.example)를 복사한 뒤 NAS의 `~/.config/rclone/rclone.conf`에서 `[gdrive]` 항목을 편집한다.
다운로드한 JSON의 `installed.client_id`와 `installed.client_secret` 값을 각각 `client_id`, `client_secret`에 입력한다.
`rclone config reconnect gdrive:`를 실행하고 개인 드라이브이므로 공유 드라이브 설정은 `n`을 선택한다.
인증 후 `rclone lsd gdrive:`로 접근을 확인한다.
