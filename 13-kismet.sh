#!/usr/bin/env bash
# =============================================================================
#  13-kismet.sh — Kismet: survey / wardriving pasivo
# =============================================================================
#  Kismet escucha TODO el espectro sin inyectar: mapea APs, clientes, redes
#  ocultas, fabricantes, canales, señal… con una interfaz web. Es el estándar
#  de reconocimiento WiFi. 100% pasivo (no ataca nada).
#
#  Uso:   sudo bash 13-kismet.sh
#  Luego abre en el navegador del equipo antena:  http://localhost:2501
#  (La 1ª vez te pide crear usuario/clave. Ctrl+C aquí para cerrar Kismet.)
# =============================================================================
DIR="$(cd "$(dirname "$0")" && pwd)"; source "$DIR/lib.sh"; need_root "$@"
command -v kismet >/dev/null || { err "kismet no está instalado."; err "Instálalo con el repo oficial o corre:  sudo apt install kismet"; exit 1; }

limpiar(){ pkill -f "kismet" 2>/dev/null; monitor_off "$IF_ATACA" 2>/dev/null
           nmcli dev set "$IF_ATACA" managed yes 2>/dev/null; }
trap limpiar INT TERM

info "Arrancando Kismet sobre $IF_ATACA…"
info "Abre en el navegador:  http://localhost:2501"
info "Ctrl+C aquí para parar. Los datos se guardan en ~/ (.kismet)."
sleep 2
kismet -c "$IF_ATACA"
limpiar
