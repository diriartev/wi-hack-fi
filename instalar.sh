#!/usr/bin/env bash
# =============================================================================
#  instalar.sh — Deja WI-HACK-FI listo en una Debian/Ubuntu/Mint/Kali limpia
# =============================================================================
#  Instala todas las herramientas que usa el lab. Pensado para apt. En Kali
#  casi todo viene de fabrica (incluidos hostapd-wpe y hostapd-mana). En
#  Debian/Ubuntu/Mint esos dos no estan en los repos y hay que compilarlos o
#  usar Kali para los modulos Enterprise/Karma.
#  Uso:   sudo bash instalar.sh
# =============================================================================
[ "$(id -u)" -eq 0 ] || exec sudo -E bash "$0" "$@"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
G='\033[1;32m'; Y='\033[1;33m'; B='\033[1;34m'; R='\033[1;31m'; N='\033[0m'

command -v apt-get >/dev/null 2>&1 || {
  echo -e "${R}[x] Este instalador asume apt (Debian/Ubuntu/Mint/Kali).${N}"
  echo    "    En otra distro instala a mano: aircrack-ng hcxdumptool hcxtools"
  echo    "    reaver bully pixiewps hostapd dnsmasq bettercap mdk4 tshark"
  echo    "    macchanger ufw kismet cupp ieee-data python3."
  exit 1; }

echo -e "${B}[*] Actualizando indices de paquetes…${N}"
apt-get update -y

PAQUETES=(
  aircrack-ng hcxdumptool hcxtools
  reaver bully pixiewps
  hostapd dnsmasq-base dnsmasq
  bettercap mdk4
  tshark tcpdump
  macchanger ufw
  cupp ieee-data
  python3 iw rfkill
)

echo -e "${B}[*] Instalando herramientas (lo que falte)…${N}"
for p in "${PAQUETES[@]}"; do
  if dpkg -s "$p" >/dev/null 2>&1; then
    echo -e "   ${G}ya${N}  $p"
  else
    echo -e "   ${Y}..${N}  $p"
    DEBIAN_FRONTEND=noninteractive apt-get install -y "$p" >/dev/null 2>&1 \
      && echo -e "   ${G}ok${N}  $p" \
      || echo -e "   ${R}xx${N}  $p (no disponible en estos repos)"
  fi
done

# --- Kismet: repo oficial (opcional) -----------------------------------------
if ! command -v kismet >/dev/null 2>&1; then
  echo -e "${Y}[!] Kismet no esta. Para instalarlo desde su repo oficial:${N}"
  echo    "    https://www.kismetwireless.net/packages/  (anade el repo y apt install kismet)"
fi

# --- hostapd-wpe / hostapd-mana ----------------------------------------------
if ! command -v hostapd-wpe >/dev/null 2>&1; then
  echo -e "${Y}[!] hostapd-wpe (modulo Enterprise, 05) no instalado.${N}"
  echo    "    En Kali:  sudo apt install hostapd-wpe"
  echo    "    En Debian/Ubuntu/Mint hay que compilarlo (fragil con OpenSSL 3)."
fi
if ! command -v hostapd-mana >/dev/null 2>&1; then
  echo -e "${Y}[!] hostapd-mana (modulo Karma/MANA, 14) no instalado.${N}"
  echo    "    Recomendado: usar Kali para ese modulo."
fi

echo
echo -e "${B}[*] Comprobando el resultado con el doctor…${N}"
bash "$DIR/doctor.sh"
