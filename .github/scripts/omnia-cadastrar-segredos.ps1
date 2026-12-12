# OMNIA: entrega ao GitHub a chave do Android (criada por
# omnia-gerar-chave-android.ps1) e a senha dela, como segredos do
# repositório, e pede a versão nova já assinada com ela.
#
#   powershell -ExecutionPolicy Bypass -File .github\scripts\omnia-cadastrar-segredos.ps1
#
# Você faz duas coisas: autoriza o GitHub CLI na sua conta (só na primeira
# vez) e digita a senha da chave. A senha é conferida na chave antes de ir
# e não aparece na tela.
# -Gh, -Senha e -SemBuild existem só para o teste automático.
param(
    [string]$Pasta = (Join-Path $env:USERPROFILE 'OMNIA-chave-android'),
    [string]$Repo = 'BrenoSantoss/rustdesk',
    [string]$Gh,
    [Security.SecureString]$Senha,
    [switch]$SemBuild
)
$ErrorActionPreference = 'Continue'
$jks = Join-Path $Pasta 'omnia-android.jks'

function Find-Keytool {
    $candidatos = @()
    if ($env:JAVA_HOME) { $candidatos += (Join-Path $env:JAVA_HOME 'bin\keytool.exe') }
    $cmd = Get-Command keytool -ErrorAction SilentlyContinue
    if ($cmd) { $candidatos += $cmd.Source }
    $candidatos += 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'
    foreach ($c in $candidatos) { if ($c -and (Test-Path $c)) { return $c } }
    return $null
}

function ConvertTo-Texto([Security.SecureString]$s) {
    $p = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($p) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($p) }
}

function Test-SenhaDaChave([Security.SecureString]$s) {
    $env:OMNIA_CHAVE_SENHA = ConvertTo-Texto $s
    try {
        & $script:keytool -list -keystore $jks -storepass:env OMNIA_CHAVE_SENHA *> $null
        return ($LASTEXITCODE -eq 0)
    }
    finally { Remove-Item Env:OMNIA_CHAVE_SENHA -ErrorAction SilentlyContinue }
}

# Manda o valor pela entrada padrão, em UTF-8 e sem quebra de linha no fim:
# assim a senha não passa pela linha de comando.
function Set-Segredo([string]$nome, [string]$valor) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $script:Gh
    $psi.Arguments = "secret set $nome --repo $Repo"
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $p = [Diagnostics.Process]::Start($psi)
    $bytes = (New-Object Text.UTF8Encoding $false).GetBytes($valor)
    $p.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
    $p.StandardInput.Close()
    $saida = $p.StandardOutput.ReadToEnd() + $p.StandardError.ReadToEnd()
    $p.WaitForExit()
    if ($p.ExitCode -ne 0) {
        Write-Host "  Não consegui cadastrar ${nome}: $($saida.Trim())"
        return $false
    }
    Write-Host "  ok: $nome"
    return $true
}

if (-not (Test-Path $jks)) {
    Write-Host "Não achei a chave em $jks."
    Write-Host 'Rode antes: .github\scripts\omnia-gerar-chave-android.ps1'
    exit 1
}
if (-not $Gh) {
    $cmd = Get-Command gh -ErrorAction SilentlyContinue
    $Gh = if ($cmd) { $cmd.Source } else { 'C:\Program Files\GitHub CLI\gh.exe' }
}
if (-not (Test-Path $Gh)) {
    Write-Host 'Não achei o GitHub CLI (gh). Instale com: winget install --id GitHub.cli -e'
    exit 1
}
$keytool = Find-Keytool
if (-not $keytool) {
    Write-Host 'Não achei o keytool (vem com o Java). Instale o Java (JDK) e rode de novo.'
    exit 1
}

# 1. Login no GitHub (só na primeira vez).
& $Gh auth status --hostname github.com *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host ''
    Write-Host 'Passo 1 de 2: autorizar o GitHub CLI na sua conta do GitHub.'
    Write-Host '  Vai abrir o navegador numa página do GitHub pedindo um código de 8 letras.'
    Write-Host '  O código já fica copiado: clique no primeiro quadradinho e aperte Ctrl+V.'
    Write-Host '  Depois clique em "Continue" e em "Authorize github".'
    Write-Host '  Volte aqui quando a página disser que deu certo.'
    Write-Host ''
    $gitAntes = (git config --show-origin --get-regexp '^credential' 2>$null) | Out-String
    # Sem perguntas: assim o login não mexe na configuração do git deste computador.
    $env:GH_PROMPT_DISABLED = '1'
    try { & $Gh auth login --hostname github.com --web }
    finally { Remove-Item Env:GH_PROMPT_DISABLED -ErrorAction SilentlyContinue }
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'O login no GitHub não terminou. Nada foi cadastrado; rode de novo.'
        exit 1
    }
    $gitDepois = (git config --show-origin --get-regexp '^credential' 2>$null) | Out-String
    if ($gitAntes -ne $gitDepois) {
        Write-Host 'Aviso: a configuração de credenciais do git mudou durante o login.'
    }
}

# 2. A senha da chave, conferida antes de ir para o GitHub.
if ($Senha) {
    if (-not (Test-SenhaDaChave $Senha)) {
        Write-Host 'Essa senha não abre a chave. Nada foi cadastrado.'
        exit 1
    }
}
else {
    Write-Host ''
    Write-Host 'Passo 2 de 2: digite a senha que você criou para a chave.'
    for ($tentativa = 1; $tentativa -le 3 -and -not $Senha; $tentativa++) {
        $s = Read-Host 'Senha da chave' -AsSecureString
        if (Test-SenhaDaChave $s) { $Senha = $s }
        else { Write-Host 'Essa senha não abre a chave. Tente de novo.' }
    }
    if (-not $Senha) {
        Write-Host 'Três tentativas sem acertar a senha. Nada foi cadastrado.'
        exit 1
    }
}

# 3. Os quatro segredos.
Write-Host ''
Write-Host 'Cadastrando no GitHub:'
$texto = ConvertTo-Texto $Senha
$ok = (Set-Segredo 'ANDROID_SIGNING_KEY' ([Convert]::ToBase64String([IO.File]::ReadAllBytes($jks)))) -and
      (Set-Segredo 'ANDROID_ALIAS' 'omnia') -and
      (Set-Segredo 'ANDROID_KEY_STORE_PASSWORD' $texto) -and
      (Set-Segredo 'ANDROID_KEY_PASSWORD' $texto)
$texto = $null
if (-not $ok) {
    Write-Host 'Faltou cadastrar algum segredo. Rode de novo.'
    exit 1
}

Write-Host ''
Write-Host 'Segredos no GitHub agora (só os nomes; o conteúdo ninguém lê):'
& $Gh secret list --repo $Repo

# 4. A versão nova, já com a chave fixa.
if (-not $SemBuild) {
    & $Gh workflow run omnia-build.yml --repo $Repo --ref omnia
    if ($LASTEXITCODE -eq 0) {
        Write-Host ''
        Write-Host 'Pronto. Pedi ao GitHub a versão nova, assinada com a chave fixa (cerca de 1 hora).'
        Write-Host 'Pode fechar esta janela.'
    }
    else {
        Write-Host 'Os segredos estão cadastrados, mas não consegui pedir a versão nova. Avise o Claude.'
    }
}
exit 0
