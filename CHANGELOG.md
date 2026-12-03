# Changelog

Todas las versiones notables de WI-HACK-FI. Formato basado en
[Keep a Changelog](https://keepachangelog.com/es-ES/).

## [1.0.0] — 2026-12-03

Primera versión pública (repo privado). Toolkit completo de auditoría WiFi
pensado como "antena ligera + músculo de GPU remoto".

### Ataques
- Evil twin + portal cautivo (PSK) con validación contra handshake real y
  cierre automático al capturar la clave.
- Captura de handshake WPA2 por deauth dirigido o broadcast.
- PMKID clientless (una red y barrido multicanal).
- WPS Pixie-Dust / PIN con reaver, bully, pixiewps.
- Evil twin Enterprise (802.1X) con hostapd-wpe (captura usuario + MSCHAPv2).
- Karma / MANA con hostapd-mana.
- bettercap, mdk4.

### Recon / defensa
- Elegir objetivo escaneando el entorno.
- Probe requests (PNL de los dispositivos).
- Kismet (survey pasivo).
- WIDS defensivo: detecta deauth flood y evil twins.
- Informe de auditoría en HTML.

### Crackeo
- Pipeline antena → GPU remota por SSH (hashcat por etapas, `crackear-pro`).
- Wordlists orientadas (ISP, diccionario regional) y generador con cupp.
- Benchmark de GPU.

### Novedades de esta versión
- **Restaurador de tarjetas** (`restaurar-tarjetas.sh`): deja las interfaces
  en modo normal y usables al salir del lab (opción de menú y al salir con 0).
- **Firewall del portal acotado**: `portal_fw_on` / `portal_fw_off` abren la
  regla de `ufw` solo durante el ataque con portal y la cierran siempre.
- **doctor.sh**: chequeo de dependencias + prueba real de monitor e inyección.
- **instalar.sh**: deja el lab listo en Debian/Ubuntu/Mint/Kali.
- **Auto-auditoría** (`15-auto-auditoria.sh`): escanea, clasifica y deja elegir
  objetivos al vuelo (o `--todas`); encadena WPS→PMKID→handshake.
- **Salida para investigación**: hallazgos en JSON, CSV, HTML, **PDF y XLSX**
  (PDF/XLSX vía LibreOffice), con clasificación de riesgo, fabricante por OUI,
  informe con colores y bitácora de eventos reproducible.
- Sanitizado para repositorio: `config.example.sh`, `.gitignore`, licencia y
  aviso de uso responsable.
