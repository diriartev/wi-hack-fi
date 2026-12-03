#!/usr/bin/env bash
# =============================================================================
#  instalar-hostapd-wpe.sh — Compila hostapd-wpe (para el evil twin Enterprise)
# =============================================================================
#  hostapd-wpe no viene en apt de Mint/Ubuntu: lo compilamos desde la fuente de
#  sensepost. Necesita internet. Corre esto UNA vez (mejor antes de ir a la U).
#  Uso:   sudo bash instalar-hostapd-wpe.sh
#
#  NOTA: hostapd-wpe se basa en hostapd 2.6 (viejo); en sistemas con OpenSSL 3
#  la compilación puede dar errores. Si falla, la vía más fiable es usar tu VM
#  de Kali (trae hostapd-wpe ya listo) con la antena TP-Link.
# =============================================================================
[ "$(id -u)" -eq 0 ] || exec sudo -E bash "$0" "$@"
DIR="$(cd "$(dirname "$0")" && pwd)"
SRC="$DIR/hostapd-wpe-src"
G='\033[1;32m'; Y='\033[1;33m'; R='\033[1;31m'; N='\033[0m'
log(){ echo -e "${Y}[*]${N} $*"; }

log "Instalando dependencias de compilación…"
export DEBIAN_FRONTEND=noninteractive
apt-get install -y libssl-dev libnl-3-dev libnl-genl-3-dev pkg-config build-essential git wget || {
  echo -e "${R}No se pudieron instalar dependencias (¿internet?).${N}"; exit 1; }

log "Descargando hostapd-wpe (sensepost)…"
rm -rf "$SRC"; git clone --depth 1 https://github.com/sensepost/hostapd-wpe "$SRC" || {
  echo -e "${R}Fallo el git clone.${N}"; exit 1; }
cd "$SRC"
log "Descargando hostapd 2.6…"
wget -q https://w1.fi/releases/hostapd-2.6.tar.gz && tar -zxf hostapd-2.6.tar.gz || {
  echo -e "${R}Fallo la descarga de hostapd-2.6.${N}"; exit 1; }
cd hostapd-2.6
log "Aplicando parche wpe…"; patch -p1 < ../hostapd-wpe.patch
cd hostapd
log "Compilando (puede tardar)…"
if make -j"$(nproc)"; then
  echo -e "${G}[+] Binario compilado: $PWD/hostapd-wpe${N}"
else
  echo -e "${R}[x] Falló la compilación (típico por OpenSSL 3 vs hostapd 2.6).${N}"
  echo -e "${Y}    Alternativa fiable: usa tu VM de Kali (hostapd-wpe ya viene) con la TP-Link.${N}"
  exit 1
fi

log "Generando certificados del servidor RADIUS falso…"
cd "$SRC/hostapd-wpe/certs" 2>/dev/null || cd "$SRC"/*/certs 2>/dev/null || cd "$SRC/certs" 2>/dev/null
if [ -x ./bootstrap ]; then ./bootstrap && echo -e "${G}[+] Certificados listos.${N}"
else echo -e "${Y}[!] No encontré certs/bootstrap; revisa $SRC para generarlos.${N}"; fi

echo
echo -e "${G}==> Listo. Ahora puedes correr el evil twin Enterprise:${N}"
echo -e "    sudo bash $DIR/05-evil-twin-enterprise.sh   (o desde el menú: lab.sh)"
