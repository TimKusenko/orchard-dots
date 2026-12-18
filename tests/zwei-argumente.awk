# Findet Aufrufe von msg, fehler und falsch, die nicht genau zwei Argumente haben.
#   LC_ALL=C awk -f tests/zwei-argumente.awk skript.sh
# Ausgabe: „Zeile: Befehl (Anzahl)“ je Fund, am Ende „geprüft: N“.
# Liest Anführungszeichen, $( ), ${ }, Kommentare und Fortsetzungszeilen mit.
{ S = S $0 "\n" }
END { N = length(S); P = 1; while (P <= N) befehle(0); print "geprüft: " GEPRUEFT }

function z(i) { return substr(S, i, 1) }
function zeile(pos,   t) { t = substr(S, 1, pos); return gsub(/\n/, "", t) + 1 }
function ende(name, n, wo) {
  if (name != "msg" && name != "fehler" && name != "falsch") return
  GEPRUEFT++
  if (n != 2) print zeile(wo) ": " name " (" n ")"
}
# Befehle lesen, bis die Datei oder (innen=1) die schließende Klammer kommt.
function befehle(innen,   name, n, wo, c, w, start) {
  name = ""; n = 0
  while (P <= N) {
    c = z(P)
    if (c == "\\" && z(P + 1) == "\n") { P += 2; continue }
    if (c == " " || c == "\t") { P++; continue }
    if (c == "#") { while (P <= N && z(P) != "\n") P++; continue }
    if (c == "\n" || c == ";" || c == "|" || c == "&") { ende(name, n, wo); name = ""; n = 0; P++; continue }
    if (c == ")") { ende(name, n, wo); name = ""; n = 0; P++; if (innen) return; continue }
    if (c == "(") { P++; befehle(1); continue }
    if (c == "<" || c == ">") { # Umleitung samt Ziel ist kein Argument
      while (z(P) ~ /[<>&]/) P++
      while (z(P) == " ") P++
      if (z(P) != "(" && z(P) != "<") wort()
      continue
    }
    start = P; w = wort()
    if (P == start) { P++; continue }
    if (name == "") {
      if (w ~ /^(if|then|elif|else|while|until|do|!|\{|\})$/ || w ~ /^[A-Za-z_]+=/) continue
      name = (z(P) == "(") ? "definition" : w
      wo = start
    } else if (!(w ~ /^[0-9]$/ && z(P) ~ /[<>]/)) n++
  }
  ende(name, n, wo)
}
function wort(   start, c) {
  start = P
  while (P <= N) {
    c = z(P)
    if (c ~ /[ \t\n;|&()<>]/) break
    teil(c)
  }
  return substr(S, start, P - start)
}
function teil(c) { # ein Stück eines Worts außerhalb von "…"
  if (c == "\\") P += 2
  else if (c == "'") { P++; while (P <= N && z(P) != "'") P++; P++ }
  else if (c == "\"") { P++; while (P <= N && z(P) != "\"") innen_teil(z(P)); P++ }
  else innen_teil(c)
}
function innen_teil(c) { # auch innerhalb von "…" gültig
  if (c == "\\") P += 2
  else if (c == "$" && z(P + 1) == "(") { P += 2; befehle(1) }
  else if (c == "$" && z(P + 1) == "{") { P += 2; while (P <= N && z(P) != "}") { if (z(P) == "\"") teil("\""); else innen_teil(z(P)) } P++ }
  else P++
}
