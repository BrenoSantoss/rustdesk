# OMNIA: teste local de omnia-gerar-chave-android.ps1 (não roda no GitHub).
# Cria uma chave descartável numa pasta temporária, com senha aleatória que
# nunca aparece, e confere que ela assina um APK do jeito que o GitHub assina.
# Roda o script no mesmo processo (a senha de teste é SecureString).
# Uso: powershell -File omnia-gerar-chave-android.test.ps1 -Apk <APK> -Apksigner <apksigner.bat> -Bash <bash.exe>
param(
    [Parameter(Mandatory)] [string]$Apk,
    [Parameter(Mandatory)] [string]$Apksigner,
    [Parameter(Mandatory)] [string]$Bash
)
$ErrorActionPreference = 'Continue'
if (-not (Test-Path (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'omnia-gerar-chave-android.ps1'))) { Write-Host 'FALHA - omnia-gerar-chave-android.ps1 não existe'; exit 1 }
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$script = Join-Path $aqui 'omnia-gerar-chave-android.ps1'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('omnia-chave-teste-' + [guid]::NewGuid().ToString('N'))
$falhas = 0
$feitos = 0
$esperados = 6
function Write-Ok([string]$m) { Write-Host "ok    - $m"; $script:feitos++ }
function Write-Falha([string]$m) { Write-Host "FALHA - $m"; $script:falhas++; $script:feitos++ }
function New-SenhaAleatoria {
    $b = New-Object byte[] 24
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
    $s = New-Object Security.SecureString
    foreach ($c in [Convert]::ToBase64String($b).ToCharArray()) { $s.AppendChar($c) }
    $s.MakeReadOnly()
    return $s
}
function ConvertTo-Texto([Security.SecureString]$s) {
    $p = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($p) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($p) }
}

try {
    # 1. Senha curta: recusa e não cria nada.
    $curta = New-Object Security.SecureString
    foreach ($c in 'abc12'.ToCharArray()) { $curta.AppendChar($c) }
    & $script -Pasta (Join-Path $tmp 'curta') -Senha $curta -SemAreaDeTransferencia *> $null
    if (Test-Path (Join-Path $tmp 'curta\omnia-android.jks')) { Write-Falha 'aceitou senha curta' } else { Write-Ok 'recusa senha curta' }

    # 1b. Senha com acento: o Java não aceita; recusa e explica.
    $acento = New-Object Security.SecureString
    foreach ($c in 'ação-12345678'.ToCharArray()) { $acento.AppendChar($c) }
    $saidaAcento = & $script -Pasta (Join-Path $tmp 'acento') -Senha $acento -SemAreaDeTransferencia *>&1 | Out-String
    if (-not (Test-Path (Join-Path $tmp 'acento\omnia-android.jks')) -and $saidaAcento -match 'acento') { Write-Ok 'recusa senha com acento e explica' } else { Write-Falha "senha com acento: $saidaAcento" }

    # 2. Cria a chave com senha boa.
    $senha = New-SenhaAleatoria
    $pasta = Join-Path $tmp 'boa'
    $saida = & $script -Pasta $pasta -Senha $senha -SemAreaDeTransferencia *>&1 | Out-String
    $jks = Join-Path $pasta 'omnia-android.jks'
    if ((Test-Path $jks) -and $saida -match 'SHA256:') { Write-Ok 'cria a chave e mostra a impressão digital' } else { Write-Falha "não criou a chave: $saida" }
    $textoSenha = ConvertTo-Texto $senha
    if ($saida.Contains($textoSenha)) { Write-Falha 'a senha apareceu na saída' } else { Write-Ok 'a senha não aparece na saída' }

    # 3. Não sobrescreve uma chave que já existe.
    $antes = (Get-FileHash $jks).Hash
    & $script -Pasta $pasta -Senha $senha -SemAreaDeTransferencia *> $null
    $codigo = $LASTEXITCODE
    if ($codigo -ne 0 -and (Get-FileHash $jks).Hash -eq $antes) { Write-Ok 'não sobrescreve a chave que já existe' } else { Write-Falha 'mexeu na chave que já existia' }

    # 4. A chave assina um APK como o GitHub assina (alias omnia, mesma senha
    #    para o arquivo e para a chave), e o conferidor do build aceita.
    $env:OMNIA_TESTE_SENHA = $textoSenha
    $assinado = Join-Path $tmp 'OMNIA-x-signed.apk'
    & $Apksigner sign --ks $jks --ks-key-alias omnia --ks-pass env:OMNIA_TESTE_SENHA --key-pass env:OMNIA_TESTE_SENHA --out $assinado $Apk *> $null
    Remove-Item Env:OMNIA_TESTE_SENHA
    $textoSenha = $null
    $final = Join-Path $tmp 'OMNIA-x.apk'
    $conf = & $Bash (Join-Path $aqui 'omnia-apk-assinado.sh') ($assinado -replace '\\', '/') ($final -replace '\\', '/') ($Apksigner -replace '\\', '/') 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0 -and $conf -match 'CN=OMNIA') { Write-Ok 'a chave assina o APK e o conferidor do build aceita' } else { Write-Falha "a chave não serviu para assinar: $conf" }
}
catch {
    Write-Falha "o teste quebrou no meio: $_"
}
finally {
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}

if ($falhas -eq 0 -and $feitos -lt $esperados) { Write-Host "FALHA - só $feitos de $esperados conferências rodaram"; $falhas++ }
if ($falhas -eq 0) { Write-Host 'TUDO OK' } else { Write-Host "$falhas falha(s)"; exit 1 }
