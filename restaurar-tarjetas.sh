#!/usr/bin/env bash
# =============================================================================
#  restaurar-tarjetas.sh — Deja las dos tarjetas WiFi NORMALES y usables
# =============================================================================
#  Cierra cualquier ataque en curso, limpia las reglas/servicios del portal
#  cautivo, saca las interfaces de modo monitor/AP y las devuelve a modo
#  "managed". La Intel (tu WiFi de verdad) vuelve a NetworkManager y reconecta
#  a tu red. Así puedes usar la WiFi normal, o conectar a mano.
#
#  Uso:   sudo bash restaurar-tarjetas.sh            # restaura todo (seguro)
#         sudo bash restaurar-tarjetas.sh --antena   # + entrega la TP-Link a NM
#                                                     #   para usarla a mano
#  OJO: al tocar la Intel (wlp4s0) por SSH remoto el enlace puede parpadear.
#       En local (en el propio equipo antena) no hay problema.
# =============================================================================
[ "$(id -u)" -eq 0 ] || exec sudo -E bash "$0" "$@"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DIR/config.sh"

G='\033[1;32m'; Y='\033[1;33m'; B='\033[1;34m'; R='\033[1;31m'; N='\033[0m'
ANTENA_NM=0; [ "${1:-}" = "--antena" ] && ANTENA_NM=1

echo -e "${Y}[*] Cerrando ataques/capturas en curso…${N}"
for p in hostapd hostapd-wpe hostapd-mana aireplay-ng airodump-ng hcxdumptool \
         hcxpcapngtool bettercap reaver bully wash mdk4 kismet; do
  pkill -x "$p" 2>/dev/null
done
pkill -f "portal/server.py"    2>/dev/null
pkill -f "portal/verificar.py" 2>/dev/null
pkill -f "wifi-lab.*tshark"    2>/dev/null
# dnsmasq del evil twin (si lo arrancamos nosotros)
pkill -x dnsmasq 2>/dev/null

echo -e "${Y}[*] Quitando reglas del portal cautivo (ufw sobre $IF_AP)…${N}"
# El portal abre DHCP en la Intel; lo quitamos si quedó puesto
while ufw status 2>/dev/null | grep -q "Anywhere on $IF_AP"; do
  ufw delete allow in on "$IF_AP" >/dev/null 2>&1 || break
done

echo -e "${Y}[*] Sacando las interfaces de monitor/AP → managed…${N}"
for IFACE in "$IF_ATACA" "$IF_AP"; do
  iw dev "$IFACE" info >/dev/null 2>&1 || continue
  ip link set "$IFACE" down 2>/dev/null
  iw dev "$IFACE" set type managed 2>/dev/null
  ip link set "$IFACE" up 2>/dev/null
done

# --- La Intel es tu WiFi de verdad: de vuelta a NetworkManager y reconecta ---
echo -e "${Y}[*] Devolviendo la Intel ($IF_AP) a NetworkManager…${N}"
nmcli dev set "$IF_AP" managed yes 2>/dev/null
nmcli dev connect "$IF_AP" >/dev/null 2>&1

# --- La antena TP-Link: por diseño NM la IGNORA (90-antena-auditoria.conf) ---
if [ "$ANTENA_NM" = 1 ]; then
  echo -e "${Y}[*] Entregando la antena TP-Link ($IF_ATACA) a NetworkManager (uso manual)…${N}"
  echo -e "${B}    (temporal; al reiniciar vuelve a quedar reservada para el lab)${N}"
  nmcli dev set "$IF_ATACA" managed yes 2>/dev/null
else
  echo -e "${B}[i] La antena TP-Link queda en managed pero reservada para el lab.${N}"
  echo -e "${B}    Para usarla como WiFi normal a mano:  sudo bash $0 --antena${N}"
fi

echo
echo -e "${G}[+] Listo. Estado de las interfaces:${N}"
iw dev 2>/dev/null | grep -E "Interface|type" | sed 's/^/   /'
echo
echo -e "${G}[+] Conexión actual:${N}"
nmcli -t -f DEVICE,STATE,CONNECTION dev 2>/dev/null | grep -E "wl" | sed 's/^/   /'
echo -e "\n${G}[+] Tarjetas listas para WiFi normal.${N}"
