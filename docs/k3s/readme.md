# jonuc의 K3s 운영 가이드

앱별 매니페스트는 [k3s/](../../k3s/)에 있다. 아래 명령은 저장소 루트에서 `cd k3s`를 실행한 뒤 PowerShell에서 사용한다.

## 배포 전 검증

로컬에서 Tailscale을 통해 `kubectl`을 사용한다. 새 클라이언트를 설정하거나 API 프록시 장애를 복구할 때는 [kubectl 접속](tailscale-operator.md#kubectl-접속)을 참고한다.

별도 자동 테스트는 없다. 아래 [Anki Sync Server](../../k3s/anki/) 예시의 `./anki`를 대상 앱의 Kustomize 디렉터리로 바꾼다. [DNS](../../k3s/dns/)는 공통 네임스페이스와 Pi-hole, ExternalDNS가 함께 포함되도록 항상 `./dns`에서 빌드한다.

```powershell
if ((kubectl config current-context) -ne 'tailscale-operator.tail2c2b4.ts.net') {
  throw 'kubectl 컨텍스트를 확인한다.'
}
kubectl kustomize ./anki
kubectl diff -k ./anki
kubectl apply --dry-run=server -k ./anki
```

`kubectl diff`의 종료 코드가 1이면 차이가 있다는 뜻이다. 1보다 크면 오류를 확인한다. Windows에서 `diff.exe`를 찾지 못하면 현재 PowerShell 세션에서 `$env:Path += ";$env:ProgramFiles\Git\usr\bin"`을 실행하고 다시 시도한다.

[Sealed Secrets 컨트롤러](kubeseal.md#컨트롤러-설치와-복구)는 전용 절차를 따른다. 빌드와 diff 출력에 개인키가 포함될 수 있다.

## 배포 후 확인

변경을 적용한 뒤 `kubectl rollout status`로 대상 Deployment 또는 StatefulSet의 배포 완료를 확인하고 실제 동작을 점검한다.

- DNS를 변경했다면 Pi-hole에 직접 질의하고 ExternalDNS 로그에서 레코드 반영 결과를 확인한다.
- 앱을 업그레이드했다면 실행 중인 버전과 Ingress 응답을 확인한다.

## 스토리지 이전

1. 워크로드를 중지하고 Pod가 종료될 때까지 기다린다.
2. `jonuc`에서 데이터를 새 경로로 옮긴다.
3. 새 마운트 경로를 적용하고 워크로드가 기존 데이터를 읽는지 확인한다.

## 관련 문서

- [매니페스트 작성 규칙](../coding-style/k3s.md)
- [K3s 설치 이력과 기본 구성 요소](k3s-components.md) · [Traefik](traefik.md)
- [Tailscale Operator와 Ingress](tailscale-operator.md) · [Sealed Secrets](kubeseal.md)
- [Calibre와 Calibre-Web 구성](../../k3s/calibre/) · [Cosmic 배포](../../k3s/cosmic/README.md) · [zot 운영](../../k3s/zot/README.md)
