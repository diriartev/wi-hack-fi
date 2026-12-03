#!/usr/bin/env bash
# =============================================================================
#  11-probes.sh — Sniffing de PROBE REQUESTS (qué redes busca cada dispositivo)
# =============================================================================
#  Los celulares/portátiles van "preguntando" por las redes que conocen. Esto
#  los escucha y muestra: DISPOSITIVO (MAC) -> red que anda buscando. Sirve para
#  reconocimiento (saber qué redes frecuenta alguien) y es la base del ataque
#  Karma/MANA. Demo potente de privacidad/rastreo.
#
#  Salta entre los canales 2.4GHz (1,6,11) para ver más. Ctrl+C para parar.
#  !!  Solo con autorización.  !!
#  Uso:   sudo bash 11-probes.sh
# =============================================================================
DIR="$(cd "$(dirname "$0")" && pwd)"; source "$DIR/lib.sh"; need_root "$@"
LOG="$CAP_DIR/probes-$(date +%Y%m%d-%H%M%S).log"

limpiar(){ pkill -f "tshark -i $IF_ATACA" 2>/dev/null; kill "$HOP" 2>/dev/null; monitor_off "$IF_ATACA"; }
trap limpiar EXIT INT TERM

monitor_on "$IF_ATACA"
# saltar canales para cubrir más dispositivos
( while true; do for c in 1 6 11; do iw dev "$IF_ATACA" set channel "$c" 2>/dev/null; sleep 3; done; done ) & HOP=$!

info "Escuchando probe requests (dispositivo -> red buscada). Ctrl+C para parar."
info "Se guarda en: $LOG"
echo "-----------------------------------------------------------------"
# subtype 0x04 = probe request. Mostramos MAC origen + SSID solicitado.
stdbuf -oL tshark -i "$IF_ATACA" -l -Y 'wlan.fc.type_subtype==0x04 && wlan.ssid!=""' \
  -T fields -e wlan.sa -e wlan.ssid 2>/dev/null \
| stdbuf -oL awk -F'\t' '{printf "  %-18s busca -> %s\n", $1, $2; fflush()}' \
| tee -a "$LOG"
