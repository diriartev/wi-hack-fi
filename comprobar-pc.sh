#!/usr/bin/env bash
# =============================================================================
#  comprobar-pc.sh — ¿Está lista la conexión al PC principal (músculo)?
# =============================================================================
#  Chequea de punta a punta que puedes mandarle capturas al PC y crackear allá:
#  Tailscale arriba, el PC en el tailnet, SSH entra, envío (scp) de ida y vuelta,
#  y specs del PC (GPU, hashcat, espacio). También te dice por qué enlace sales
#  (cable / wifi / datos del móvil).
#  Uso:   bash comprobar-pc.sh
# =============================================================================
DIR="$(cd "$(dirname "$0")" && pwd)"; source "$DIR/config.sh" 2>/dev/null
G='\033[1;32m'; Y='\033[1;33m'; R='\033[1;31m'; C='\033[1;36m'; B='\033[1;34m'; N='\033[0m'
PC_HOST="${CRACK_HOST:-pc}"
OKS=0; FAILS=0
ok(){   printf "   ${G}[OK]${N}  %s\n" "$*"; OKS=$((OKS+1)); }
bad(){  printf "   ${R}[XX]${N}  %s\n" "$*"; FAILS=$((FAILS+1)); }
info(){ printf "   ${B}[*]${N}  %s\n" "$*"; }

echo
echo -e "${C}  ===== Comprobar conexión al PC principal ($PC_HOST) =====${N}"
echo

# 1. Enlace de salida del equipo antena ------------------------------------------------
UP=$(ip -o route show default | awk '{print $5}' | head -1)
case "$UP" in
  en*|eth*)  info "Sales por: CABLE ($UP)";;
  wl*)       info "Sales por: WiFi ($UP)";;
  enx*|usb*) info "Sales por: DATOS DEL MÓVIL / tether ($UP)";;
  *)         info "Sales por: $UP";;
esac

# 2. Tailscale en el equipo antena -----------------------------------------------------
if tailscale status >/dev/null 2>&1; then ok "Tailscale activo en este equipo"
else bad "Tailscale NO responde aquí  →  sudo tailscale up"; fi

# 3. ¿El PC está en el tailnet y online? -------------------------------------
PCLINE=$(tailscale status 2>/dev/null | grep -iE "\b${PC_HOST}\b" | head -1)
if [ -n "$PCLINE" ]; then
  if echo "$PCLINE" | grep -qi "offline"; then bad "El PC aparece pero está OFFLINE (enciéndelo / Tailscale en el PC)"
  else ok "El PC está en el tailnet"; fi
else
  info "No confirmo el PC por nombre en 'tailscale status' (sigo probando por SSH)"
fi

# 4. SSH + latencia -----------------------------------------------------------
T0=$(date +%s.%N)
if ssh -o ConnectTimeout=10 -o BatchMode=yes "$PC_HOST" 'true' 2>/dev/null; then
  T1=$(date +%s.%N); MS=$(awk "BEGIN{printf \"%.0f\", ($T1-$T0)*1000}")
  ok "SSH al PC entra (${MS} ms)"
else
  bad "SSH al PC NO entra (¿sshd en el PC? ¿ACL 22 en Tailscale?)"
  echo; echo -e "${R}  No hay conexión utilizable. Arregla lo de arriba y reintenta.${N}\n"
  exit 1
fi

# 5. Specs del PC (músculo) ---------------------------------------------------
info "Preguntando specs al PC…"
ssh -o BatchMode=yes "$PC_HOST" 'bash -s' <<'REMOTO' 2>/dev/null
  echo "   ── PC: $(hostname) · $(nproc) cores ──"
  hv=$(command -v hashcat >/dev/null 2>&1 && hashcat --version 2>/dev/null | head -1 || echo "NO INSTALADO")
  echo "   hashcat: $hv"
  gpu=$(hashcat -I 2>/dev/null | grep -iE "Name" | sed 's/^\s*/   /' | head -3)
  [ -n "$gpu" ] && echo "$gpu" || echo "   (GPU: no pude leer hashcat -I)"
  df -h "$HOME/wifi-capturas" 2>/dev/null | awk 'NR==2{print "   espacio en ~/wifi-capturas: "$4" libre"}'
  wl=$(ls "$HOME/wordlists"/*.txt 2>/dev/null | wc -l)
  echo "   wordlists en el PC: $wl"
REMOTO

# 6. Envío de ida y vuelta (scp real) ----------------------------------------
TMP=$(mktemp); echo "whf-ping-$(date +%s)" > "$TMP"
if scp -q -o ConnectTimeout=10 "$TMP" "$PC_HOST":/tmp/whf-ping.txt 2>/dev/null \
   && ssh -o BatchMode=yes "$PC_HOST" 'cat /tmp/whf-ping.txt && rm -f /tmp/whf-ping.txt' 2>/dev/null | grep -q whf-ping; then
  ok "Envío de archivos (scp) ida y vuelta funciona"
else
  bad "El scp falló (SSH entra pero no pude enviar/leer el archivo de prueba)"
fi
rm -f "$TMP"

echo
if [ "$FAILS" -eq 0 ]; then
  echo -e "${G}  TODO LISTO ✓  Puedes capturar y mandar al PC a crackear (opción c).${N}"
else
  echo -e "${Y}  Hay $FAILS problema(s). Revisa las líneas [XX] de arriba.${N}"
fi
echo
exit "$FAILS"
