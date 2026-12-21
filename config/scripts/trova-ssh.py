#!/usr/bin/env python3
"""Elenca gli IP di una rete con SSH aperto. Usato dalla funzione trova di kitty-shell.sh.

    trova-ssh.py [--info] RETE[,RETE...] [PORTA]      es. trova-ssh.py 192.168.1.0/24

Con --info stampa anche nome (DNS inverso) e versione SSH annunciata, separati da tab: serve
quando gira su un dispositivo del cliente (trova PORTA), mandato via SSH senza copiarlo.

Prova a collegarsi alla porta di tutti gli indirizzi in parallelo (in LAN chi c'è risponde in
pochi millisecondi), poi ripete una volta per chi non ha risposto: i dispositivi in wifi a volte
sono lenti a svegliarsi. Nessun login, nessun dato inviato.
"""
import asyncio
import ipaddress
import socket
import sys

# macOS limita spesso i file aperti a 256 per processo: si resta sotto
PARALLELI = 200


async def prova(ip, porta, attesa, sem, info):
    async with sem:
        try:
            r, w = await asyncio.wait_for(asyncio.open_connection(ip, porta), attesa)
        except (OSError, asyncio.TimeoutError):
            return None
        banner = ""
        if info:  # il server SSH si presenta da solo appena connessi: "SSH-2.0-OpenSSH_9.2p1 Raspbian..."
            try:
                riga = (await asyncio.wait_for(r.readline(), 1.5)).decode("utf8", "replace").strip()
                banner = riga[8:] if riga.startswith("SSH-2.0-") else ""
            except (OSError, asyncio.TimeoutError):
                pass
        w.close()
        return ip, banner


async def nome(ip):
    try:
        n = await asyncio.wait_for(asyncio.get_running_loop().getnameinfo((ip, 0), socket.NI_NAMEREQD), 1.5)
        return n[0]
    except (OSError, asyncio.TimeoutError):
        return "-"


async def cerca(ips, porta, info):
    sem = asyncio.Semaphore(PARALLELI)
    trovati = {}
    for attesa in (1.0, 1.5):
        restano = [ip for ip in ips if ip not in trovati]
        trovati.update(x for x in await asyncio.gather(*(prova(ip, porta, attesa, sem, info) for ip in restano)) if x)
    ok = [ip for ip in ips if ip in trovati]
    if not info:
        return ok
    nomi = await asyncio.gather(*(nome(ip) for ip in ok))
    return [f"{ip}\t{n}\t{trovati[ip]}" for ip, n in zip(ok, nomi)]


def main():
    args = sys.argv[1:]
    info = bool(args) and args[0] == "--info"
    args = args[1:] if info else args
    if len(args) not in (1, 2):
        sys.exit(__doc__.split("\n\n")[1])
    ips = []
    for testo in args[0].split(","):
        try:
            rete = ipaddress.ip_network(testo, strict=False)
        except ValueError:
            sys.exit(f"Rete non valida: {testo}  (esempio: 192.168.1.0/24)")
        ips += [str(ip) for ip in (rete.hosts() if rete.num_addresses > 2 else rete) if str(ip) not in ips]
    if len(ips) > 4096:
        sys.exit("Rete troppo grande: al massimo una /20 (4096 indirizzi)")
    for riga in asyncio.run(cerca(ips, int(args[1]) if len(args) == 2 else 22, info)):
        print(riga)


if __name__ == "__main__":
    main()
