-- Orchard – liest die Tastaturbelegung des Systems. Benutzt vom Desktop und vom Login.
-- Gibt { layout = "de", variante = "" } zurück.
local function lies(pfad)
    local f = io.open(pfad, "r")
    if not f then return nil end
    local text = f:read("*a")
    f:close()
    return text
end

-- Tastaturbelegung des Systems: localectl schreibt sie nach 00-keyboard.conf und vconsole.conf.
local x = lies("/etc/X11/xorg.conf.d/00-keyboard.conf") or ""
local layout = x:match('Option%s+"XkbLayout"%s+"([^"]+)"')
local variante = x:match('Option%s+"XkbVariant"%s+"([^"]+)"')
local v = "\n" .. (lies("/etc/vconsole.conf") or "")
layout = layout or v:match('\nXKBLAYOUT="?([%w,_-]+)')
variante = variante or v:match('\nXKBVARIANT="?([%w,_-]+)')
if not layout then
    local k = v:match('\nKEYMAP="?([%w_-]+)') or "us"
    local bekannt = { uk = "gb", sg = "ch", ["sg-latin1"] = "ch", ["de_CH-latin1"] = "ch", ["fr_CH"] = "ch", ["br-abnt2"] = "br" }
    layout = bekannt[k] or k:match("^(%a%a)[-_%d]") or (k:match("^%a%a$")) or "us"
    if k:find("nodeadkeys") then variante = "nodeadkeys" end
end
return { layout = layout, variante = variante or "" }
