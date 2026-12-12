#!/usr/bin/env bash
# OMNIA: teste local de omnia-apk-assinado.sh (não roda no GitHub).
# Uso: bash omnia-apk-assinado.test.sh <APK com a chave de teste> <apksigner> <keytool>
# A chave usada aqui é descartável: senha aleatória, nunca mostrada, apagada
# no fim junto com a pasta temporária.
set -u
aqui="$(cd "$(dirname "$0")" && pwd)"
apk_debug="$1"
apksigner="$2"
keytool="$3"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
falhas=0
ok() { echo "ok    - $1"; }
falha() {
  echo "FALHA - $1"
  falhas=$((falhas + 1))
}

# 1. APK com a chave de teste do GitHub (Android Debug): tem que parar.
cp "$apk_debug" "$tmp/a-signed.apk"
if out=$(bash "$aqui/omnia-apk-assinado.sh" "$tmp/a-signed.apk" "$tmp/OMNIA-a.apk" "$apksigner" 2>&1); then
  falha "aceitou um APK com a chave de teste"
elif echo "$out" | grep -q 'chave de teste'; then
  ok "recusa o APK com a chave de teste"
else
  falha "recusou sem dizer por quê: $out"
fi

# 2. APK assinado com uma chave fixa (aqui, descartável): vai para o nome final.
OMNIA_TESTE_SENHA="$(head -c 48 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 20)"
export OMNIA_TESTE_SENHA
"$keytool" -genkeypair -keystore "$tmp/t.jks" -storetype PKCS12 -alias t \
  -keyalg RSA -keysize 2048 -validity 2 -dname "CN=Teste OMNIA" \
  -storepass:env OMNIA_TESTE_SENHA -keypass:env OMNIA_TESTE_SENHA >/dev/null 2>&1
"$apksigner" sign --ks "$tmp/t.jks" --ks-key-alias t --ks-pass env:OMNIA_TESTE_SENHA \
  --out "$tmp/b-signed.apk" "$apk_debug" >/dev/null 2>&1
unset OMNIA_TESTE_SENHA
if [ ! -f "$tmp/b-signed.apk" ]; then
  falha "não consegui montar o APK de teste com a chave descartável"
elif out=$(bash "$aqui/omnia-apk-assinado.sh" "$tmp/b-signed.apk" "$tmp/OMNIA-b.apk" "$apksigner" 2>&1); then
  if [ -f "$tmp/OMNIA-b.apk" ] && [ ! -f "$tmp/b-signed.apk" ] && echo "$out" | grep -q 'CN=Teste OMNIA'; then
    ok "aceita a chave fixa e põe o APK no nome final"
  else
    falha "aceitou, mas o resultado não é o esperado: $out"
  fi
else
  falha "recusou um APK com a chave fixa: $out"
fi

# 3. O APK assinado não existe: tem que parar.
if bash "$aqui/omnia-apk-assinado.sh" "$tmp/nao-existe.apk" "$tmp/OMNIA-c.apk" "$apksigner" >/dev/null 2>&1; then
  falha "aceitou um arquivo que não existe"
else
  ok "para quando o APK assinado não existe"
fi

if [ "$falhas" -eq 0 ]; then
  echo "TUDO OK"
else
  echo "$falhas falha(s)"
  exit 1
fi
