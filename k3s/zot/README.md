# zot

## 이미지 접근

Zot에 연결할 수 있는 클라이언트는 모든 저장소에서 로그인 없이 이미지를 조회하고 내려받을 수 있다. 이미지 생성, 수정, 삭제에는 관리자 인증이 필요하다. [Zot 접근 정책](https://zotregistry.dev/v2.1.24/articles/authn-authz/)

## 관리자 로그인

[웹 UI](https://zot.tail2c2b4.ts.net)와 Docker는 `admin` 계정을 공유한다. 비밀번호는 `zot` 네임스페이스의 `zot-auth` Secret에서 `initial-password`로 조회한다.

## 비밀번호 변경

`htpasswd -nB admin`으로 bcrypt 항목을 만든다. [Sealed Secrets 절차](../../docs/k3s/kubeseal.md)에 따라 [zot 인증 정보](sealed-secret.yaml)의 `htpasswd`와 `initial-password`를 함께 갱신한다.
