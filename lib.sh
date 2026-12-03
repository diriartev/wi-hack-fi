#!/usr/bin/env bash
# =============================================================================
#  wifi-lab / lib.sh — funciones comunes (no se ejecuta solo; lo cargan los demás)
# =============================================================================
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DIR/config.sh"

# Version del toolkit (se lee de VERSION si existe)
WHF_VERSION="$(cat "$DIR/VERSION" 2>/dev/null || echo "dev")"

# Colores para que se lea bonito
R=$'\e[1;31m'; G=$'\e[1;32m'; Y=$'\e[1;33m'; B=$'\e[1;34m'; C=$'\e[1;36m'; N=$'\e[0m'
info(){ echo "${B}[*]${N} $*"; }
ok(){   echo "${G}[+]${N} $*"; }
warn(){ echo "${Y}[!]${N} $*"; }
err(){  echo "${R}[x]${N} $*" >&2; }

need_root(){ [ "$(id -u)" -eq 0 ] || { exec sudo -E bash "$0" "$@"; }; }

# Pone una interfaz en modo monitor en un canal
monitor_on(){ local i=$1 c=${2:-}
  ip link set "$i" down
  iw dev "$i" set type monitor
  ip link set "$i" up
  [ -n "$c" ] && iw dev "$i" set channel "$c"
  # Potencia al máximo que permita tu país (reg domain). Best-effort: si la
  # tarjeta no acepta ese valor, se queda en su automático sin fallar.
  iw dev "$i" set txpower fixed "${TXPOWER_MBM:-2000}" 2>/dev/null || true
  return 0
}
# Devuelve la interfaz a modo normal (managed)
monitor_off(){ local i=$1
  ip link set "$i" down 2>/dev/null
  iw dev "$i" set type managed 2>/dev/null
  ip link set "$i" up 2>/dev/null
}

# --- Firewall del portal cautivo --------------------------------------------
#  Tu ufw tiene politica DROP (solo SSH por Tailscale). Los ataques con portal
#  (evil twin / enterprise) necesitan dejar pasar DHCP/DNS/HTTP de los clientes
#  SOLO en la tarjeta del AP ($IF_AP) y SOLO mientras dura el ataque.
#  portal_fw_on  -> abre justo al entrar al ataque.
#  portal_fw_off -> cierra al salir (en bucle: borra duplicados si quedaron).
#  Asi nunca se queda abierto entre usos ni pierde la funcionalidad.
portal_fw_on(){  ufw allow in on "$IF_AP" >/dev/null 2>&1; }
portal_fw_off(){ local n=0
  while ufw status 2>/dev/null | grep -q "Anywhere on $IF_AP"; do
    ufw delete allow in on "$IF_AP" >/dev/null 2>&1 || break
    n=$((n+1)); [ "$n" -ge 10 ] && break
  done; }

# Filtro BPF que limita hcxdumptool/tcpdump a hablar SOLO con nuestro BSSID
bpf_solo_objetivo(){ local i=$1 out=$2 b; b=$(echo "$BSSID" | tr -d ':' | tr 'A-F' 'a-f')
  tcpdump -s65535 -y IEEE802_11_RADIO \
    "wlan addr1 $b or wlan addr2 $b or wlan addr3 $b" -ddd > "$out" 2>/dev/null
}

# --- Fabricante por OUI (los 3 primeros octetos de la MAC) -------------------
#  Usa la base local de IEEE (paquete ieee-data). Si no esta, devuelve "?".
OUI_DB="${OUI_DB:-/usr/share/ieee-data/oui.txt}"
[ -f "$OUI_DB" ] || OUI_DB="/var/lib/ieee-data/oui.txt"
oui_lookup(){ local mac=${1:-} pre v
  [ -z "$mac" ] && { echo "?"; return; }
  pre=$(echo "$mac" | tr 'a-f' 'A-F' | tr ':' '-' | cut -d- -f1-3)
  [ -f "$OUI_DB" ] || { echo "?"; return; }
  v=$(grep -i -m1 "^$pre" "$OUI_DB" 2>/dev/null | sed -E 's/^[0-9A-Fa-f-]+[[:space:]]+\(hex\)[[:space:]]+//')
  echo "${v:-?}"
}

# --- Registro de eventos (bitacora reproducible para investigacion) ----------
#  Cada accion relevante deja una linea con marca de tiempo en LOG_DIR/eventos.log
LOG_DIR="${LOG_DIR:-$DIR/logs}"
log_evento(){ mkdir -p "$LOG_DIR" 2>/dev/null
  echo "$(date '+%Y-%m-%d %H:%M:%S')  [$(basename "${0:-whf}")]  $*" >> "$LOG_DIR/eventos.log"
}

# --- Clasificacion de riesgo de una red por su cifrado -----------------------
#  Devuelve  NIVEL|explicacion   (NIVEL = CRITICO|ALTO|MEDIO|BAJO)
clasificar_riesgo(){ local s; s=$(echo "${1:-}" | tr 'a-z' 'A-Z')
  if [ -z "$s" ] || [ "$s" = "--" ]; then echo "ALTO|Abierta sin cifrado (cualquiera entra)"; return; fi
  case "$s" in
    *WEP*)             echo "CRITICO|WEP roto, crackeable en minutos" ;;
    *SAE*|*WPA3*)
      if [[ "$s" == *WPA2* ]]; then echo "MEDIO|WPA2/WPA3 transicion (atacable por downgrade a WPA2)"
      else echo "BAJO|WPA3-SAE sin crackeo offline practico"; fi ;;
    *802.1X*)          echo "MEDIO|Enterprise 802.1X (evil twin RADIUS, modulo 05)" ;;
    *WPA2*)            echo "MEDIO|WPA2-PSK (PMKID/handshake + GPU, o WPS)" ;;
    *WPA*)             echo "ALTO|WPA1 debil" ;;
    *)                 echo "MEDIO|$s" ;;
  esac
}

# --- Escaneo del entorno -> TSV --------------------------------------------
#  Emite una linea por red:  SSID \t CH \t SENAL \t SEGURIDAD \t BSSID \t FABRICANTE \t NIVEL \t NOTA
#  (usa wlp4s0/managed; es pasivo, no desconecta nada).
escanear_redes(){ local raw line safe ssid chan sig sec bssid vend nivel nota
  raw=$(nmcli --terse --fields SSID,CHAN,SIGNAL,SECURITY,BSSID dev wifi list --rescan yes 2>/dev/null)
  [ -z "$raw" ] && return 1
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    safe=${line//\\:/§}; IFS=':' read -r ssid chan sig sec bssid <<< "$safe"; bssid=${bssid//§/:}
    [ -z "$ssid" ] && ssid="<oculta>"
    vend=$(oui_lookup "$bssid")
    IFS='|' read -r nivel nota <<< "$(clasificar_riesgo "$sec")"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$ssid" "$chan" "$sig" "${sec:-Abierta}" "$bssid" "$vend" "$nivel" "$nota"
  done <<< "$raw"
}

# --- TSV -> JSON (hallazgos para investigacion) ------------------------------
#  Se apoya en python3 (ya es dependencia) para escapar bien cualquier SSID con
#  bytes raros / caracteres de control y producir JSON siempre valido.
tsv_a_json(){ local tsv=$1
  WHF_TSV="$tsv" WHF_VERS="$WHF_VERSION" python3 -I - <<'PY'
import os, json, datetime
rows = []
with open(os.environ["WHF_TSV"], encoding="utf-8", errors="replace") as f:
    for line in f:
        p = line.rstrip("\n").split("\t")
        if len(p) < 8 or not p[4]:
            continue
        ssid, chan, sig, sec, bssid, vend, nivel, nota = p[:8]
        try: sig = int(sig)
        except ValueError: sig = 0
        rows.append({"ssid": ssid, "canal": chan, "senal": sig, "seguridad": sec,
                     "bssid": bssid, "fabricante": vend, "riesgo": nivel, "nota": nota})
out = {"toolkit": "WI-HACK-FI",
       "version": os.environ.get("WHF_VERS", "dev"),
       "generado": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
       "total": len(rows),
       "redes": rows}
print(json.dumps(out, ensure_ascii=False, indent=2))
PY
}

# --- TSV -> CSV --------------------------------------------------------------
tsv_a_csv(){ local tsv=$1
  echo "ssid,canal,senal,seguridad,bssid,fabricante,riesgo,nota"
  while IFS=$'\t' read -r ssid chan sig sec bssid vend nivel nota; do
    [ -z "${bssid:-}" ] && continue
    _c(){ echo "\"$(echo "$1" | sed 's/"/""/g')\""; }
    printf '%s,%s,%s,%s,%s,%s,%s,%s\n' \
      "$(_c "$ssid")" "$chan" "${sig:-0}" "$(_c "$sec")" "$bssid" "$(_c "$vend")" "$nivel" "$(_c "$nota")"
  done < "$tsv"
}

# --- TSV -> HTML con estilo (informe visual, print-to-PDF / base para LibreOffice)
tsv_a_html(){ local tsv=$1
  WHF_TSV="$tsv" WHF_VERS="$WHF_VERSION" python3 -I - <<'PY'
import os, html, datetime
rows=[]
with open(os.environ["WHF_TSV"], encoding="utf-8", errors="replace") as f:
    for line in f:
        p=line.rstrip("\n").split("\t")
        if len(p)<8 or not p[4]: continue
        rows.append(p[:8])
orden={"CRITICO":0,"ALTO":1,"MEDIO":2,"BAJO":3}
rows.sort(key=lambda r:(orden.get(r[6],9), -int(r[2]) if r[2].isdigit() else 0))
col={"CRITICO":"#c0392b","ALTO":"#e67e22","MEDIO":"#f1c40f","BAJO":"#27ae60"}
cnt={k:sum(1 for r in rows if r[6]==k) for k in orden}
vers=os.environ.get("WHF_VERS","dev")
now=datetime.datetime.now().astimezone().strftime("%Y-%m-%d %H:%M")
def e(x): return html.escape(x, quote=True)
cards="".join(
  f'<div class="card" style="border-top:4px solid {col[k]}"><div class="n">{cnt[k]}</div><div class="l">{k}</div></div>'
  for k in orden)
trs=[]
for i,r in enumerate(rows,1):
    ssid,chan,sig,sec,bssid,vend,nivel,nota=r
    badge=f'<span class="badge" style="background:{col.get(nivel,"#777")}">{e(nivel)}</span>'
    trs.append(f"<tr><td>{i}</td><td class='ssid'>{e(ssid)}</td><td class='mono'>{e(bssid)}</td>"
               f"<td>{e(chan)}</td><td>{e(sig)}%</td><td>{e(sec)}</td><td>{e(vend)}</td>"
               f"<td>{badge}</td><td class='nota'>{e(nota)}</td></tr>")
print(f"""<!doctype html><html lang="es"><head><meta charset="utf-8">
<title>WI-HACK-FI — Informe de hallazgos</title><style>
*{{box-sizing:border-box}} body{{font-family:'DejaVu Sans',Arial,sans-serif;color:#222;margin:0;padding:28px;background:#fff}}
h1{{margin:0;font-size:24px;color:#111}} .sub{{color:#666;font-size:12px;margin:4px 0 18px}}
.cards{{display:flex;gap:12px;margin-bottom:20px;flex-wrap:wrap}}
.card{{flex:1;min-width:110px;background:#f7f7f9;border-radius:8px;padding:12px 14px;text-align:center}}
.card .n{{font-size:28px;font-weight:700}} .card .l{{font-size:11px;letter-spacing:1px;color:#555}}
table{{width:100%;border-collapse:collapse;font-size:12px}}
th{{background:#222;color:#fff;text-align:left;padding:7px 8px;font-weight:600}}
td{{padding:6px 8px;border-bottom:1px solid #eee;vertical-align:top}}
tr:nth-child(even) td{{background:#fafafa}}
.mono{{font-family:'DejaVu Sans Mono',monospace;font-size:11px}} .ssid{{font-weight:600}}
.nota{{color:#555;font-size:11px}} .badge{{color:#111;padding:2px 8px;border-radius:10px;font-size:10px;font-weight:700}}
.foot{{margin-top:18px;color:#999;font-size:10px}}
</style></head><body>
<h1>🕷️ WI-HACK-FI — Informe de hallazgos WiFi</h1>
<div class="sub">Generado {now} · v{vers} · {len(rows)} redes detectadas · uso autorizado</div>
<div class="cards">{cards}</div>
<table><thead><tr><th>#</th><th>SSID</th><th>BSSID</th><th>Ch</th><th>Señal</th>
<th>Seguridad</th><th>Fabricante</th><th>Riesgo</th><th>Observación</th></tr></thead>
<tbody>{''.join(trs)}</tbody></table>
<div class="foot">WI-HACK-FI · herramienta de auditoría WiFi para uso autorizado / investigación.</div>
</body></html>""")
PY
}

# --- Exporta un TSV a TODOS los formatos (json, csv, html y, si hay LibreOffice,
#     pdf y xlsx). Deja los ficheros en OUTDIR con basename hallazgos-STAMP.
#     Devuelve (eco) la lista de ficheros creados.
exportar_todo(){ local tsv=$1 outdir=$2 stamp=$3 base
  mkdir -p "$outdir"; base="$outdir/hallazgos-$stamp"
  tsv_a_json "$tsv" > "$base.json"
  tsv_a_csv  "$tsv" > "$base.csv"
  tsv_a_html "$tsv" > "$base.html"
  local hechos="$base.json $base.csv $base.html"
  if command -v libreoffice >/dev/null 2>&1; then
    local prof; prof=$(mktemp -d)
    HOME="$prof" timeout 90 libreoffice --headless --norestore \
      -env:UserInstallation="file://$prof/lo" \
      --convert-to pdf --outdir "$outdir" "$base.html" >/dev/null 2>&1 \
      && [ -f "$base.pdf" ] && hechos="$hechos $base.pdf"
    # XLSX desde el CSV (LibreOffice lo abre en Calc; desde HTML iria a Writer y
    # Writer no exporta xlsx). infilter CSV: coma(44), comillas(34), UTF-8(76), fila 1.
    HOME="$prof" timeout 90 libreoffice --headless --norestore \
      -env:UserInstallation="file://$prof/lo" \
      --infilter="CSV:44,34,76,1" \
      --convert-to xlsx:"Calc MS Excel 2007 XML" --outdir "$outdir" "$base.csv" >/dev/null 2>&1 \
      && [ -f "$base.xlsx" ] && hechos="$hechos $base.xlsx"
    rm -rf "$prof"
  fi
  # Que los abra el usuario, no root
  [ -n "${SUDO_USER:-}" ] && chown "$SUDO_USER:" $hechos 2>/dev/null
  echo "$hechos"
}
