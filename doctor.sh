#!/usr/bin/env bash
# =============================================================================
#  doctor.sh — Chequeo de salud del laboratorio WI-HACK-FI
# =============================================================================
#  Verifica que estan todas las herramientas, que las interfaces existen y que
#  la antena de ataque SOPORTA monitor + inyeccion (lo que de verdad importa).
#  No ataca nada: es solo diagnostico. Correlo tras instalar o en otra maquina.
#  Uso:   sudo bash doctor.sh          (sin root hace lo que puede)
# =============================================================================
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; source "$DIR/lib.sh"

echo
echo "  ======================================================"
echo "   WI-HACK-FI · doctor  (v${WHF_VERSION})"
echo "  ======================================================"
echo

FALLOS=0; AVISOS=0

chk(){ # chk "nombre bonito" comando-a-buscar  [opcional|critico]
  local nombre=$1 cmd=$2 nivel=${3:-critico}
  if command -v "$cmd" >/dev/null 2>&1; then
    printf "   ${G}[OK]${N}  %-22s %s\n" "$nombre" "($(command -v "$cmd"))"
  else
    if [ "$nivel" = "opcional" ]; then
      printf "   ${Y}[--]${N}  %-22s %s\n" "$nombre" "opcional, no instalado"
      AVISOS=$((AVISOS+1))
    else
      printf "   ${R}[XX]${N}  %-22s %s\n" "$nombre" "FALTA ($cmd)"
      FALLOS=$((FALLOS+1))
    fi
  fi
}

echo "  -- Captura / crackeo --------------------------------"
chk "aircrack-ng"   aircrack-ng
chk "airodump-ng"   airodump-ng
chk "aireplay-ng"   aireplay-ng
chk "hcxdumptool"   hcxdumptool
chk "hcxpcapngtool" hcxpcapngtool
chk "tshark"        tshark
chk "tcpdump"       tcpdump

echo "  -- Evil twin / AP -----------------------------------"
chk "hostapd"       hostapd
chk "dnsmasq"       dnsmasq
chk "python3"       python3
chk "hostapd-wpe"   hostapd-wpe  opcional
chk "hostapd-mana"  hostapd-mana opcional

echo "  -- WPS ----------------------------------------------"
chk "reaver"        reaver
chk "bully"         bully
chk "pixiewps"      pixiewps
chk "wash"          wash

echo "  -- Recon / extras -----------------------------------"
chk "bettercap"     bettercap
chk "mdk4"          mdk4
chk "kismet"        kismet       opcional
chk "cupp"          cupp         opcional
chk "macchanger"    macchanger
chk "ufw"           ufw

echo "  -- Datos / investigacion ----------------------------"
if [ -f "$OUI_DB" ]; then
  printf "   ${G}[OK]${N}  %-22s %s\n" "base OUI (fabricantes)" "$OUI_DB"
else
  printf "   ${Y}[--]${N}  %-22s %s\n" "base OUI (fabricantes)" "instala 'ieee-data' para ver fabricantes"
  AVISOS=$((AVISOS+1))
fi

echo
echo "  -- Interfaces WiFi ----------------------------------"
if iw dev "$IF_AP" info >/dev/null 2>&1; then
  printf "   ${G}[OK]${N}  AP/interna   %-18s\n" "$IF_AP"
else
  printf "   ${R}[XX]${N}  AP/interna   %-18s (no existe; revisa IF_AP en config.sh)\n" "$IF_AP"
  FALLOS=$((FALLOS+1))
fi
if iw dev "$IF_ATACA" info >/dev/null 2>&1; then
  printf "   ${G}[OK]${N}  antena ataca %-18s\n" "$IF_ATACA"
else
  printf "   ${R}[XX]${N}  antena ataca %-18s (no existe; revisa IF_ATACA en config.sh)\n" "$IF_ATACA"
  FALLOS=$((FALLOS+1))
fi

# --- Prueba REAL de monitor + inyeccion en la antena (necesita root) ---------
echo
echo "  -- Monitor + inyeccion en la antena -----------------"
if [ "$(id -u)" -ne 0 ]; then
  printf "   ${Y}[--]${N}  (ejecuta con sudo para probar monitor/inyeccion)\n"
  AVISOS=$((AVISOS+1))
elif ! iw dev "$IF_ATACA" info >/dev/null 2>&1; then
  printf "   ${R}[XX]${N}  no hay antena que probar\n"
else
  MODO_PREVIO=$(iw dev "$IF_ATACA" info 2>/dev/null | awk '/type/{print $2}')
  # Elegir un AP real para probar la inyeccion: el configurado si esta al
  # alcance, si no el MAS FUERTE del entorno. Asi el doctor funciona en
  # cualquier sitio, no solo en casa.
  AP_B=""; AP_C=""
  while IFS= read -r l; do
    [ -z "$l" ] && continue
    s=${l//\\:/§}; IFS=':' read -r sg ch bs <<< "$s"; bs=${bs//§/:}
    [ -z "$bs" ] && continue
    if [ "${bs^^}" = "${BSSID^^}" ]; then AP_B="$bs"; AP_C="$ch"; break; fi
    if [ -z "$AP_B" ] || { [ "${sg:-0}" -gt "${AP_SG:-0}" ] 2>/dev/null; }; then AP_B="$bs"; AP_C="$ch"; AP_SG="$sg"; fi
  done <<< "$(nmcli --terse --fields SIGNAL,CHAN,BSSID dev wifi list --rescan yes 2>/dev/null)"

  monitor_on "$IF_ATACA" "${AP_C:-$CANAL}" 2>/dev/null
  if iw dev "$IF_ATACA" info 2>/dev/null | grep -q monitor; then
    printf "   ${G}[OK]${N}  modo monitor activable\n"
    # Prueba de inyeccion dirigida al AP elegido. Volcar a fichero y luego grep:
    # evita que el SIGPIPE de 'grep -q' sobre aireplay (progreso con \r) dispare
    # un falso fallo por 'set -o pipefail'.
    if command -v aireplay-ng >/dev/null 2>&1; then
      TEST_A=(); [ -n "$AP_B" ] && TEST_A=(-a "$AP_B")
      APTEST=$(mktemp)
      timeout 15 aireplay-ng --test "${TEST_A[@]}" "$IF_ATACA" >"$APTEST" 2>&1 || true
      if grep -qiE "Injection is working|Ping \(min/avg/max\)|: *100%|/[0-9]+: *[1-9][0-9]*%" "$APTEST"; then
        printf "   ${G}[OK]${N}  inyeccion FUNCIONA (probada contra ${AP_B:-entorno})\n"
      else
        printf "   ${Y}[--]${N}  inyeccion no confirmada (no hay APs al alcance ahora; reintenta cerca de uno)\n"
        AVISOS=$((AVISOS+1))
      fi
      rm -f "$APTEST"
    fi
    monitor_off "$IF_ATACA" 2>/dev/null
    [ "$MODO_PREVIO" = "managed" ] && nmcli dev set "$IF_ATACA" managed yes 2>/dev/null
  else
    printf "   ${R}[XX]${N}  NO se pudo poner en monitor (driver?)\n"
    FALLOS=$((FALLOS+1))
  fi
fi

echo
echo "  ======================================================"
if [ "$FALLOS" -eq 0 ]; then
  echo -e "   ${G}LISTO.${N} Sin fallos criticos. Avisos: $AVISOS."
  echo "   El lab esta operativo. Lanza:  bash $DIR/lab.sh"
else
  echo -e "   ${R}HAY $FALLOS FALLO(S) CRITICO(S).${N} Avisos: $AVISOS."
  echo "   Instala lo que falte:  sudo bash $DIR/instalar.sh"
fi
echo "  ======================================================"
echo
exit "$FALLOS"
