# iCloud Drive

`jonuc`에서 `jo` 사용자로 `rclone config`를 실행하고 `n`으로 새 remote를 만든다.
기존 `rclone.conf`는 그대로 사용한다. SSH 포트 포워딩은 필요 없다.

| 항목 | 입력값 |
| --- | --- |
| 이름 | `icloud` |
| Storage | `iclouddrive` |
| service | `drive` (iCloud Drive) |
| apple_id | Apple 계정 |
| password | Apple 계정의 일반 비밀번호 |
| 고급 설정 | `n` |
| 2FA | 신뢰하는 기기에 표시된 인증 코드 |

설정을 저장하고 종료한 뒤 마운트를 확인한다.

```bash
rclone lsd icloud:
systemctl --user restart rclone-mount:@icloud.service
mountpoint ~/Cloud/iCloud
```

앱 전용 암호는 지원되지 않는다. 비밀번호는 복원 가능한 형태로 저장되므로
`~/.config/rclone/rclone.conf`의 권한을 `600`으로 유지한다.

## 비밀번호를 직접 설정하는 경우

`rclone config`에서 비밀번호를 입력하면 자동으로 변환된다. `rclone.conf`를 직접 편집할 때는 일반 Base64 인코딩으로는 인증할 수 없으므로 [rclone obscure](https://rclone.org/commands/rclone_obscure/)로 변환한다.

```bash
read -rsp "Apple Password: " password
echo
printf '%s' "$password" | rclone obscure -
unset password
```

`~/.config/rclone/rclone.conf`의 `[icloud]` 섹션에서 `password =` 뒤에 출력된 문자열을 따옴표 없이 붙여 넣고 저장한다. 변환된 값도 비밀번호처럼 보호한다.

## 재인증

비밀번호를 직접 수정했거나 [신뢰 토큰의 유효기간(30일)](https://github.com/rclone/rclone/blob/v1.76.0/docs/content/iclouddrive.md)이 지나면 아래 명령으로 2FA 인증을 마친 뒤 마운트를 재시작한다.

```bash
rclone config reconnect icloud:
systemctl --user restart rclone-mount:@icloud.service
```
