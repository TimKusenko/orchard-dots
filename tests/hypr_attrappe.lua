-- Spielt hyprland.lua mit einer Attrappe von hl durch und gibt aus, was gesetzt wurde.
-- Aufruf: lua hypr_attrappe.lua <hyprland.lua> <wurzel für /etc>
local datei, wurzel = arg[1], arg[2]
local echt = io.open
io.open = function(p, m)
    if p:sub(1, 5) == "/etc/" then p = wurzel .. p end
    return echt(p, m)
end
local function flach(v, name)
    if type(v) == "table" then
        for k, w in pairs(v) do flach(w, name .. "." .. tostring(k)) end
    else
        print("config" .. name .. "=" .. tostring(v))
    end
end
local function kette(name)
    return setmetatable({}, {
        __index = function(_, k) return kette(name .. "." .. k) end,
        __call = function(_, a) return name .. "(" .. (type(a) == "string" and a or "") .. ")" end,
    })
end
hl = {
    config = function(t) flach(t, "") end,
    bind = function(taste, tat)
        if type(taste) ~= "string" or taste:find("KAPUTT") then error("ungültige Taste") end
        print("bind " .. taste .. " => " .. tostring(tat))
    end,
    on = function(_, f) f() end,
    exec_cmd = function(c) print("exec " .. c) end,
    dsp = kette("dsp"),
}
-- Mit ATTRAPPE_HYPRBARS gibt es das Zusatzmodul hyprbars (Fensterknöpfe fremder Programme).
if os.getenv("ATTRAPPE_HYPRBARS") then
    hl.plugin = { hyprbars = { add_button = function(t) print("knopf " .. t.icon .. " " .. t.bg_color .. " " .. t.action) end } }
end
for _, n in ipairs({ "env", "monitor", "gesture", "layer_rule", "window_rule" }) do hl[n] = function() end end
hl.curve = function(name, t)
    local p = t.points
    print("curve " .. name .. " " .. p[1][1] .. "," .. p[1][2] .. "," .. p[2][1] .. "," .. p[2][2])
end
hl.animation = function(t)
    print("anim " .. t.leaf .. " " .. tostring(t.bezier) .. " " .. tostring(t.style) .. " " .. string.format("%.2f", t.speed or 0) .. (t.enabled == false and " aus" or ""))
end
dofile(datei)
