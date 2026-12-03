#!/usr/bin/env bash
# =============================================================================
#  crackear-en-pc.sh — El equipo antena (antena) manda la captura y el PC pone el MÚSCULO
# =============================================================================
#  El portátil captura; el crackeo pesado corre en tu PC (tu GPU) por Tailscale.
#  Envía la captura, dispara hashcat allá y te muestra la clave aquí.
#
#  Uso:   bash crackear-en-pc.sh [archivo.hc22000] [--full]
#         sin archivo -> te deja ELEGIR cuál mandar (o Enter = la más reciente)
# =============================================================================
DIR="$(cd "$(dirname "$0")" && pwd)"; source "$DIR/config.sh" 2>/dev/null
G='\033[1;32m'; Y='\033[1;33m'; R='\033[1;31m'; C='\033[1;36m'; B='\033[1;34m'; N='\033[0m'
PC_HOST="${CRACK_HOST:-pc}"

FULL=""; HS=""
for a in "$@"; do
  if [ "$a" = "--full" ]; then FULL="--full"
  elif [ -z "$HS" ]; then HS="$a"; fi
done

# ESSID (nombre de red) de un .hc22000, para saber QUÉ es cada captura
essid_de(){ local h; h=$(cut -d'*' -f6 "$1" 2>/dev/null | head -1)
  python3 -c "import sys;print(bytes.fromhex(sys.argv[1]).decode('utf-8','ignore'))" "$h" 2>/dev/null; }

# Selector de captura (si no se pasó archivo)
elegir_captura(){
  local -a F; mapfile -t F < <(ls -t "$CAP_DIR"/*.hc22000 2>/dev/null)
  [ "${#F[@]}" -eq 0 ] && return 1
  if [ "${#F[@]}" -eq 1 ]; then echo "${F[0]}"; return 0; fi
  >&2 echo -e "${C}  Capturas disponibles (la más reciente arriba):${N}"
  local i=0 f e
  for f in "${F[@]}"; do i=$((i+1)); e=$(essid_de "$f")
    >&2 printf "   %2d) %-22s %-34s %s\n" "$i" "${e:-?}" "$(basename "$f")" "$(date -r "$f" '+%m-%d %H:%M')"
  done
  >&2 echo -ne "   ${Y}Elige número (Enter = la más reciente): ${N}"
  local n; read -r n </dev/tty
  { [ -n "$n" ] && [[ "$n" =~ ^[0-9]+$ ]] && [ -n "${F[$((n-1))]:-}" ]; } && { echo "${F[$((n-1))]}"; return 0; }
  echo "${F[0]}"; return 0
}

# Conexión al PC con REINTENTO (ya no te saca al menú si falla una vez)
conectar_pc(){
  while true; do
    echo -e "${Y}[*] Probando conexión con el PC ($PC_HOST) por Tailscale…${N}"
    if ssh -o ConnectTimeout=8 -o BatchMode=yes "$PC_HOST" 'true' 2>/dev/null; then
      echo -e "${G}[+] PC accesible.${N}"; return 0
    fi
    echo -e "${R}[x] No llego al PC por SSH.${N}"
    if ! tailscale status >/dev/null 2>&1; then
      echo -e "   - Tailscale no responde en el equipo antena → prueba:  ${C}sudo tailscale up${N}"
    elif ! tailscale status 2>/dev/null | grep -qiE "$PC_HOST"; then
      echo -e "   - El PC no aparece en el tailnet (¿encendido? ¿Tailscale arriba en el PC?)"
    else
      echo -e "   - El PC está en el tailnet pero SSH no entra (¿sshd? ¿ACL 22?)."
    fi
    echo -ne "   ${C}[r] reintentar · [Enter] cancelar: ${N}"
    local o; read -r o </dev/tty
    [[ "$o" =~ ^[rR] ]] || return 1
  done
}

# --- Elegir la captura ------------------------------------------------------
if [ -z "$HS" ]; then
  HS=$(elegir_captura) || { echo -e "${R}No hay .hc22000 que crackear. Captura algo primero (opción 2/3).${N}"; exit 1; }
fi
[ ! -f "$HS" ] && { echo -e "${R}No existe el archivo: $HS${N}"; exit 1; }
BASE=$(basename "$HS"); ESSID=$(essid_de "$HS")
echo -e "${B}[*] Captura: $BASE  (red: ${ESSID:-?})${N}"

# --- Conectar (con reintento) ----------------------------------------------
conectar_pc || { echo -e "${Y}Cancelado. La conexión al PC no se pudo establecer.${N}"; exit 1; }

# --- Enviar -----------------------------------------------------------------
echo -e "${Y}[*] Enviando $BASE al PC (~/wifi-capturas/)…${N}"
ssh -o BatchMode=yes "$PC_HOST" 'mkdir -p ~/wifi-capturas' 2>/dev/null
if ! scp -q "$HS" "$PC_HOST":~/wifi-capturas/; then
  echo -e "${R}[x] Falló el envío (scp).${N}"
  echo -ne "   ${C}[r] reintentar envío · [Enter] cancelar: ${N}"; read -r o </dev/tty
  [[ "$o" =~ ^[rR] ]] && scp -q "$HS" "$PC_HOST":~/wifi-capturas/ || { echo "Cancelado."; exit 1; }
fi
echo -e "${G}[+] Enviada.${N}"

# --- Crackear en la GPU del PC ---------------------------------------------
echo -e "${C}[*] Crackeando en tu GPU con estrategia PRO por etapas…${N}"
echo -e "${C}    (nombre de red → defaults ISP → colombia → generales → reglas → máscaras)${N}"
echo -e "${C}    Ctrl+C aquí NO detiene el PC; el crackeo sigue allá.${N}\n"
ssh -t "$PC_HOST" "~/.local/bin/crackear-pro ~/wifi-capturas/$BASE $FULL"

echo
echo -e "${G}[+] Si arriba salió una línea 'RED:clave', esa es la contraseña. 🎉${N}"
echo -e "    Reverla:  ssh $PC_HOST \"hashcat -m 22000 --potfile-path ~/wifi-capturas/hashcat.potfile --show ~/wifi-capturas/$BASE\""
echo -e "    Más a fondo (máscaras largas):  bash $0 $BASE --full"
