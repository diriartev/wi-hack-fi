#!/usr/bin/env bash
# =============================================================================
#  12-cupp.sh — Wordlist A MEDIDA del objetivo (cupp)
# =============================================================================
#  cupp hace preguntas sobre la persona (nombre, pareja, mascota, fechas…) y
#  genera un diccionario personalizado. Muy efectivo: la gente usa datos suyos
#  en las claves. Combínalo con crackear-pro para un ataque dirigido.
#  Uso:   bash 12-cupp.sh
# =============================================================================
DIR="$(cd "$(dirname "$0")" && pwd)"; source "$DIR/config.sh" 2>/dev/null
command -v cupp >/dev/null || { echo "cupp no está instalado (sudo apt install cupp)"; exit 1; }
WLDIR="$DIR/wordlists"; mkdir -p "$WLDIR"; cd "$WLDIR"

echo "== Generador de wordlist a medida (cupp) =="
echo "Responde lo que sepas del objetivo (Enter para dejar en blanco)."
echo "La lista se guardará en: $WLDIR"
echo
cupp -i
echo
echo "[+] Listas en $WLDIR :"; ls -1 "$WLDIR"/*.txt 2>/dev/null
echo "[i] Para crackear con ella en el PC:"
echo "    scp <lista>.txt pc:~/wordlists/   &&   ssh pc 'hashcat -m22000 <hash> ~/wordlists/<lista>.txt'"
