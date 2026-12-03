#!/usr/bin/env bash
# =============================================================================
#  instalar-mana.sh — Compila hostapd-mana (para el ataque Karma/MANA)
# =============================================================================
#  No viene en apt de Mint. Se compila desde la fuente de sensepost. Igual que
#  hostapd-wpe, se basa en hostapd viejo y puede fallar con OpenSSL 3. Si falla,
#  la vía fiable es tu VM de Kali (trae hostapd-mana) con la antena TP-Link.
#  Uso:   sudo bash instalar-mana.sh
# =============================================================================
[ "$(id -u)" -eq 0 ] || exec sudo -E bash "$0" "$@"
DIR="$(cd "$(dirname "$0")" && pwd)"; SRC="$DIR/hostapd-mana-src"
Y='\033[1;33m'; G='\033[1;32m'; R='\033[1;31m'; N='\033[0m'
export DEBIAN_FRONTEND=noninteractive
echo -e "${Y}[*] Dependencias…${N}"
apt-get install -y libssl-dev libnl-3-dev libnl-genl-3-dev pkg-config build-essential git || exit 1
echo -e "${Y}[*] Clonando hostapd-mana…${N}"
rm -rf "$SRC"; git clone --depth 1 https://github.com/sensepost/hostapd-mana "$SRC" || {
  echo -e "${R}Fallo el clone. Usa tu VM de Kali (trae hostapd-mana).${N}"; exit 1; }
echo -e "${Y}[*] Compilando…${N}"
cd "$SRC/hostapd" 2>/dev/null || cd "$SRC"/*/hostapd 2>/dev/null || { echo -e "${R}No encuentro la carpeta hostapd.${N}"; exit 1; }
cp defconfig .config 2>/dev/null
if make -j"$(nproc)"; then
  echo -e "${G}[+] Compilado: $PWD/hostapd-mana${N}"
  echo -e "    Ya puedes:  sudo bash $DIR/14-karma-mana.sh"
else
  echo -e "${R}[x] Falló (típico OpenSSL 3 vs hostapd viejo). Alternativa: VM de Kali.${N}"; exit 1
fi
