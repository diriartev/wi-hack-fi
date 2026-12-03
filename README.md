# WI-HACK-FI 🕷️ — Toolkit de auditoría WiFi

> ⚠️ **USO LEGAL Y AUTORIZADO ÚNICAMENTE.** Esta herramienta es para auditoría
> de seguridad **de tus propias redes** o de redes para las que tengas
> **permiso escrito**, además de investigación y educación. Atacar o interferir
> redes ajenas sin autorización es delito. La responsabilidad del uso es
> exclusivamente de quien la ejecuta. Ver [LICENSE](LICENSE).

Navaja suiza de auditoría WiFi para Linux, pensada con una filosofía concreta:
**una antena ligera que captura + un equipo con GPU que hace el músculo del
crackeo**, todo desde un único menú (`lab.sh`). Nace como laboratorio de una
materia de seguridad y se publica para investigación.

---

## 🧠 Arquitectura

```
   ┌─────────────────────┐         SSH / Tailscale        ┌──────────────────────┐
   │  Equipo "antena"     │  ───── captura .hc22000 ────▶  │  Equipo "músculo"      │
   │  (portátil + USB WiFi)│                                │  (GPU potente)        │
   │  monitor + inyección  │  ◀──── clave crackeada ─────   │  hashcat por etapas    │
   └─────────────────────┘                                └──────────────────────┘
```

- **Antena** (`IF_ATACA`): adaptador USB con **monitor + inyección** (p.ej.
  RTL8188EUS/RTL8812AU). Captura PMKID/handshakes y hace deauth.
- **AP falso** (`IF_AP`): una segunda tarjeta WiFi que levanta el evil twin.
- **Músculo**: un host con GPU y `hashcat` al que se le mandan las capturas por
  SSH (alias `CRACK_HOST`). Opcional: puedes crackear en local.

> **Lejos de casa (datos del móvil):** el envío al PC va por Tailscale, así que
> funciona con cualquier enlace (Ethernet, WiFi o tethering del móvil). Si usas
> **solo datos móviles**, conviene un DNS de respaldo para que Tailscale resuelva
> su relay aunque el router de casa no esté:
> `FallbackDNS=1.1.1.1 8.8.8.8` en `/etc/systemd/resolved.conf.d/` (systemd-resolved).

> **Potencia y alcance:** fija tu país con `sudo iw reg set <CO|tu-país>` para
> que la antena use su máximo legal (en 2.4 GHz suele ser 20 dBm / 100 mW; el
> chip RTL8188EUS no da más). `monitor_on` ya sube el TX al tope en cada ataque.
> El alcance real lo limita más **oír al cliente** (los móviles emiten flojo) y
> los obstáculos que tu potencia. Para más alcance: antena direccional (panel/yagi).

---

## 🚀 Puesta en marcha

### En el equipo "antena" (el que captura)

```bash
git clone https://github.com/<tu-usuario>/wihackingfi.git wifi-lab && cd wifi-lab

# 1) Instalar dependencias (Debian/Ubuntu/Mint/Kali)
sudo bash instalar.sh

# 2) Comprobar que todo está y que la antena inyecta de verdad
sudo bash doctor.sh

# 3) Configurar tus tarjetas, tu objetivo y tu host de crackeo
cp config.example.sh config.sh && nano config.sh   # SSID/BSSID/canal/interfaces/CRACK_HOST

# 4) Lanzar el menú
sudo bash lab.sh
```

### En el equipo "músculo" (opcional: el de la GPU que crackea)

Puede ser **tu PC, una VPS con GPU o cualquier host con `hashcat`**. Solo tienes
que poder llegar a él por SSH (p.ej. por Tailscale o una VPN tuya) y dejarlo
configurado como alias `CRACK_HOST` en `config.sh` y en tu `~/.ssh/config`.

```bash
# En el equipo con GPU:
mkdir -p ~/.local/bin ~/wifi-capturas ~/wordlists
cp crackear-pro.sh ~/.local/bin/crackear-pro && chmod +x ~/.local/bin/crackear-pro
# pon tus diccionarios en ~/wordlists (rockyou, etc.)
```

Desde la antena, la opción **c** del menú envía la captura y lanza el crackeo
allá; la opción **p** comprueba antes que la conexión al equipo con GPU funciona.
Si prefieres, puedes crackear en local y olvidarte de todo esto.

> En **Kali** viene casi todo de fábrica, incluidos `hostapd-wpe` (Enterprise) y
> `hostapd-mana` (Karma). En Debian/Ubuntu/Mint esos dos hay que compilarlos o
> usar Kali para esos módulos.

---

## 🧰 Módulos (menú `lab.sh`)

| # | Módulo | Qué hace |
|---|--------|----------|
| **Ataques** | | |
| 1 | Evil twin + portal | Clon abierto + portal cautivo; captura la clave en texto plano y la valida contra el handshake real. |
| 2 | Handshake WPA2 | Deauth → captura el 4-way handshake → crackeo en GPU. |
| 3 | PMKID | Ataque *clientless* (no necesita clientes conectados). |
| 4 | WPS Pixie-Dust | Saca PIN + clave WPA directa en routers con WPS vulnerable. |
| 5 | Evil twin Enterprise | Redes 802.1X: servidor RADIUS falso (hostapd-wpe) → usuario + reto/respuesta MSCHAPv2. |
| 6 | Karma / MANA | Señuelo que responde a los *probes* de los clientes. |
| **Recon** | | |
| 7 | PMKID multicanal | Barre PMKID de todo el entorno. |
| 8 | Probe requests | Qué red busca cada dispositivo (su PNL). |
| 9 | Kismet | Survey pasivo (web en `:2501`). |
| t | bettercap | Framework pro: recon + captura. |
| **Auto / defensa / informes** | | |
| **A** | **Auto-auditoría** | Escanea, clasifica y te deja **elegir objetivos (o "todas")**; encadena WPS→PMKID→handshake. |
| d | WIDS detector | Blue team: detecta deauth flood y evil twins. |
| f | Informe de auditoría | HTML entregable con tabla de riesgo. |
| **H** | **Exportar hallazgos** | JSON + CSV + **HTML + PDF + Excel** con riesgo y fabricante (OUI). |
| **Crackeo** | | |
| p | Comprobar conexión al PC | Chequea Tailscale/SSH/scp + specs del PC (¿listo para mandar?). |
| c | Crackear captura en el PC | hashcat por etapas en la GPU remota. |
| g | Generar wordlist (cupp) | Diccionario a medida. |
| x | Benchmark de la GPU | — |
| **Herramientas** | | |
| e | Elegir / escanear red | — |
| v | Ver claves y capturas | — |
| r | Resetear adaptador WiFi | Recarga el driver si se "cansa". |
| **n** | **Dejar tarjetas normales** | Sacar de monitor/AP y volver a WiFi usable. |
| s | Estado del lab | — |
| 0 | Salir | **Restaura las tarjetas** antes de salir. |

---

## 🔒 Seguridad por diseño

- **Objetivos elegidos a mano**: la auto-auditoría escanea y te muestra las
  redes; tú eliges cuáles auditar (o `todas`). Nada se ataca sin que lo elijas
  en ese momento (salvo que pases `--todas` a propósito).
- **Firewall acotado**: el portal cautivo abre `ufw` **solo** mientras dura el
  ataque y lo cierra siempre al salir (`portal_fw_on` / `portal_fw_off`).
- **Restauración**: al salir del menú las tarjetas vuelven a modo normal.
- **Filtros BPF**: las capturas se limitan al BSSID objetivo.
- **Consentimiento**: `lab.sh` pide aceptar el uso autorizado la primera vez.
- **Nada sensible al repositorio**: `config.sh`, capturas, handshakes,
  credenciales, informes y logs están en `.gitignore`.

---

## 📊 Salida para investigación

- `exportar-hallazgos.sh` y la auto-auditoría generan **JSON, CSV, HTML, PDF y
  XLSX** (PDF/XLSX requieren LibreOffice) con: SSID, canal, señal, seguridad,
  BSSID, **fabricante (OUI)**, **nivel de riesgo** y nota. El HTML/PDF lleva
  colores por riesgo y tarjetas de resumen; el XLSX es filtrable en Excel.
- **Bitácora** (`logs/eventos.log`): cada acción con marca de tiempo, para
  reproducibilidad.
- Clasificación de riesgo: `CRITICO` (WEP), `ALTO` (abierta/WPA1),
  `MEDIO` (WPA2-PSK, Enterprise, transición WPA2/WPA3), `BAJO` (WPA3-SAE).

---

## 📁 Estructura

```
lab.sh                  menú único
config.example.sh       plantilla de config (copia a config.sh)
lib.sh                  funciones comunes
doctor.sh               chequeo de salud
instalar.sh             instalador
01..14-*.sh             módulos de ataque/recon
15-auto-auditoria.sh    orquestador
restaurar-tarjetas.sh   dejar tarjetas normales
crackear-en-pc.sh       enviar captura al equipo con GPU y crackear allá
crackear-pro.sh         crackeo por etapas (instálalo en el equipo GPU: ~/.local/bin/crackear-pro)
exportar-hallazgos.sh   export JSON/CSV
portal/                 portal cautivo (server.py, verificar.py)
informes/               (generado) HTML/JSON/CSV   [ignorado por git]
capturas/               (generado) .hc22000        [ignorado por git]
logs/                   (generado) bitácora        [ignorado por git]
```

---

## 📦 Requisitos

Linux con `apt`. Herramientas: aircrack-ng, hcxdumptool, hcxtools, reaver,
bully, pixiewps, hostapd, dnsmasq, bettercap, mdk4, tshark, tcpdump, macchanger,
ufw, kismet, cupp, ieee-data, python3. (`instalar.sh` las pone; `doctor.sh` las
verifica.) Para Enterprise/Karma: Kali (hostapd-wpe / hostapd-mana). Para el
export a **PDF/XLSX**: LibreOffice (`libreoffice`).

---

## 📄 Licencia

[MIT](LICENSE) + aviso de uso responsable. Proyecto de investigación/educación.
