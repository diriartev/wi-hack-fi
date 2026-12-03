#!/usr/bin/env bash
# =============================================================================
#  wifi-lab / config.example.sh  — PLANTILLA de configuracion.
# =============================================================================
#  Copia este fichero a  config.sh  y pon TUS valores:
#      cp config.example.sh config.sh
#  El config.sh real NO se sube a git (esta en .gitignore) porque lleva datos
#  de tu entorno.
#
#  ⚠️  USO LEGAL: solo contra redes y dispositivos TUYOS o con permiso escrito.
#      Atacar redes ajenas es delito.
#
#  NOTA: cada variable respeta lo que venga del entorno. El menu (lab.sh) puede
#  elegir otra red en caliente y exportarla; por eso usamos ${VAR:-valor}.
# =============================================================================

# --- Objetivo por defecto (tu propia red de pruebas) ------------------------
SSID="${SSID:-REDOBJETIVO}"                 # nombre de la red objetivo
BSSID="${BSSID:-AA:BB:CC:DD:EE:FF}"         # MAC del router objetivo
CANAL="${CANAL:-6}"                         # canal del router

# --- Cliente a deautenticar (vacio = BROADCAST, a todos los de esa red) -----
#     Si no sabes la MAC de un cliente, dejalo vacio: el deauth ira a toda la
#     red (broadcast), que es lo normal en un objetivo real.
CLIENTE="${CLIENTE-}"

# --- Interfaces (ajusta a tus tarjetas: mira 'iw dev') ----------------------
IF_ATACA="${IF_ATACA:-wlan1}"   # Antena USB con inyeccion -> monitor/deauth/captura
IF_AP="${IF_AP:-wlan0}"         # Tarjeta que hara de AP falso (evil twin)
                                #   OJO: al usar esta como AP te quedas sin WiFi
                                #   en ella; controla el equipo por CABLE.

# --- Portal cautivo (evil twin) ---------------------------------------------
PORTAL_IP="${PORTAL_IP:-10.0.0.1}"
PORTAL_RANGO="${PORTAL_RANGO:-10.0.0.10,10.0.0.100,255.255.255.0,12h}"

# --- Carpetas ---------------------------------------------------------------
LAB_DIR="${LAB_DIR:-$HOME/wifi-lab}"
CAP_DIR="${CAP_DIR:-$HOME/capturas}"

# --- Crackeo remoto (opcional): host SSH con GPU --------------------------
#     El script crackear-en-pc.sh hace scp + ssh a este alias (configuralo en
#     ~/.ssh/config). Dejalo como quieras o vacio si crackeas en local.
CRACK_HOST="${CRACK_HOST:-pc}"
