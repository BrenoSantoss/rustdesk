# OMNIA: teste local de omnia-instalar-flutter.ps1 (não roda no GitHub).
# Monta uma lista de versões e um "Flutter" de mentira no disco (file://) e
# confere: instala e avisa o GitHub; recusa SHA-256 errado; recusa versão
# que não existe.
# Uso: powershell -File omnia-instalar-flutter.test.ps1
$ErrorActionPreference = 'Continue'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$script = Join-Path $aqui 'omnia-instalar-flutter.ps1'
if (-not (Test-Path $script)) { Write-Host 'FALHA - omnia-instalar-flutter.ps1 não existe'; exit 1 }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('omnia-flutter-teste-' + [guid]::NewGuid().ToString('N'))
$falhas = 0
$feitos = 0
$esperados = 5
function Write-Ok([string]$m) { Write-Host "ok    - $m"; $script:feitos++ }
function Write-Falha([string]$m) { Write-Host "FALHA - $m"; $script:falhas++; $script:feitos++ }

function New-Lista([string]$base, [string]$sha) {
    $j = @{
        base_url = $base
        releases = @(
            @{ version = '9.9.9'; channel = 'stable'; dart_sdk_arch = 'x64'; archive = 'stable/windows/flutter_windows_9.9.9-stable.zip'; sha256 = $sha }
        )
    } | ConvertTo-Json -Depth 5
    $f = Join-Path $tmp ('lista-' + [guid]::NewGuid().ToString('N') + '.json')
    [IO.File]::WriteAllText($f, $j)
    return 'file:///' + ($f -replace '\\', '/')
}

function Invoke-Instalador([string]$lista, [string]$versao, [string]$destino) {
    $env:RUNNER_TEMP = Join-Path $tmp 'runner-temp'
    New-Item -ItemType Directory -Force $env:RUNNER_TEMP | Out-Null
    foreach ($n in 'GITHUB_ENV', 'GITHUB_PATH', 'GITHUB_OUTPUT') {
        $f = Join-Path $tmp "$n.txt"
        Set-Content -Path $f -Value $null
        Set-Item "Env:$n" $f
    }
    $saida = & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Versao $versao -Destino $destino -Lista $lista *>&1 | Out-String
    return @{ codigo = $LASTEXITCODE; saida = $saida }
}

try {
    New-Item -ItemType Directory -Force $tmp | Out-Null
    # O "Flutter" de mentira: flutter\bin\flutter.bat dentro de um zip.
    $origem = Join-Path $tmp 'origem'
    New-Item -ItemType Directory -Force (Join-Path $origem 'flutter\bin') | Out-Null
    Set-Content -Path (Join-Path $origem 'flutter\bin\flutter.bat') -Value '@echo Flutter 9.9.9' -Encoding ASCII
    $servidor = Join-Path $tmp 'servidor'
    New-Item -ItemType Directory -Force (Join-Path $servidor 'stable\windows') | Out-Null
    $zip = Join-Path $servidor 'stable\windows\flutter_windows_9.9.9-stable.zip'
    Compress-Archive -Path (Join-Path $origem 'flutter') -DestinationPath $zip
    $sha = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
    $base = 'file:///' + ($servidor -replace '\\', '/')

    # 1. Tudo certo: instala no destino e avisa o GitHub (PATH, FLUTTER_ROOT, saídas).
    $destino = Join-Path $tmp 'toolcache\flutter\stable-9.9.9-x64'
    $r = Invoke-Instalador (New-Lista $base $sha) '9.9.9' $destino
    if ($r.codigo -eq 0 -and (Test-Path (Join-Path $destino 'bin\flutter.bat'))) { Write-Ok 'instala o Flutter no destino' } else { Write-Falha "não instalou: $($r.saida)" }
    $envTxt = Get-Content (Join-Path $tmp 'GITHUB_ENV.txt') -Raw
    $pathTxt = Get-Content (Join-Path $tmp 'GITHUB_PATH.txt') -Raw
    $outTxt = Get-Content (Join-Path $tmp 'GITHUB_OUTPUT.txt') -Raw
    if ($envTxt -match [regex]::Escape("FLUTTER_ROOT=$destino") -and $pathTxt -match [regex]::Escape("$destino\bin") -and $outTxt -match [regex]::Escape("CACHE-PATH=$destino") -and $outTxt -match 'VERSION=9\.9\.9') { Write-Ok 'avisa o GitHub onde o Flutter ficou' } else { Write-Falha "avisos ao GitHub errados: env=[$envTxt] path=[$pathTxt] out=[$outTxt]" }
    $bytes = [IO.File]::ReadAllBytes((Join-Path $tmp 'GITHUB_ENV.txt'))
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB) { Write-Falha 'GITHUB_ENV ganhou BOM (o GitHub leria o nome errado)' } else { Write-Ok 'GITHUB_ENV sem BOM' }

    # 2. SHA-256 errado: para com erro e não instala.
    $destino2 = Join-Path $tmp 'toolcache\flutter\stable-sha-errado'
    $r = Invoke-Instalador (New-Lista $base ('0' * 64)) '9.9.9' $destino2
    if ($r.codigo -ne 0 -and $r.saida -match '::error::.*SHA-256' -and -not (Test-Path $destino2)) { Write-Ok 'SHA-256 errado: para com erro e não instala' } else { Write-Falha "aceitou SHA-256 errado: $($r.saida)" }

    # 3. Versão que não está na lista: para com erro.
    $r = Invoke-Instalador (New-Lista $base $sha) '1.2.3' (Join-Path $tmp 'toolcache\flutter\nao-existe')
    if ($r.codigo -ne 0 -and $r.saida -match '::error::.*1\.2\.3') { Write-Ok 'versão inexistente: para com erro' } else { Write-Falha "versão inexistente passou: $($r.saida)" }
}
catch {
    Write-Falha "o teste quebrou no meio: $_"
}
finally {
    foreach ($n in 'RUNNER_TEMP', 'GITHUB_ENV', 'GITHUB_PATH', 'GITHUB_OUTPUT') { Remove-Item "Env:$n" -ErrorAction SilentlyContinue }
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}

if ($falhas -eq 0 -and $feitos -lt $esperados) { Write-Host "FALHA - só $feitos de $esperados conferências rodaram"; $falhas++ }
if ($falhas -eq 0) { Write-Host 'TUDO OK' } else { Write-Host "$falhas falha(s)"; exit 1 }
