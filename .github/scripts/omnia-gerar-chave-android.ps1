# OMNIA: cria a chave fixa que assina o app do Android e guia o cadastro
# dela nos segredos do GitHub. Com ela, toda versão nova do OMNIA atualiza
# por cima da anterior no celular, sem desinstalar.
#
# Rode uma vez só, no PowerShell:
#   powershell -ExecutionPolicy Bypass -File .github\scripts\omnia-gerar-chave-android.ps1
#
# A senha é sua: o script pede, não mostra e não guarda em lugar nenhum.
# -Senha e -SemAreaDeTransferencia existem só para o teste automático.
param(
    [string]$Pasta = (Join-Path $env:USERPROFILE 'OMNIA-chave-android'),
    [Security.SecureString]$Senha,
    [switch]$SemAreaDeTransferencia
)
$ErrorActionPreference = 'Continue'
$alias = 'omnia'
$jks = Join-Path $Pasta 'omnia-android.jks'
$paginaSegredos = 'https://github.com/BrenoSantoss/rustdesk/settings/secrets/actions/new'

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

if (Test-Path $jks) {
    Write-Host "Já existe uma chave em $jks."
    Write-Host 'Não vou criar outra por cima: os celulares que já têm o OMNIA assinado com ela'
    Write-Host 'deixariam de aceitar as atualizações.'
    exit 1
}

$keytool = Find-Keytool
if (-not $keytool) {
    Write-Host 'Não achei o keytool (vem com o Java). Instale o Java (JDK) e rode de novo.'
    exit 1
}

if (-not $Senha) {
    Write-Host ''
    Write-Host 'Vou criar a chave que assina o OMNIA do Android.'
    Write-Host 'Crie uma senha forte (8 caracteres ou mais) e guarde-a com cuidado:'
    Write-Host 'sem a chave e a senha, nenhuma versão nova atualiza por cima da anterior.'
    Write-Host ''
    $s1 = Read-Host 'Senha da chave' -AsSecureString
    $s2 = Read-Host 'Digite a senha de novo' -AsSecureString
    if ((ConvertTo-Texto $s1) -cne (ConvertTo-Texto $s2)) {
        Write-Host 'As duas senhas não são iguais. Nada foi criado; rode de novo.'
        exit 1
    }
    $Senha = $s1
}

if ((ConvertTo-Texto $Senha).Length -lt 8) {
    Write-Host 'A senha precisa ter 8 caracteres ou mais. Nada foi criado; rode de novo.'
    exit 1
}
# O Java não aceita senha com acento (ou ç) neste tipo de chave.
if ((ConvertTo-Texto $Senha) -match '[^\x20-\x7E]') {
    Write-Host 'A senha não pode ter acento nem ç: use letras sem acento, números e símbolos.'
    Write-Host 'Nada foi criado; rode de novo.'
    exit 1
}

New-Item -ItemType Directory -Force $Pasta | Out-Null
$env:OMNIA_CHAVE_SENHA = ConvertTo-Texto $Senha
try {
    & $keytool -genkeypair -keystore $jks -storetype PKCS12 -alias $alias `
        -keyalg RSA -keysize 4096 -validity 36500 -dname 'CN=OMNIA, O=OMNIA' `
        -storepass:env OMNIA_CHAVE_SENHA -keypass:env OMNIA_CHAVE_SENHA *> $null
    if (-not (Test-Path $jks)) {
        Write-Host 'O keytool não criou a chave. Nada foi enviado a lugar nenhum.'
        exit 1
    }
    $lista = & $keytool -list -v -keystore $jks -storepass:env OMNIA_CHAVE_SENHA 2> $null
}
finally {
    Remove-Item Env:OMNIA_CHAVE_SENHA -ErrorAction SilentlyContinue
}
$digital = ($lista | Select-String -Pattern 'SHA256:' | Select-Object -First 1)
$digital = if ($digital) { $digital.ToString().Trim() } else { 'SHA256: (não consegui ler)' }

Write-Host ''
Write-Host "Chave criada em: $jks"
Write-Host "Impressão digital (é pública, pode mostrar): $digital"

if (-not $SemAreaDeTransferencia) {
    $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($jks))
    Set-Clipboard -Value $b64
    $b64 = $null
    Start-Process $paginaSegredos
    Write-Host ''
    Write-Host 'Abri a página de segredos do GitHub no navegador (entre com a sua conta se pedir).'
    Write-Host 'Cadastre 4 segredos. Em cada um: Name, Secret e o botão "Add secret".'
    Write-Host ''
    Write-Host '  1) Name: ANDROID_SIGNING_KEY'
    Write-Host '     Secret: aperte Ctrl+V (a chave já está copiada)'
    Read-Host '     Depois de salvar, aperte Enter aqui' | Out-Null
    Set-Clipboard -Value ' '
    Write-Host ''
    Write-Host '  Para os próximos, clique em "New repository secret" de novo.'
    Write-Host '  2) Name: ANDROID_ALIAS                Secret: omnia'
    Write-Host '  3) Name: ANDROID_KEY_STORE_PASSWORD   Secret: a senha que você acabou de criar'
    Write-Host '  4) Name: ANDROID_KEY_PASSWORD         Secret: a mesma senha'
    Write-Host ''
    Write-Host 'Limpei a área de transferência. Se o histórico do Windows (Win+V) estiver ligado,'
    Write-Host 'apague a chave de lá também.'
}

Write-Host ''
Write-Host 'Guarde uma cópia desta pasta num pendrive ou outro lugar seguro, fora do'
Write-Host "computador: $Pasta"
Write-Host 'Se este arquivo se perder, cada celular vai precisar desinstalar o OMNIA de novo.'
exit 0
