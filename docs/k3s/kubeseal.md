# jonuc의 Sealed Secrets

1Password의 **Jo** 계정에서 `k3s` 볼트의 `k3s kubeseal private key` 항목을 사용한다. 공개 인증서는 `certificate` 첨부 파일이고 개인키는 항목 본문 문서다.

## 앱 Secret 생성과 변경

`nix-config/k3s` 디렉터리에서 PowerShell로 실행한다. 예시의 `demo`와 `demo-auth`는 실제 앱 경로, 네임스페이스, Secret 이름에 맞춘다. 임시 파일에 평문 Secret을 작성할 때 `metadata.name`과 `metadata.namespace`는 Kustomize 적용 후의 값으로 지정한다.

```powershell
$plain = New-TemporaryFile
notepad.exe $plain.FullName
```

파일을 저장한 뒤 같은 세션에서 암호화한다. 성공하면 평문 파일을 삭제한다.

```powershell
$cert = Join-Path $env:TEMP ([guid]::NewGuid().ToString() + '.pem')
try {
  op read 'op://k3s/k3s kubeseal private key/certificate' --account my.1password.com --out-file $cert
  if ($LASTEXITCODE) { throw '인증서 조회 실패' }
  kubeseal --cert $cert --scope strict --format yaml `
    --secret-file $plain.FullName --sealed-secret-file ./demo/sealed-secret.yaml
  if ($LASTEXITCODE) { throw '암호화 실패' }
  Remove-Item -LiteralPath $plain.FullName
} finally {
  if (Test-Path $cert) { Remove-Item -LiteralPath $cert }
}
```

새 파일은 앱의 `resources`에 추가하고 [배포 전 검증 절차](readme.md#배포-전-검증)에 따라 검증한다. 이미 암호화한 파일을 배포할 때는 1Password가 필요 없다.

```powershell
kubectl apply -k ./demo
kubectl -n demo wait --for=condition=Synced sealedsecret/demo-auth --timeout=60s
```

## 컨트롤러 설치와 복구

[컨트롤러 구성](../../k3s/sealed-secrets/kustomization.yaml)을 적용할 때는 1Password에서 키 쌍을 가져온다. 개인키 줄바꿈은 클러스터에 등록된 값과 같은 LF로 맞춘다. 빌드와 diff 출력에는 개인키가 포함될 수 있다.

```powershell
$context = 'tailscale-operator.tail2c2b4.ts.net'
if ((kubectl config current-context) -ne $context) { throw 'kubectl 컨텍스트를 확인한다.' }
$openssl = "$env:ProgramFiles\OpenSSL-Win64\bin\openssl.exe"
$path = './sealed-secrets/sealed-secrets.key'
if (Test-Path $path) { throw '기존 개인키 파일을 확인한다.' }
git check-ignore -q -- $path
if ($LASTEXITCODE) { throw '개인키가 Git에서 제외되지 않았다.' }

if (!(Test-Path ./sealed-secrets/public.pem)) {
  op read 'op://k3s/k3s kubeseal private key/certificate' --account my.1password.com `
    --out-file ./sealed-secrets/public.pem
  if ($LASTEXITCODE) { throw '인증서 조회 실패' }
}

try {
  $key = op document get 'k3s kubeseal private key' --account my.1password.com --vault k3s
  if ($LASTEXITCODE -or !$key) { throw '개인키를 가져오지 못했다.' }
  $pub = & $openssl x509 -in ./sealed-secrets/public.pem -pubkey -noout
  $actual = $key | & $openssl pkey -pubout
  if (!$pub -or ($actual -join '') -cne ($pub -join '')) { throw '키가 일치하지 않는다.' }
  Set-Content $path -Value (($key -join "`n") + "`n") -Encoding ascii -NoNewline -ErrorAction Stop

  kubectl kustomize ./sealed-secrets > $null
  if ($LASTEXITCODE) { throw '빌드에 실패했다.' }
  if (!(Get-Command diff.exe -ErrorAction SilentlyContinue)) { $env:Path += ";$env:ProgramFiles\Git\usr\bin" }
  kubectl --context $context diff -k ./sealed-secrets > $null
  if ($LASTEXITCODE -gt 1) { throw 'diff 실행에 실패했다.' }
  kubectl --context $context apply --dry-run=server -k ./sealed-secrets -o name
  if ($LASTEXITCODE) { throw '서버 검증에 실패했다.' }
  kubectl --context $context apply -k ./sealed-secrets -o name
  if ($LASTEXITCODE) { throw '적용에 실패했다.' }
} finally {
  Remove-Variable key -ErrorAction SilentlyContinue
  if (Test-Path $path) { Remove-Item -LiteralPath $path }
}
```
