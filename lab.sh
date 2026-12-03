#!/usr/bin/env bash
# =============================================================================
#  lab.sh — WI-HACK-FI · MENÚ ÚNICO del toolkit de auditoría WiFi
# =============================================================================
#  Escanea y elige el objetivo, lanza ataques, recon, defensa (WIDS), informes
#  y crackeo remoto en el PC. Todo desde un solo sitio.
#  Uso:   bash ~/wifi-lab/lab.sh      (pedirá sudo cuando haga falta)
# =============================================================================
DIR="$(cd "$(dirname "$0")" && pwd)"
[ -f "$DIR/config.sh" ] && source "$DIR/config.sh"
CAP_DIR="${CAP_DIR:-$HOME/capturas}"
CRACK_HOST="${CRACK_HOST:-pc}"   # alias SSH del equipo con GPU (ver config.example.sh)

R='\033[1;31m'; G='\033[1;32m'; Y='\033[1;33m'; B='\033[1;34m'; C='\033[1;36m'; N='\033[0m'
SEL_SSID=""; SEL_BSSID=""; SEL_CANAL=""; SEL_SEC=""
VER=$(cat "$DIR/VERSION" 2>/dev/null || echo "dev")

# --- Gate de consentimiento (una sola vez por equipo) -----------------------
consentimiento(){
  [ -f "$DIR/.consentimiento" ] && return 0
  clear
  echo -e "${R}  ┌──────────────────────────────────────────────────────────┐${N}"
  echo -e "${R}  │  WI-HACK-FI — AVISO DE USO LEGAL                           │${N}"
  echo -e "${R}  └──────────────────────────────────────────────────────────┘${N}"
  echo
  echo -e "   Esta herramienta es para auditar ${G}tus propias redes${N} o redes"
  echo -e "   con ${G}permiso escrito${N}. Atacar redes ajenas sin autorización es"
  echo -e "   ${R}delito${N}. La responsabilidad del uso es exclusivamente tuya."
  echo
  echo -ne "   Escribe ${Y}ACEPTO${N} para continuar: "; read -r r
  if [ "$r" = "ACEPTO" ]; then
    touch "$DIR/.consentimiento"
    echo -e "   ${G}Gracias. No se volverá a preguntar en este equipo.${N}"; sleep 1
  else
    echo -e "   ${R}No aceptado. Saliendo.${N}"; exit 1
  fi
}

cabecera(){
  clear
  local w=46 bar
  bar=$(printf '═%.0s' $(seq 1 $w))
  _linea(){ local t="$1" len=${#1} l r; l=$(( (w-len)/2 )); r=$(( w-len-l ))
            printf "${R}  ║${N}%*s%s%*s${R}║${N}\n" "$l" "" "$t" "$r" ""; }
  echo -e "${R}  ╔${bar}╗${N}"
  _linea "W I - H A C K - F I"
  _linea "auditoria WiFi . toolkit"
  echo -e "${R}  ╚${bar}╝${N}"
  echo -e "   ${B}v${VER}${N}"
  echo
  if [ -n "$SEL_SSID" ]; then
    echo -e "   🕷️  Objetivo: ${G}${SEL_SSID}${N} (${SEL_BSSID}) ch:${SEL_CANAL} ${SEL_SEC}"
  else
    echo -e "   🕷️  Objetivo: ${Y}(ninguno — elige con la opción e)${N}"
  fi
  echo
}

pausa(){ echo; echo -e "${B}  [Enter] para volver al menú…${N}"; read -r _; }

elegir_red(){
  echo -e "${Y}  Escaneando redes WiFi al alcance…${N}"
  local raw; raw=$(nmcli --terse --fields SSID,CHAN,SIGNAL,SECURITY,BSSID dev wifi list --rescan yes 2>/dev/null)
  [ -z "$raw" ] && { echo -e "${R}  No veo redes.${N}"; return 1; }
  local -a S_SSID S_CHAN S_SIG S_SEC S_BSSID; local i=0
  echo; printf "   ${C}%-3s %-26s %-4s %-5s %-14s %s${N}\n" "#" "SSID" "CH" "SEÑ" "SEGURIDAD" "BSSID"
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    local safe=${line//\\:/§}; IFS=':' read -r ssid chan sig sec bssid <<< "$safe"; bssid=${bssid//§/:}
    [ -z "$ssid" ] && ssid="<oculta>"; i=$((i+1))
    S_SSID[$i]="$ssid"; S_CHAN[$i]="$chan"; S_SIG[$i]="$sig"; S_SEC[$i]="$sec"; S_BSSID[$i]="$bssid"
    printf "   %-3s %-26s %-4s %-5s %-14s %s\n" "$i" "$ssid" "$chan" "$sig" "${sec:-Abierta}" "$bssid"
  done <<< "$raw"
  [ "$i" -eq 0 ] && { echo -e "${R}  Sin resultados.${N}"; return 1; }
  echo; echo -ne "   Elige el NÚMERO de la red (0 = cancelar): "; read -r n
  { [ "$n" = "0" ] || [ -z "${S_SSID[$n]:-}" ]; } && { echo "   Cancelado."; return 1; }
  SEL_SSID="${S_SSID[$n]}"; SEL_BSSID="${S_BSSID[$n]}"; SEL_CANAL="${S_CHAN[$n]}"; SEL_SEC="${S_SEC[$n]}"
  echo -e "${G}   ✓ Objetivo: $SEL_SSID ($SEL_BSSID) canal $SEL_CANAL [$SEL_SEC]${N}"
}

asegurar_objetivo(){
  if [ -z "$SEL_SSID" ]; then echo -e "${Y}  Primero elige la red objetivo.${N}\n"; elegir_red || return 1; fi
}

correr(){ sudo -E env SSID="$SEL_SSID" BSSID="$SEL_BSSID" CANAL="$SEL_CANAL" CLIENTE="" bash "$DIR/$1"; }

ver_claves(){
  echo -e "\n${C}=== Credenciales de portal (evil twin) — red + clave ===${N}"
  if [ -s "$DIR/portal/capturadas.log" ]; then cat "$DIR/portal/capturadas.log"; else echo "   (aún no hay nada)"; fi
  [ -s "$DIR/portal/wps-claves.log" ] && { echo -e "\n${C}=== Claves por WPS ===${N}"; cat "$DIR/portal/wps-claves.log"; }
  echo -e "\n${C}=== Capturas de handshake/PMKID (qué red es cada archivo) ===${N}"
  shopt -s nullglob; local hay=0
  for f in "$CAP_DIR"/*.hc22000; do
    local red; red=$(python3 -c "import sys;print(bytes.fromhex(sys.argv[1]).decode('utf-8','ignore'))" "$(cut -d'*' -f6 "$f" 2>/dev/null | head -1)" 2>/dev/null)
    printf "   red: %-22s archivo: %s\n" "${red:-?}" "$(basename "$f")"; hay=1
  done
  [ "$hay" = 0 ] && echo "   (ninguna)"
  echo -e "\n${C}=== Claves WPA crackeadas en el PC (red → clave) ===${N}"
  ssh -o ConnectTimeout=6 -o BatchMode=yes "$CRACK_HOST" \
      "hashcat -m 22000 --potfile-path ~/wifi-capturas/hashcat.potfile --show ~/wifi-capturas/*.hc22000 2>/dev/null" \
      2>/dev/null || echo "   (equipo con GPU no accesible)"
}

menu(){
  cabecera
  echo -e "   ${C}── ATAQUES ────────────────────────────────${N}"
  echo -e "   ${G}1${N}) 🎭 Evil twin + portal     ${B}PSK → clave en texto plano${N}"
  echo -e "   ${G}2${N}) 🤝 Handshake WPA2         ${B}captura → crackear en GPU${N}"
  echo -e "   ${G}3${N}) 📡 PMKID (una red)        ${B}sin cliente${N}"
  echo -e "   ${G}4${N}) 📍 WPS Pixie-Dust         ${B}PIN + clave WPA directa${N}"
  echo -e "   ${G}5${N}) 🏢 Evil twin Enterprise   ${B}redes de usuario+clave${N}"
  echo -e "   ${G}6${N}) 🎣 Karma / MANA           ${B}atrae clientes por sus probes${N}"
  echo -e "   ${C}── RECON ──────────────────────────────────${N}"
  echo -e "   ${G}7${N}) 🌐 PMKID multicanal       ${B}barre TODAS las redes${N}"
  echo -e "   ${G}8${N}) 👂 Probe requests         ${B}qué red busca cada equipo${N}"
  echo -e "   ${G}9${N}) 🗺️ Kismet (survey)        ${B}mapa pasivo (web :2501)${N}"
  echo -e "   ${G}t${N}) 🛰️ bettercap              ${B}framework pro: recon+captura${N}"
  echo -e "   ${C}── AUTO / DEFENSA / INFORMES ──────────────${N}"
  echo -e "   ${G}a${N}) 🤖 Auto-auditoría         ${B}escanea y eliges objetivos (o todas)${N}"
  echo -e "   ${G}h${N}) 📊 Exportar hallazgos     ${B}JSON/CSV + riesgo + fabricante${N}"
  echo -e "   ${G}d${N}) 🛡️ WIDS detector          ${B}detecta deauth / evil twin${N}"
  echo -e "   ${G}f${N}) 📄 Informe de auditoría   ${B}HTML (entregable)${N}"
  echo -e "   ${C}── CRACKEO (músculo del PC) ───────────────${N}"
  echo -e "   ${G}p${N}) 🔌 Comprobar conexión al PC  ${B}(¿listo para mandar?)${N}"
  echo -e "   ${G}c${N}) 💪 Crackear captura en el PC ${B}(tu GPU por Tailscale)${N}"
  echo -e "   ${G}g${N}) 🧬 Generar wordlist a medida ${B}(cupp)${N}"
  echo -e "   ${G}x${N}) ⚡ Benchmark de la GPU${N}"
  echo -e "   ${C}── HERRAMIENTAS ───────────────────────────${N}"
  echo -e "   ${G}e${N}) 🎯 Elegir / escanear red objetivo"
  echo -e "   ${G}v${N}) 🔑 Ver claves y capturas"
  echo -e "   ${G}r${N}) 🩹 Resetear adaptador WiFi"
  echo -e "   ${G}n${N}) 📶 Dejar tarjetas NORMALES  ${B}(salir de monitor, WiFi usable)${N}"
  echo -e "   ${G}o${N}) 🩺 Doctor (chequeo del lab)"
  echo -e "   ${G}s${N}) 🔎 Estado del lab"
  echo -e "   ${G}0${N}) 🚪 Salir (restaura las tarjetas)"
  echo; echo -ne "   Elige una opción: "; read -r op
  case "${op,,}" in
    1) asegurar_objetivo || { pausa; return; }; echo -e "\n${Y}>> EVIL TWIN sobre '$SEL_SSID' (se cierra solo al capturar; Ctrl+C para parar)${N}\n"; sleep 1
       correr "04-evil-twin-portal.sh"; pausa ;;
    2) asegurar_objetivo || { pausa; return; }; echo -e "\n${Y}>> HANDSHAKE WPA2 sobre '$SEL_SSID'…${N}\n"; sleep 1
       correr "03-handshake.sh"
       echo; echo -ne "${C}  ¿Crackear ahora en el PC? [s/N]: ${N}"; read -r cr; [[ "$cr" =~ ^[sS] ]] && bash "$DIR/crackear-en-pc.sh"; pausa ;;
    3) asegurar_objetivo || { pausa; return; }; echo -e "\n${Y}>> PMKID sobre '$SEL_SSID'…${N}\n"; sleep 1
       correr "01-captura-pmkid.sh"; pausa ;;
    4) asegurar_objetivo || { pausa; return; }; echo -e "\n${Y}>> WPS PIXIE-DUST sobre '$SEL_SSID'…${N}\n"; sleep 1
       correr "06-wps.sh"; pausa ;;
    5) asegurar_objetivo || { pausa; return; }; echo -e "\n${Y}>> EVIL TWIN ENTERPRISE sobre '$SEL_SSID'…${N}\n"; sleep 1
       correr "05-evil-twin-enterprise.sh"; pausa ;;
    6) echo -e "\n${Y}>> KARMA / MANA (señuelo que atrae clientes)… Ctrl+C para parar${N}\n"; sleep 1
       correr "14-karma-mana.sh"; pausa ;;
    7) echo -e "\n${Y}>> PMKID MULTICANAL (barrido del entorno)…${N}\n"; sleep 1
       correr "10-pmkid-multi.sh"; pausa ;;
    8) echo -e "\n${Y}>> PROBE REQUESTS… Ctrl+C para parar${N}\n"; sleep 1
       correr "11-probes.sh"; pausa ;;
    9) echo -e "\n${Y}>> KISMET (survey). Abre http://localhost:2501 ; Ctrl+C para parar${N}\n"; sleep 1
       correr "13-kismet.sh"; pausa ;;
    t) asegurar_objetivo || { pausa; return; }; echo -e "\n${Y}>> bettercap sobre '$SEL_SSID'…${N}\n"; sleep 1
       correr "07-bettercap.sh"; pausa ;;
    a) echo -e "\n${Y}>> AUTO-AUDITORÍA (solo redes en autorizadas.txt)${N}"
       echo -ne "${C}  Modo: [1] normal  [2] pasivo (solo recon)  [3] + WPS : ${N}"; read -r m
       case "$m" in
         2) sudo bash "$DIR/15-auto-auditoria.sh" --pasivo ;;
         3) sudo bash "$DIR/15-auto-auditoria.sh" --wps ;;
         *) sudo bash "$DIR/15-auto-auditoria.sh" ;;
       esac; pausa ;;
    h) echo -e "\n${Y}>> Exportando hallazgos del entorno (JSON/CSV)…${N}\n"; sleep 1
       sudo bash "$DIR/exportar-hallazgos.sh"; pausa ;;
    d) echo -e "\n${Y}>> WIDS detector (canal ${SEL_CANAL:-config})… Ctrl+C para parar${N}\n"; sleep 1
       correr "08-wids.sh"; pausa ;;
    f) echo -e "\n${Y}>> Generando informe de auditoría (HTML)…${N}\n"; sleep 1
       correr "09-informe.sh"; pausa ;;
    p) echo -e "\n${Y}>> Comprobando la conexión al PC…${N}\n"; sleep 1
       bash "$DIR/comprobar-pc.sh"; pausa ;;
    c) echo -e "\n${Y}>> Crackeando una captura en el PC…${N}\n"; sleep 1
       bash "$DIR/crackear-en-pc.sh"; pausa ;;
    g) echo -e "\n${Y}>> Generador de wordlist a medida (cupp)…${N}\n"; sleep 1
       bash "$DIR/12-cupp.sh"; pausa ;;
    x) echo -e "\n${Y}>> Benchmark de la GPU del PC…${N}\n"; sleep 1
       ssh -o ConnectTimeout=8 -t "$CRACK_HOST" "hashcat -b -m 22000" 2>/dev/null || echo "   (equipo con GPU no accesible)"; pausa ;;
    e) elegir_red; pausa ;;
    v) ver_claves; pausa ;;
    r) echo -e "\n${Y}>> Reseteando adaptador WiFi…${N}\n"; sleep 1
       sudo bash "$DIR/reset-adaptador.sh"; pausa ;;
    o) echo -e "\n${Y}>> Doctor: chequeo del lab…${N}\n"; sleep 1
       sudo bash "$DIR/doctor.sh"; pausa ;;
    n) echo -e "\n${Y}>> Dejando las tarjetas en modo normal (WiFi usable)…${N}\n"; sleep 1
       echo -ne "${C}  ¿Incluir también la antena TP-Link para usarla a mano? [s/N]: ${N}"; read -r an
       if [[ "$an" =~ ^[sS] ]]; then sudo bash "$DIR/restaurar-tarjetas.sh" --antena
       else sudo bash "$DIR/restaurar-tarjetas.sh"; fi; pausa ;;
    s) echo -e "\n${C}=== Interfaces WiFi y su modo ===${N}"; iw dev 2>/dev/null | grep -E "Interface|type|channel"
       echo -e "\n${C}=== Red actual ===${N}"; nmcli -t -f DEVICE,STATE,CONNECTION dev 2>/dev/null | grep -E "wl|en"; pausa ;;
    0) echo -e "\n${Y}>> Restaurando las tarjetas a modo normal antes de salir…${N}\n"; sleep 1
       sudo bash "$DIR/restaurar-tarjetas.sh"
       echo -e "\n${G}  Hasta la próxima, hacker. 🕷️${N}\n"; exit 0 ;;
    *) ;;
  esac
}

consentimiento
while true; do menu; done
