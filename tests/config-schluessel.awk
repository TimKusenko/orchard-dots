# Listet alle Einstellungen aus Caelestias Config-Headern als „pfad<TAB>typ“.
#   awk -v wurzel=ConfigRoot -f tests/config-schluessel.awk shell/plugin/src/Caelestia/Config/*.hpp
# wurzel: ConfigRoot (shell.json) oder TokensRoot (shell-tokens.json).
# Typen wie in jq: boolean, number, integer, string, object, array, enum, node-list.
function typ(t) {
  if (t == "bool") return "boolean"
  if (t == "int") return "integer"
  if (t == "qreal") return "number"
  if (t == "QString") return "string"
  if (t == "QVariantMap") return "object"
  if (t ~ /^QList</ || t == "QStringList" || t == "QVariantList") return "array"
  return "unbekannt:" t
}
function dazu(klasse, name, art) { N[klasse]++; NAME[klasse, N[klasse]] = name; ART[klasse, N[klasse]] = art }
function schrift(klasse) { # die Felder aus dem Makro FONT_CONFIG
  dazu(klasse, "family", "string"); dazu(klasse, "size", "integer"); dazu(klasse, "weight", "integer")
  dazu(klasse, "italic", "boolean"); dazu(klasse, "vaxes", "object")
}
function zeige(klasse, vor,   i, a) {
  for (i = 1; i <= N[klasse]; i++) {
    a = ART[klasse, i]
    if (a ~ /^>/) zeige(substr(a, 2), vor NAME[klasse, i] ".")
    else print vor NAME[klasse, i] "\t" a
  }
}
# Makro-Definitionen überspringen (FONT_STYLE und FONT_CONFIG sind unten nachgebildet)
/\\$/ { M = 1; next }
M { M = 0; next }
/^class [A-Za-z]+ : public/ { K = $2; next }
/^FONT_STYLE\(/ {
  split($0, t, /[(,]/); k = "FontStyle" t[2]
  dazu(k, "family", "string")
  split("Large Medium Small", g, " ")
  for (i = 1; i <= 3; i++) { schrift("FontConfig" t[2] g[i]); dazu(k, tolower(g[i]), ">FontConfig" t[2] g[i]) }
  next
}
/^FONT_CONFIG\(/ { split($0, t, /[(,] */); schrift("FontConfig" t[2] t[3]); next }
/^ +CONFIG_[A-Z_]+\(/ {
  z = $0; sub(/^ +/, "", z)
  if (z ~ /\($/) { getline w; sub(/^ +/, "", w); z = z w } # Argumente erst in der nächsten Zeile
  m = z; sub(/\(.*/, "", m); sub(/^[A-Z_]+\(/, "", z)
  split(z, t, /, */); sub(/\).*/, "", t[2])
  if (m ~ /^CONFIG_(GLOBAL_)?PROPERTY$/) dazu(K, t[2], typ(t[1]))
  else if (m ~ /^CONFIG_(GLOBAL_)?SUBOBJECT$/) dazu(K, t[2], ">" t[1])
  else if (m ~ /^CONFIG_(GLOBAL_)?ENUM_PROPERTY$/) dazu(K, t[2], "enum")
  else if (m ~ /^CONFIG_(GLOBAL_)?LIST$/) dazu(K, t[2], "node-list")
}
END { zeige(wurzel, "") }
