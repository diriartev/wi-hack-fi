#!/usr/bin/env python3
# verificar.py — Comprueba en CPU si una contraseña corresponde a un PMKID/MIC
# capturado (archivo hashcat .hc22000, modo 22000). Sin GPU, instantáneo para 1 clave.
#   PMK   = PBKDF2-HMAC-SHA1(pass, essid, 4096, 32)
#   PMKID = HMAC-SHA1(PMK, b"PMK Name" + ap_mac + sta_mac)[:16]
# Uso:  verificar.py <archivo.hc22000> <contraseña>   -> imprime MATCH / NO / ERROR
import sys, hashlib, hmac, binascii

def pmkid_match(line, pw):
    # WPA*01*PMKID*MAC_AP*MAC_STA*ESSID_hex*...
    p = line.strip().split('*')
    if len(p) < 6 or p[0] != 'WPA' or p[1] != '01':
        return None                      # no es una línea PMKID
    pmkid = binascii.unhexlify(p[2])
    ap    = binascii.unhexlify(p[3])
    sta   = binascii.unhexlify(p[4])
    essid = binascii.unhexlify(p[5])
    pmk   = hashlib.pbkdf2_hmac('sha1', pw.encode(), essid, 4096, 32)
    calc  = hmac.new(pmk, b"PMK Name" + ap + sta, hashlib.sha1).digest()[:16]
    return calc == pmkid

def main():
    f, pw = sys.argv[1], sys.argv[2]
    got_pmkid = False
    for line in open(f):
        r = pmkid_match(line, pw)
        if r is None: continue
        got_pmkid = True
        if r:
            print("MATCH"); return 0
    print("NO" if got_pmkid else "ERROR:sin-PMKID-en-archivo"); return 1

if __name__ == "__main__":
    sys.exit(main())
