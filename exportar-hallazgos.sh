#!/usr/bin/env bash
# =============================================================================
#  exportar-hallazgos.sh — Escaneo del entorno -> JSON + CSV + HTML + PDF + XLSX
# =============================================================================
#  Escanea TODAS las redes al alcance (pasivo), las clasifica por riesgo, les
#  pone el fabricante por OUI y lo vuelca a varios formatos con marca de tiempo:
#    - hallazgos-<fecha>.json   (para analizar / graficar)
#    - hallazgos-<fecha>.csv    (hoja de calculo simple)
#    - hallazgos-<fecha>.html   (informe visual con colores por riesgo)
#    - hallazgos-<fecha>.pdf    (si hay LibreOffice: entregable)
#    - hallazgos-<fecha>.xlsx   (si hay LibreOffice: Excel con la tabla)
#  NO ataca nada.
#  Uso:   sudo bash exportar-hallazgos.sh
# =============================================================================
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; source "$DIR/lib.sh"

OUT="$DIR/informes"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
TSV=$(mktemp)

info "Escaneando el entorno WiFi (pasivo)…"
escanear_redes > "$TSV" || { err "No veo redes (¿WiFi apagada?)."; rm -f "$TSV"; exit 1; }
TOTAL=$(wc -l < "$TSV")
ok "Vistas $TOTAL redes."

command -v libreoffice >/dev/null 2>&1 \
  && info "Generando JSON + CSV + HTML + PDF + XLSX…" \
  || warn "Sin LibreOffice: genero JSON + CSV + HTML (instala libreoffice para PDF/XLSX)."
FICHEROS=$(exportar_todo "$TSV" "$OUT" "$STAMP")
log_evento "exportar-hallazgos: $TOTAL redes -> hallazgos-$STAMP.*"

echo
echo -e "${B}  Resumen por riesgo:${N}"
for n in CRITICO ALTO MEDIO BAJO; do
  c=$(cut -f7 "$TSV" | grep -c "^$n$"); [ "$c" -gt 0 ] && printf "   %-8s %s\n" "$n" "$c"
done
echo
echo -e "${B}  Top por señal (las más cercanas):${N}"
sort -t$'\t' -k3 -nr "$TSV" | head -8 | \
  while IFS=$'\t' read -r ssid chan sig sec bssid vend nivel nota; do
    printf "   %-22s ch%-3s %3s%%  %-9s %-18s %s\n" "${ssid:0:22}" "$chan" "$sig" "$nivel" "${vend:0:18}" "$bssid"
  done

rm -f "$TSV"
echo
echo -e "${G}  Ficheros generados:${N}"
for f in $FICHEROS; do echo "   $f"; done
