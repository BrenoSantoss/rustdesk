# OMNIA: teste local de omnia-cadastrar-segredos.ps1 (não roda no GitHub).
# Usa um "gh" de mentira que grava em arquivos o que receberia, e uma chave
# descartável com senha aleatória (com símbolos, para conferir os bytes).
# Uso: powershell -File omnia-cadastrar-segredos.test.ps1
$ErrorActionPreference = 'Continue'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$script = Join-Path $aqui 'omnia-cadastrar-segredos.ps1'
if (-not (Test-Path $script)) { Write-Host 'FALHA - omnia-cadastrar-segredos.ps1 não existe'; exit 1 }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('omnia-segredos-teste-' + [guid]::NewGuid().ToString('N'))
$falhas = 0
$feitos = 0
$esperados = 7
function Write-Ok([string]$m) { Write-Host "ok    - $m"; $script:feitos++ }
function Write-Falha([string]$m) { Write-Host "FALHA - $m"; $script:falhas++; $script:feitos++ }
function New-Segura([string]$t) {
    $s = New-Object Security.SecureString
    foreach ($c in $t.ToCharArray()) { $s.AppendChar($c) }
    $s.MakeReadOnly()
    return $s
}

try {
    New-Item -ItemType Directory -Force $tmp | Out-Null
    $recebido = Join-Path $tmp 'recebido'
    New-Item -ItemType Directory -Force $recebido | Out-Null
    $env:OMNIA_GH_FALSO_PASTA = $recebido

    # O "gh" de mentira.
    Set-Content -Path (Join-Path $tmp 'gh-falso.cmd') -Encoding ASCII -Value @(
        '@echo off',
        'powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0gh-falso.ps1" %*',
        'exit /b %ERRORLEVEL%')
    Set-Content -Path (Join-Path $tmp 'gh-falso.ps1') -Encoding ASCII -Value @(
        '$a = $args',
        '$log = $env:OMNIA_GH_FALSO_PASTA',
        'if ($a[0] -eq "auth") { exit 0 }',
        'if ($a[0] -eq "secret" -and $a[1] -eq "set") {',
        '  $ms = New-Object IO.MemoryStream',
        '  [Console]::OpenStandardInput().CopyTo($ms)',
        '  [IO.File]::WriteAllBytes((Join-Path $log $a[2]), $ms.ToArray())',
        '  exit 0 }',
        'if ($a[0] -eq "secret" -and $a[1] -eq "list") { Get-ChildItem $log | ForEach-Object { $_.Name }; exit 0 }',
        'if ($a[0] -eq "workflow") { Set-Content (Join-Path $log "PEDIU_BUILD") ($a -join " "); exit 0 }',
        'exit 9')
    $gh = Join-Path $tmp 'gh-falso.cmd'

    # Chave descartável, com senha aleatória e símbolos (o Java não aceita acento).
    $b = New-Object byte[] 18
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
    $textoSenha = 'S#nha-' + [Convert]::ToBase64String($b)
    $pasta = Join-Path $tmp 'chave'
    & (Join-Path $aqui 'omnia-gerar-chave-android.ps1') -Pasta $pasta -Senha (New-Segura $textoSenha) -SemAreaDeTransferencia *> $null
    $jks = Join-Path $pasta 'omnia-android.jks'
    if (-not (Test-Path $jks)) { throw 'não consegui criar a chave de teste' }

    # 1. Senha errada: para e não cadastra nada.
    & $script -Pasta $pasta -Gh $gh -Senha (New-Segura 'senha-errada-123') -SemBuild *> $null
    $codigo = $LASTEXITCODE
    if ($codigo -ne 0 -and @(Get-ChildItem $recebido).Count -eq 0) { Write-Ok 'senha errada: para sem cadastrar nada' } else { Write-Falha 'cadastrou com a senha errada' }

    # 2. Senha certa: cadastra os quatro, com o conteúdo exato.
    $saida = & $script -Pasta $pasta -Gh $gh -Senha (New-Segura $textoSenha) *>&1 | Out-String
    $codigo = $LASTEXITCODE
    function Get-Recebido([string]$n) {
        $f = Join-Path $recebido $n
        if (Test-Path $f) { return [IO.File]::ReadAllBytes($f) } else { return $null }
    }
    $utf8 = New-Object Text.UTF8Encoding $false
    $chave = Get-Recebido 'ANDROID_SIGNING_KEY'
    if ($codigo -eq 0 -and $chave -and $utf8.GetString($chave) -ceq [Convert]::ToBase64String([IO.File]::ReadAllBytes($jks))) { Write-Ok 'ANDROID_SIGNING_KEY é a chave inteira, sem quebra de linha' } else { Write-Falha "ANDROID_SIGNING_KEY errado (saída: $saida)" }
    $alias = Get-Recebido 'ANDROID_ALIAS'
    if ($alias -and $utf8.GetString($alias) -ceq 'omnia') { Write-Ok 'ANDROID_ALIAS = omnia' } else { Write-Falha 'ANDROID_ALIAS errado' }
    $esperado = $utf8.GetBytes($textoSenha)
    $ks = Get-Recebido 'ANDROID_KEY_STORE_PASSWORD'
    $kp = Get-Recebido 'ANDROID_KEY_PASSWORD'
    if ($ks -and (Compare-Object $ks $esperado -SyncWindow 0).Count -eq 0 -and $ks.Length -eq $esperado.Length) { Write-Ok 'ANDROID_KEY_STORE_PASSWORD exato (UTF-8, sem quebra de linha)' } else { Write-Falha 'ANDROID_KEY_STORE_PASSWORD diferente da senha' }
    if ($kp -and (Compare-Object $kp $esperado -SyncWindow 0).Count -eq 0 -and $kp.Length -eq $esperado.Length) { Write-Ok 'ANDROID_KEY_PASSWORD exato' } else { Write-Falha 'ANDROID_KEY_PASSWORD diferente da senha' }
    if ($saida.Contains($textoSenha)) { Write-Falha 'a senha apareceu na saída' } else { Write-Ok 'a senha não aparece na saída' }

    # 3. Pede ao GitHub a versão nova, no branch omnia.
    $pedido = Join-Path $recebido 'PEDIU_BUILD'
    if ((Test-Path $pedido) -and (Get-Content $pedido) -match 'workflow run omnia-build.yml .*--ref omnia') { Write-Ok 'pede o build novo no branch omnia' } else { Write-Falha 'não pediu o build novo' }
}
catch {
    Write-Falha "o teste quebrou no meio: $_"
}
finally {
    Remove-Item Env:OMNIA_GH_FALSO_PASTA -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}

if ($falhas -eq 0 -and $feitos -lt $esperados) { Write-Host "FALHA - só $feitos de $esperados conferências rodaram"; $falhas++ }
if ($falhas -eq 0) { Write-Host 'TUDO OK' } else { Write-Host "$falhas falha(s)"; exit 1 }
