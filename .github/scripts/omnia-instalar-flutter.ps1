# OMNIA: instala o Flutter no Windows do GitHub e para com erro claro se
# algo falhar. Substitui aqui o subosito/flutter-action: o setup.sh dele não
# para em erro (não tem "set -e") e, desde 11/12, "instalava" sem baixar nada;
# o build só quebrava no passo seguinte, sem dizer por quê.
# O arquivo é conferido pelo SHA-256 publicado na lista oficial do Flutter.
# Uso: omnia-instalar-flutter.ps1 -Versao 3.24.5 [-Destino <pasta>] [-Lista <url>]
param(
    [Parameter(Mandatory)] [string]$Versao,
    [string]$Destino,
    [string]$Lista = 'https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json'
)
$ErrorActionPreference = 'Stop'

function Stop-ComErro([string]$m) {
    Write-Host "::error::OMNIA Flutter: $m"
    exit 1
}
# Sem BOM: o GitHub lê estes arquivos linha a linha.
function Add-Linha([string]$arquivo, [string]$linha) {
    if ($arquivo) { [IO.File]::AppendAllText($arquivo, "$linha`n", (New-Object Text.UTF8Encoding $false)) }
}

if (-not $Destino) { $Destino = "C:\hostedtoolcache\windows\flutter\stable-$Versao-x64" }
$temp = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }

$listaArq = Join-Path $temp 'omnia-flutter-releases.json'
& curl.exe -fsSL --retry 5 --connect-timeout 15 -o $listaArq $Lista
if ($LASTEXITCODE -ne 0) { Stop-ComErro "não consegui baixar a lista de versões (curl $LASTEXITCODE)" }
$m = Get-Content -Raw $listaArq | ConvertFrom-Json
$r = @($m.releases | Where-Object {
        $_.version -eq $Versao -and $_.channel -eq 'stable' -and
        ($_.dart_sdk_arch -eq 'x64' -or -not $_.dart_sdk_arch) }) | Select-Object -First 1
if (-not $r) { Stop-ComErro "a versão $Versao (stable, x64) não está na lista oficial" }

$zip = Join-Path $temp (Split-Path $r.archive -Leaf)
& curl.exe -fsSL --retry 5 --connect-timeout 15 -o $zip "$($m.base_url)/$($r.archive)"
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $zip)) { Stop-ComErro "o download do Flutter $Versao falhou (curl $LASTEXITCODE)" }
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash
if ($hash -ne ([string]$r.sha256).ToUpper()) { Stop-ComErro "o SHA-256 do arquivo não confere com a lista oficial (veio $hash)" }

# Descompacta ao lado do destino: mover pasta entre discos não funciona.
$pai = Split-Path $Destino
New-Item -ItemType Directory -Force $pai | Out-Null
$extrai = Join-Path $pai ('_omnia_unzip_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force $extrai | Out-Null
# O tar do próprio Windows (bsdtar, abre zip). O "tar" do Git, que pode vir
# antes no PATH, trata "C:" como nome de servidor.
& (Join-Path $env:SystemRoot 'System32\tar.exe') -xf $zip -C $extrai
if ($LASTEXITCODE -ne 0) { Stop-ComErro "não consegui descompactar o Flutter (tar $LASTEXITCODE)" }
if (-not (Test-Path (Join-Path $extrai 'flutter\bin\flutter.bat'))) { Stop-ComErro 'o arquivo baixado não tem flutter\bin\flutter.bat' }
if (Test-Path $Destino) { Remove-Item -Recurse -Force $Destino }
Move-Item (Join-Path $extrai 'flutter') $Destino
Remove-Item -Recurse -Force $extrai -ErrorAction SilentlyContinue
Remove-Item -Force $zip, $listaArq -ErrorAction SilentlyContinue

Add-Linha $env:GITHUB_ENV "FLUTTER_ROOT=$Destino"
Add-Linha $env:GITHUB_ENV "PUB_CACHE=$Destino\.pub-cache"
Add-Linha $env:GITHUB_PATH "$Destino\bin"
Add-Linha $env:GITHUB_PATH "$Destino\bin\cache\dart-sdk\bin"
Add-Linha $env:GITHUB_PATH "$Destino\.pub-cache\bin"
Add-Linha $env:GITHUB_OUTPUT "CACHE-PATH=$Destino"
Add-Linha $env:GITHUB_OUTPUT "VERSION=$Versao"
Write-Host "OK: Flutter $Versao em $Destino (SHA-256 conferido)"
exit 0
