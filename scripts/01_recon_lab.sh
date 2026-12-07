#!/usr/bin/env bash
# ==============================================================================
# 01_recon_lab.sh - Reconhecimento e Enumeracao em Ambiente Controlado
# Uso: ./01_recon_lab.sh <IP_ALVO>
# Exemplo: ./01_recon_lab.sh 192.168.56.102
# ==============================================================================

set -euo pipefail

if [ "$#" -lt 1 ]; then
    echo "Uso: $0 <IP_DO_METASPLOITABLE2>"
    exit 1
fi

TARGET_IP="$1"
OUTPUT_DIR="./evidencias"
mkdir -p "$OUTPUT_DIR"

echo "[*] Iniciando reconhecimento no alvo: $TARGET_IP"
echo "[*] Verificando conectividade ICMP..."
ping -c 2 "$TARGET_IP" || echo "[!] Alvo nao respondeu a ICMP; prosseguindo com Nmap (-Pn)."

echo "[*] Varredura de servicos FTP (21), HTTP (80) e SMB (139, 445)..."
nmap -sV -Pn -p 21,80,139,445 "$TARGET_IP" -oN "$OUTPUT_DIR/nmap_servicos.txt"

echo "[*] Enumerando usuarios via SMB (Nmap script smb-enum-users)..."
nmap -Pn -p 139,445 --script smb-enum-users "$TARGET_IP" -oN "$OUTPUT_DIR/nmap_smb_users.txt"

if command -v enum4linux >/dev/null 2>&1; then
    echo "[*] Executando enum4linux para listar usuarios e compartilhamentos..."
    enum4linux -U -S "$TARGET_IP" | tee "$OUTPUT_DIR/enum4linux_output.txt"
else
    echo "[!] enum4linux nao encontrado. Instale com: sudo apt install enum4linux"
fi

echo "[+] Reconhecimento concluido. Resultados salvos em: $OUTPUT_DIR/"
