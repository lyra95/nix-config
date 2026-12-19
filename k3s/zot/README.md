# zot

## 로그인

[웹 UI](https://zot.tail2c2b4.ts.net)와 Docker는 `admin` 계정을 공유한다. 비밀번호는 `zot` 네임스페이스의 `zot-auth` Secret에서 `initial-password`로 조회한다.

## 비밀번호 변경

`htpasswd -nB admin`으로 bcrypt 항목을 만든다. [Sealed Secrets 절차](../../docs/k3s/kubeseal.md)에 따라 [zot 인증 정보](sealed-secret.yaml)의 `htpasswd`와 `initial-password`를 함께 갱신한다. 같은 계정을 쓰는 [Cosmic](../cosmic/sealed-secret.yaml)의 이미지 다운로드 인증 정보도 다시 암호화한다. [zot 인증 문서](https://zotregistry.dev/v2.1.24/articles/authn-authz/)
