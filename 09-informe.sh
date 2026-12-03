#!/usr/bin/env bash
# =============================================================================
#  09-informe.sh — Informe de auditoría WiFi en HTML (entregable profesional)
# =============================================================================
#  Escanea el entorno y genera un informe tipo auditoría: redes, cifrado, WPS,
#  nivel de riesgo y recomendaciones. HTML autocontenido -> ábrelo e imprímelo
#  a PDF. Un entregable así te diferencia ante el profe y en una entrevista.
#  Uso:   sudo bash 09-informe.sh
# =============================================================================
DIR="$(cd "$(dirname "$0")" && pwd)"; source "$DIR/lib.sh"; need_root "$@"
OUTDIR="$DIR/informes"; mkdir -p "$OUTDIR"
TS="$(date '+%Y%m%d-%H%M%S')"; OUT="$OUTDIR/informe-wifi-$TS.html"
Y='\033[1;33m'; G='\033[1;32m'; N='\033[0m'

info "Escaneando redes (nmcli)…"
RAW=$(nmcli --terse --fields SSID,CHAN,SIGNAL,SECURITY,BSSID dev wifi list --rescan yes 2>/dev/null)

info "Detectando WPS (wash, 12s) en $IF_ATACA…"
monitor_on "$IF_ATACA" "$CANAL" 2>/dev/null
WPS_BSSIDS=$(timeout 12 wash -i "$IF_ATACA" 2>/dev/null | grep -oiE "([0-9A-F]{2}:){5}[0-9A-F]{2}" | tr 'a-f' 'A-F' | sort -u)
monitor_off "$IF_ATACA" 2>/dev/null

# contadores
n_tot=0; n_open=0; n_wep=0; n_wps=0; n_wpa3=0; ROWS=""
while IFS= read -r line; do
  [ -z "$line" ] && continue
  safe=${line//\\:/§}; IFS=':' read -r ssid chan sig sec bssid <<< "$safe"; bssid=${bssid//§/:}
  [ -z "$ssid" ] && ssid="(oculta)"
  n_tot=$((n_tot+1))
  secU=$(echo "$sec" | tr 'a-z' 'A-Z'); bU=$(echo "$bssid" | tr 'a-f' 'A-F')
  wps="No"; echo "$WPS_BSSIDS" | grep -q "$bU" && { wps="Sí"; n_wps=$((n_wps+1)); }
  riesgo="OK"; clase="ok"
  if [ -z "$sec" ] || echo "$secU" | grep -q "ABIERT\|^$"; then riesgo="ABIERTA"; clase="malo"; n_open=$((n_open+1))
  elif echo "$secU" | grep -q "WEP"; then riesgo="WEP (roto)"; clase="malo"; n_wep=$((n_wep+1))
  elif echo "$secU" | grep -q "WPA3\|SAE"; then riesgo="Fuerte"; clase="bien"; n_wpa3=$((n_wpa3+1))
  elif [ "$wps" = "Sí" ]; then riesgo="WPS activo"; clase="medio"
  fi
  ROWS="$ROWS<tr class=\"$clase\"><td>$ssid</td><td>$bssid</td><td>$chan</td><td>${sig}%</td><td>${sec:-Abierta}</td><td>$wps</td><td>$riesgo</td></tr>"
done <<< "$RAW"

cat > "$OUT" <<HTML
<!doctype html><html lang=es><head><meta charset=utf-8><title>Auditoría WiFi — $TS</title>
<style>
body{font-family:-apple-system,Segoe UI,Roboto,sans-serif;margin:0;background:#0d1117;color:#e6edf3}
.h{background:#161b22;padding:24px 32px;border-bottom:3px solid #e0182f}
h1{margin:0;font-size:24px}.sub{color:#8b949e;font-size:13px;margin-top:4px}
.wrap{padding:24px 32px;max-width:1000px;margin:0 auto}
.cards{display:flex;gap:14px;flex-wrap:wrap;margin:18px 0}
.card{background:#161b22;border:1px solid #30363d;border-radius:10px;padding:14px 18px;min-width:120px}
.card b{font-size:26px;display:block}.card span{color:#8b949e;font-size:12px}
table{width:100%;border-collapse:collapse;margin-top:12px;font-size:14px}
th,td{padding:9px 12px;text-align:left;border-bottom:1px solid #21262d}
th{background:#161b22;color:#8b949e;text-transform:uppercase;font-size:11px}
tr.malo{background:rgba(224,24,47,.12)} tr.medio{background:rgba(240,166,35,.10)} tr.bien{background:rgba(63,185,80,.10)}
.rec{background:#161b22;border-left:4px solid #e0182f;padding:14px 18px;border-radius:8px;margin-top:10px;font-size:14px}
.foot{color:#6e7681;font-size:12px;margin-top:24px}
</style></head><body>
<div class=h><h1>🕷️ WI-HACK-FI — Informe de auditoría WiFi</h1>
<div class=sub>Generado: $(date '+%Y-%m-%d %H:%M')  ·  Entorno escaneado desde portátil con antena</div></div>
<div class=wrap>
<div class=cards>
<div class=card><b>$n_tot</b><span>redes detectadas</span></div>
<div class=card><b style="color:#f85149">$n_open</b><span>abiertas (sin clave)</span></div>
<div class=card><b style="color:#f85149">$n_wep</b><span>WEP (roto)</span></div>
<div class=card><b style="color:#f0a623">$n_wps</b><span>con WPS activo</span></div>
<div class=card><b style="color:#3fb950">$n_wpa3</b><span>WPA3 (fuerte)</span></div>
</div>
<table><tr><th>SSID</th><th>BSSID</th><th>Canal</th><th>Señal</th><th>Cifrado</th><th>WPS</th><th>Riesgo</th></tr>
$ROWS
</table>
<h3>Hallazgos y recomendaciones</h3>
<div class=rec>
<b>Redes abiertas ($n_open):</b> sin cifrado; cualquiera intercepta el tráfico. Recomendación: usar WPA2/WPA3.<br>
<b>WEP ($n_wep):</b> cifrado roto, se crackea en minutos. Migrar a WPA2/WPA3 ya.<br>
<b>WPS activo ($n_wps):</b> vulnerable a Pixie-Dust/PIN; <u>desactivar WPS</u> en el router.<br>
<b>WPA2-PSK:</b> fuerte si la clave es larga y no es de diccionario; evitar claves con ciudad+año, teléfono o defaults de ISP.<br>
<b>WPA3-SAE ($n_wpa3):</b> resiste ataques de diccionario offline; es lo recomendado.
</div>
<div class=foot>Informe educativo generado por WI-HACK-FI. Úsese solo sobre redes propias o con autorización escrita.</div>
</div></body></html>
HTML

chown "$SUDO_USER:" "$OUT" 2>/dev/null
echo -e "${G}[+] Informe generado:${N} $OUT"
echo -e "    Ábrelo:  xdg-open \"$OUT\"    (o pásalo al PC y ábrelo/imprime a PDF)"
