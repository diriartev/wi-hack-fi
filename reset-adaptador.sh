#!/usr/bin/env bash
# =============================================================================
#  reset-adaptador.sh — Resetea la WiFi Intel (iwlwifi) cuando se "cansa"
# =============================================================================
#  La Intel 8260 a veces falla el modo AP tras muchos cambios managed<->AP en
#  una sesion ("nl80211 driver initialization failed"). Esto recarga el driver
#  y deja la tarjeta como recien encendida. Tu internet sigue por el cable.
#  Uso:   sudo bash reset-adaptador.sh
# =============================================================================
[ "$(id -u)" -eq 0 ] || exec sudo -E bash "$0" "$@"
IF_AP="wlp4s0"
G='\033[1;32m'; Y='\033[1;33m'; N='\033[0m'

echo -e "${Y}[*] Reseteando el adaptador WiFi Intel ($IF_AP)…${N}"
# Parar cualquier ataque que lo este usando
pkill hostapd 2>/dev/null; pkill -f aireplay-ng 2>/dev/null; pkill -f "portal/server.py" 2>/dev/null
ip link set "$IF_AP" down 2>/dev/null
echo -e "${Y}[*] Descargando iwlwifi…${N}"
modprobe -r iwlmvm iwlwifi 2>/dev/null
sleep 2
echo -e "${Y}[*] Cargando iwlwifi…${N}"
modprobe iwlwifi
sleep 5
# Devolver la tarjeta a NetworkManager
nmcli dev set "$IF_AP" managed yes 2>/dev/null
nmcli dev connect "$IF_AP" 2>/dev/null

if iw dev 2>/dev/null | grep -q "$IF_AP"; then
  echo -e "${G}[+] Listo. La Intel esta reseteada y lista para volver a hacer AP.${N}"
else
  echo -e "${Y}[!] El adaptador aun no reaparece; espera unos segundos y revisa con: iw dev${N}"
fi
