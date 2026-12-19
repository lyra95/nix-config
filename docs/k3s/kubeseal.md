# jonuc의 Sealed Secrets

이미 암호화한 앱을 배포할 때는 1Password가 필요 없다. 새 Secret을 암호화할 때는 공개 인증서만 사용한다. **개인키는 컨트롤러를 설치하거나 복구할 때만 가져온다.**

PowerShell에서 저장소의 `k3s/`로 이동한다. 1Password의 **Jo** 계정에서 `k3s` 볼트의 `k3s kubeseal private key` 항목을 사용한다. 공개 인증서는 `certificate` 첨부 파일이고 개인키는 항목 본문 문서다.

## 앱 Secret 생성과 변경

`--scope strict`를 사용하므로 `metadata.name`과 `metadata.namespace`는 Kustomize 적용 후의 값으로 지정한다.

아래 예시는 `demo` 앱 기준이다. `$plain`에 평문 Secret을 작성한다.

```powershell
$plain = New-TemporaryFile
$plain.FullName
```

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

## 컨트롤러 설치와 복구

[컨트롤러](../../k3s/sealed-secrets/kustomization.yaml)에 기존 키 쌍을 복원해야 저장소의 SealedSecret을 다시 읽을 수 있다. 아래 명령은 키 쌍이 일치하는지 확인하고 개인키 줄바꿈을 LF로 맞춘다. **빌드와 diff 출력에는 개인키가 포함되므로 출력 리디렉션을 유지한다.**

- 평소에는 `$useSsh = $false`로 두고 Tailscale 컨텍스트를 확인한다.
- Operator 설치 전이거나 프록시가 중단됐다면 `ssh jo@jonuc kubectl --kubeconfig=/etc/rancher/k3s/k3s.yaml get nodes`로 대상 노드를 확인한다. 아래 첫 줄을 `$useSsh = $true`로 바꾸면 로컬 빌드 결과를 SSH로 전송한다.

```powershell
$useSsh = $false
$context = 'tailscale-operator.tail2c2b4.ts.net'
if (!$useSsh -and (kubectl config current-context) -ne $context) { throw 'kubectl 컨텍스트를 확인한다.' }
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
  if ($useSsh) {
    $remote = @('jo@jonuc', 'kubectl', '--kubeconfig=/etc/rancher/k3s/k3s.yaml')
    kubectl kustomize ./sealed-secrets | ssh @remote apply --dry-run=server -f - -o name
    if ($LASTEXITCODE) { throw '서버 검증에 실패했다.' }
    kubectl kustomize ./sealed-secrets | ssh @remote apply -f - -o name
    if ($LASTEXITCODE) { throw '적용에 실패했다.' }
  } else {
    if (!(Get-Command diff.exe -ErrorAction SilentlyContinue)) { $env:Path += ";$env:ProgramFiles\Git\usr\bin" }
    kubectl --context $context diff -k ./sealed-secrets > $null
    if ($LASTEXITCODE -gt 1) { throw 'diff 실행에 실패했다.' }
    kubectl --context $context apply --dry-run=server -k ./sealed-secrets -o name
    if ($LASTEXITCODE) { throw '서버 검증에 실패했다.' }
    kubectl --context $context apply -k ./sealed-secrets -o name
    if ($LASTEXITCODE) { throw '적용에 실패했다.' }
  }
} finally {
  Remove-Variable key -ErrorAction SilentlyContinue
  if (Test-Path $path) { Remove-Item -LiteralPath $path }
}
```

새 클러스터에서는 컨트롤러가 준비된 뒤 [Operator 설치](tailscale-operator.md#최초-설치와-복구)로 이어간다.
