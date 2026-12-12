#!/usr/bin/env bash
# OMNIA: depois que o assinador do GitHub assina o APK com a chave fixa, põe
# o arquivo no nome de sempre (OMNIA-<versão>-<arquitetura>.apk, o mesmo dos
# links) e confere que ele não ficou com a chave de teste (Android Debug).
# Com a chave de teste, cada build sai com uma assinatura diferente e o
# celular recusa a atualização.
# Uso: omnia-apk-assinado.sh <APK assinado> <nome final> <apksigner>
set -euo pipefail
assinado="$1"
final="$2"
apksigner="$3"

if [ ! -f "$assinado" ]; then
  echo "::error::APK assinado não encontrado: $assinado"
  exit 1
fi
if [ "$assinado" != "$final" ]; then
  mv -f "$assinado" "$final"
fi

certs="$("$apksigner" verify --print-certs "$final")"
echo "$certs" | grep -E 'certificate (DN|SHA-256 digest)' || true
if echo "$certs" | grep -q 'CN=Android Debug'; then
  echo "::error::$final saiu com a chave de teste (Android Debug), não com a chave fixa."
  exit 1
fi
echo "OK: $final assinado com a chave fixa."
