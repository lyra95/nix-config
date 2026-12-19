# Cosmic

Cosmic과 MySQL은 한 Pod에서 함께 재시작한다. DB는 PVC에 남지만 게임 스크립트와 WZ 데이터는 서버 이미지를 교체하면 함께 바뀐다.

[원본 Compose](https://github.com/P0nk/Cosmic/blob/fec53bc7714dc0f1ae3f50b2986cdf2727e0912a/docker-compose.yml)를 기준으로 배포 구성을 옮겼다. zot에 올린 서버 이미지의 태그는 `cosmic:fec53bc77`이다.

## 배포와 복구

- 첫 배포 전에 [zot](../zot/README.md)에 서버 이미지가 있는지 확인한다. 이미지를 가져오지 못하면 [zot 비밀번호 변경 절차](../zot/README.md#비밀번호-변경)에 따라 인증 정보를 확인한다.
- MySQL은 빈 데이터 디렉터리에서만 초기 비밀번호를 설정한다. 기존 PVC를 복원할 때는 [서버 설정](config.yaml)과 [MySQL 설정](statefulset.yaml)을 복원한 DB 계정에 맞춘다.

## 클라이언트 접속

GMS v83 클라이언트 실행 파일의 사본을 HxD로 열고 [클라이언트 안내](https://github.com/P0nk/Cosmic-client#edit-client-ip)에 나온 주소 세 곳을 `jonuc`의 LAN IPv4로 바꾼다. IP가 바뀌면 클라이언트와 [서버 설정](config.yaml)을 함께 갱신한다.

로그인은 되지만 채널 이동에 실패한다면 [채널별 포트](service.yaml)의 LAN 접근 여부를 확인한다.
