#!/usr/bin/env bash
# =============================================================================
#  08-wids.sh — WIDS: detector de ataques WiFi (lado DEFENSIVO / blue team)
# =============================================================================
#  Escucha el aire y ALERTA cuando detecta:
#    - FLOOD de DEAUTH / disassoc  (lo que hace un evil twin para echarte)
#    - EVIL TWIN: un mismo SSID anunciado por VARIOS BSSID (clon sospechoso)
#  Saber detectar estos ataques (no solo hacerlos) es lo que te hace ver
#  completo ante el profe y vale oro en trabajos de SOC/blue team.
#
#  Uso:   sudo bash 08-wids.sh
# =============================================================================
DIR="$(cd "$(dirname "$0")" && pwd)"; source "$DIR/lib.sh"; need_root "$@"
command -v tshark >/dev/null || { err "Falta tshark (sudo apt install tshark)."; exit 1; }

limpiar(){ pkill -f "tshark -i $IF_ATACA" 2>/dev/null; monitor_off "$IF_ATACA"; }
trap limpiar EXIT INT TERM

R='\033[1;31m'; G='\033[1;32m'; Y='\033[1;33m'; C='\033[1;36m'; N='\033[0m'
monitor_on "$IF_ATACA" "$CANAL"
info "WIDS activo en canal $CANAL. Escuchando ataques… (Ctrl+C para parar)"
echo -e "${C}--------------------------------------------------------------${N}"

# --- 1. Detector de EVIL TWIN en segundo plano (SSID con varios BSSID) -------
(
  while true; do
    sleep 20
    dup=$(timeout 10 tshark -i "$IF_ATACA" -a duration:8 -Y 'wlan.fc.type_subtype==0x08' \
            -T fields -e wlan.ssid -e wlan.bssid 2>/dev/null | sort -u \
          | awk 'NF==2{c[$1]=c[$1]" "$2} END{for(s in c){n=split(c[s],a," ");if(n>1)print s" -> "c[s]}}')
    [ -n "$dup" ] && echo -e "${R}[EVIL-TWIN?] SSID anunciado por varios BSSID:${N}\n$dup"
  done
) & BGPID=$!

# --- 2. Detector de DEAUTH flood (en vivo) ----------------------------------
# subtype 0x0c = deauth, 0x0a = disassoc. Contamos por ventanas de ~5s.
stdbuf -oL tshark -i "$IF_ATACA" -l \
  -Y 'wlan.fc.type_subtype==0x0c || wlan.fc.type_subtype==0x0a' \
  -T fields -e wlan.sa -e wlan.da 2>/dev/null \
| awk -v R="$R" -v G="$G" -v Y="$Y" -v N="$N" '
  { c++; t=systime();
    if (w=="") w=t;
    if (t-w>=5) {
      if (c>=20) printf "%s[ALERTA] DEAUTH FLOOD: %d frames en 5s (posible evil twin atacando)%s\n", R, c, N;
      else if (c>0) printf "%s[info] %d deauth/disassoc en 5s (normal bajo)%s\n", Y, c, N;
      c=0; w=t;
    }
  }'
kill "$BGPID" 2>/dev/null
