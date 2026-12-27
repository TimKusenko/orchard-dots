"""Attrappen für tests/mail_test.py: ein kleiner IMAP- und ein SMTP-Server, nur auf 127.0.0.1, ohne Verschlüsselung.

Kann gerade so viel, wie orchard-mail benutzt: LOGIN, LIST mit Kennzeichen, SELECT/EXAMINE, STATUS, UID SEARCH/FETCH/
STORE/MOVE/COPY/EXPUNGE, APPEND, IDLE. Nie echte Konten, nie Netz nach draußen.
"""
import base64
import re
import select
import socketserver
import threading
import time


class Postfach:
    def __init__(self, gueltig=1000):
        self.gueltig, self.naechste, self.mails = gueltig, 1, []

    def dazu(self, roh, flags=()):
        self.mails.append({"uid": self.naechste, "flags": set(flags), "roh": roh, "zeit": time.time()})
        self.naechste += 1
        return self.naechste - 1


class Daten:
    def __init__(self, nutzer, passwort):
        self.nutzer, self.passwort = nutzer, passwort
        self.schloss = threading.RLock()
        self.ordner = {"INBOX": Postfach(), "Sent": Postfach(), "Drafts": Postfach(), "Trash": Postfach(), "Archiv": Postfach(), "Projekte/Alt": Postfach()}
        self.kennzeichen = {"Sent": "\\Sent", "Drafts": "\\Drafts", "Trash": "\\Trash", "Archiv": "\\Archive"}
        self.stand = 0  # zählt jede Änderung (für IDLE)
        self.befehle = []

    def einwerfen(self, ordner, roh, flags=()):
        with self.schloss:
            uid = self.ordner[ordner].dazu(roh, flags)
            self.stand += 1
            return uid


def menge(text, mails, uid=True):
    hoechste = max((m["uid"] for m in mails), default=0) if uid else len(mails)
    aus = set()
    for teil in text.split(","):
        if ":" in teil:
            a, b = teil.split(":")
            a = hoechste if a == "*" else int(a)
            b = hoechste if b == "*" else int(b)
            aus.update(range(min(a, b), max(a, b) + 1))
        else:
            aus.add(hoechste if teil == "*" else int(teil))
    return aus


def kopf_von(roh):
    i = roh.find(b"\r\n\r\n")
    j = roh.find(b"\n\n")
    if i >= 0 and (j < 0 or i <= j):
        return roh[:i + 4]
    return roh[:j + 2] if j >= 0 else roh


class ImapBehandler(socketserver.StreamRequestHandler):
    def schreibe(self, b):
        self.wfile.write(b if isinstance(b, bytes) else b.encode())
        self.wfile.flush()

    def handle(self):
        d = self.server.daten
        self.angemeldet, self.gewaehlt, self.nur_lesen = False, None, False
        self.schreibe("* OK [CAPABILITY IMAP4rev1 IDLE AUTH=PLAIN] Attrappe bereit\r\n")
        while True:
            zeile = self.rfile.readline()
            if not zeile:
                return
            text = zeile.decode("utf-8", "replace").rstrip("\r\n")
            m = re.match(r"(\S+) (\S+)(?: (.*))?$", text)
            if not m:
                continue
            tag, befehl, rest = m.group(1), m.group(2).upper(), m.group(3) or ""
            with d.schloss:
                d.befehle.append(befehl + (" " + rest.split(" ")[0].upper() if befehl == "UID" else ""))
            try:
                if not self.befehl(d, tag, befehl, rest):
                    return
            except (ValueError, KeyError, IndexError) as e:
                self.schreibe("%s BAD %s\r\n" % (tag, e))

    def literal(self, rest):
        m = re.search(r"\{(\d+)\+?\}$", rest)
        if not m:
            return rest, None
        if not rest.endswith("+}"):
            self.schreibe("+ weiter\r\n")
        daten = self.rfile.read(int(m.group(1)))
        self.rfile.readline()
        return rest[:m.start()].rstrip(), daten

    def befehl(self, d, tag, befehl, rest):
        if befehl == "CAPABILITY":
            fae = "IMAP4rev1 IDLE MOVE UIDPLUS" if self.angemeldet else "IMAP4rev1 IDLE AUTH=PLAIN"
            self.schreibe("* CAPABILITY %s\r\n%s OK fertig\r\n" % (fae, tag))
        elif befehl == "NOOP":
            self.schreibe("%s OK fertig\r\n" % tag)
        elif befehl == "LOGOUT":
            self.schreibe("* BYE tschüss\r\n%s OK fertig\r\n" % tag)
            return False
        elif befehl == "LOGIN":
            teile = re.findall(r'"((?:[^"\\]|\\.)*)"|(\S+)', rest)
            werte = [re.sub(r"\\(.)", r"\1", a) if a else b for a, b in teile]
            if werte[:2] == [d.nutzer, d.passwort]:
                self.angemeldet = True
                self.schreibe("%s OK [CAPABILITY IMAP4rev1 IDLE MOVE UIDPLUS] angemeldet\r\n" % tag)
            else:
                self.schreibe("%s NO [AUTHENTICATIONFAILED] Invalid credentials\r\n" % tag)
        elif not self.angemeldet:
            self.schreibe("%s NO erst anmelden\r\n" % tag)
        elif befehl == "LIST":
            for name in d.ordner:
                k = d.kennzeichen.get(name, "")
                self.schreibe('* LIST (\\HasNoChildren%s) "/" "%s"\r\n' % (" " + k if k else "", name))
            self.schreibe('* LIST (\\Noselect \\HasChildren) "/" "Projekte"\r\n')
            self.schreibe("%s OK fertig\r\n" % tag)
        elif befehl in ("SELECT", "EXAMINE"):
            name = rest.strip().strip('"')
            if name not in d.ordner:
                self.schreibe("%s NO gibt es nicht\r\n" % tag)
                return True
            self.gewaehlt, self.nur_lesen = name, befehl == "EXAMINE"
            p = d.ordner[name]
            self.schreibe("* %d EXISTS\r\n* 0 RECENT\r\n* OK [UIDVALIDITY %d] gut\r\n* OK [UIDNEXT %d] gut\r\n* FLAGS (\\Seen \\Answered \\Flagged \\Deleted \\Draft)\r\n%s OK [%s] fertig\r\n" % (
                len(p.mails), p.gueltig, p.naechste, tag, "READ-ONLY" if self.nur_lesen else "READ-WRITE"))
        elif befehl == "STATUS":
            name = re.match(r'"?([^"]+)"?', rest).group(1)
            p = d.ordner[name]
            self.schreibe('* STATUS "%s" (MESSAGES %d UNSEEN %d UIDNEXT %d UIDVALIDITY %d)\r\n%s OK fertig\r\n' % (
                name, len(p.mails), sum(1 for m in p.mails if "\\Seen" not in m["flags"]), p.naechste, p.gueltig, tag))
        elif befehl == "APPEND":
            rest, roh = self.literal(rest)
            m = re.match(r'"([^"]+)"(?: \(([^)]*)\))?', rest)
            uid = d.einwerfen(m.group(1), roh, (m.group(2) or "").split())
            self.schreibe("%s OK [APPENDUID %d %d] fertig\r\n" % (tag, d.ordner[m.group(1)].gueltig, uid))
        elif befehl == "IDLE":
            self.schreibe("+ idling\r\n")
            stand = d.stand
            anzahl = len(d.ordner[self.gewaehlt].mails) if self.gewaehlt else 0
            while True:
                if select.select([self.request], [], [], 0.1)[0]:
                    z = self.rfile.readline()
                    if not z:
                        return False
                    if z.strip().upper() == b"DONE":
                        break
                if d.stand != stand and self.gewaehlt:
                    stand = d.stand
                    neu = len(d.ordner[self.gewaehlt].mails)
                    if neu != anzahl:
                        anzahl = neu
                        self.schreibe("* %d EXISTS\r\n" % neu)
            self.schreibe("%s OK IDLE fertig\r\n" % tag)
        elif befehl == "EXPUNGE":
            self.weg(d, None)
            self.schreibe("%s OK fertig\r\n" % tag)
        elif befehl == "UID":
            self.uid(d, tag, rest)
        else:
            self.schreibe("%s BAD unbekannt\r\n" % tag)
        return True

    def weg(self, d, uids):
        with d.schloss:
            p = d.ordner[self.gewaehlt]
            for i in range(len(p.mails) - 1, -1, -1):
                m = p.mails[i]
                if "\\Deleted" in m["flags"] and (uids is None or m["uid"] in uids):
                    del p.mails[i]
                    self.schreibe("* %d EXPUNGE\r\n" % (i + 1))
            d.stand += 1

    def uid(self, d, tag, rest):
        art, _, rest = rest.partition(" ")
        art = art.upper()
        p = d.ordner[self.gewaehlt]
        if art == "SEARCH":
            krit = rest.upper()
            gefunden = []
            for m in p.mails:
                if "UNSEEN" in krit and "\\Seen" in m["flags"]:
                    continue
                t = re.search(r'TEXT "([^"]*)"', rest, re.I)
                if t and t.group(1).lower().encode() not in m["roh"].lower():
                    continue
                gefunden.append(str(m["uid"]))
            self.schreibe("* SEARCH%s\r\n%s OK fertig\r\n" % ("".join(" " + g for g in gefunden), tag))
            return
        satz, _, rest = rest.partition(" ")
        uids = menge(satz, p.mails)
        if art == "FETCH":
            for i, m in enumerate(p.mails):
                if m["uid"] not in uids:
                    continue
                teile = ["UID %d" % m["uid"]]
                r = rest.upper()
                if "FLAGS" in r:
                    teile.append("FLAGS (%s)" % " ".join(sorted(m["flags"])))
                if "INTERNALDATE" in r:
                    teile.append('INTERNALDATE "%s"' % time.strftime("%d-%b-%Y %H:%M:%S +0000", time.gmtime(m["zeit"])))
                if "RFC822.SIZE" in r:
                    teile.append("RFC822.SIZE %d" % len(m["roh"]))
                literal = None
                if "BODY.PEEK[HEADER]" in r:
                    literal = ("BODY[HEADER]", kopf_von(m["roh"]))
                elif "BODY.PEEK[]" in r:
                    literal = ("BODY[]", m["roh"])
                kopf = "* %d FETCH (%s" % (i + 1, " ".join(teile))
                if literal:
                    self.schreibe(("%s %s {%d}\r\n" % (kopf, literal[0], len(literal[1]))).encode() + literal[1] + b")\r\n")
                else:
                    self.schreibe(kopf + ")\r\n")
            self.schreibe("%s OK fertig\r\n" % tag)
        elif art == "STORE":
            m = re.match(r"([+-]?)FLAGS(?:\.SILENT)? \(([^)]*)\)", rest, re.I)
            with d.schloss:
                for x in p.mails:
                    if x["uid"] in uids:
                        f = set(m.group(2).split())
                        x["flags"] = x["flags"] | f if m.group(1) == "+" else x["flags"] - f if m.group(1) == "-" else f
                d.stand += 1
            self.schreibe("%s OK fertig\r\n" % tag)
        elif art in ("MOVE", "COPY"):
            ziel = rest.strip().strip('"')
            if ziel not in d.ordner:
                self.schreibe("%s NO [TRYCREATE] gibt es nicht\r\n" % tag)
                return
            with d.schloss:
                for x in list(p.mails):
                    if x["uid"] in uids:
                        d.ordner[ziel].dazu(x["roh"], x["flags"] - {"\\Deleted"})
                        if art == "MOVE":
                            i = p.mails.index(x)
                            del p.mails[i]
                            self.schreibe("* %d EXPUNGE\r\n" % (i + 1))
                d.stand += 1
            self.schreibe("%s OK fertig\r\n" % tag)
        elif art == "EXPUNGE":
            self.weg(d, uids)
            self.schreibe("%s OK fertig\r\n" % tag)
        else:
            self.schreibe("%s BAD unbekannt\r\n" % tag)


class SmtpBehandler(socketserver.StreamRequestHandler):
    def schreibe(self, s):
        self.wfile.write((s + "\r\n").encode())
        self.wfile.flush()

    def handle(self):
        d = self.server.daten
        self.schreibe("220 attrappe ESMTP")
        angemeldet, von, an = False, None, []
        while True:
            z = self.rfile.readline()
            if not z:
                return
            s = z.decode("utf-8", "replace").rstrip("\r\n")
            b = s.upper()
            if b.startswith("EHLO") or b.startswith("HELO"):
                self.wfile.write(b"250-attrappe\r\n250-AUTH PLAIN LOGIN\r\n250-SIZE 30000000\r\n250 8BITMIME\r\n")
                self.wfile.flush()
            elif b.startswith("AUTH PLAIN"):
                teile = base64.b64decode(s.split(" ", 2)[2]).split(b"\0")
                if [x.decode() for x in teile[1:3]] == [d.nutzer, d.passwort]:
                    angemeldet = True
                    self.schreibe("235 2.7.0 gut")
                else:
                    self.schreibe("535 5.7.8 Authentication failed")
            elif b.startswith("MAIL FROM:"):
                if not angemeldet:
                    self.schreibe("530 5.7.0 erst anmelden")
                    continue
                von, an = re.search(r"<([^>]*)>", s).group(1), []
                self.schreibe("250 gut")
            elif b.startswith("RCPT TO:"):
                an.append(re.search(r"<([^>]*)>", s).group(1))
                self.schreibe("250 gut")
            elif b == "DATA":
                self.schreibe("354 los")
                teile = []
                while True:
                    z = self.rfile.readline()
                    if z in (b".\r\n", b".\n", b""):
                        break
                    teile.append(z[1:] if z.startswith(b"..") else z)
                d.gesendet.append({"von": von, "an": an, "roh": b"".join(teile)})
                self.schreibe("250 angenommen")
            elif b == "QUIT":
                self.schreibe("221 tschüss")
                return
            elif b in ("RSET", "NOOP"):
                self.schreibe("250 gut")
            else:
                self.schreibe("502 unbekannt")


class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True


def starte(nutzer="tim@example.org", passwort="geheim-123"):
    """Startet beide Attrappen. Gibt (daten, imap_port, smtp_port, stopp) zurück."""
    d = Daten(nutzer, passwort)
    d.gesendet = []
    imap = Server(("127.0.0.1", 0), ImapBehandler)
    smtp = Server(("127.0.0.1", 0), SmtpBehandler)
    imap.daten = smtp.daten = d
    for s in (imap, smtp):
        threading.Thread(target=s.serve_forever, daemon=True).start()

    def stopp():
        for s in (imap, smtp):
            s.shutdown()
            s.server_close()
    return d, imap.server_address[1], smtp.server_address[1], stopp
