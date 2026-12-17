-- Prüft, wie hyprland.lua eigene.lua und das Laufzeit-Profil lädt.
-- Aufruf: lua tests/lua/loader_check.lua <hyprland.lua> <arbeitsordner>
-- Legt im Arbeitsordner Kopien an, damit der Ordner der Datei (Chunk-Name) stimmt.
local src, work = arg[1], arg[2]

local function read(p) local f = assert(io.open(p, "rb")); local s = f:read("a"); f:close(); return s end
local function write(p, s) local f = assert(io.open(p, "wb")); f:write(s); f:close() end

local function run(dir, with_eigene, with_anim)
  os.execute("mkdir -p '" .. dir .. "'")
  os.execute("rm -f '" .. dir .. "/eigene.lua' '" .. dir .. "/orchard-animations.lua'")
  write(dir .. "/hyprland.lua", read(src))
  if with_eigene then write(dir .. "/eigene.lua", "") end
  if with_anim then write(dir .. "/orchard-animations.lua", "") end
  local loaded = {}
  _G.require = function(name) loaded[#loaded + 1] = name; return {} end
  assert(loadfile(dir .. "/hyprland.lua"))()
  return table.concat(loaded, ",")
end

local base = "./orchard/general.lua,./orchard/keybinds.lua,./orchard/autostart.lua,"
local function check(label, got, want)
  if got ~= want then
    print("FEHLER: " .. label .. "\n  erwartet: " .. want .. "\n  ist:      " .. got)
    os.exit(1)
  end
end
check("ohne eigene, ohne Profil", run(work .. "/a", false, false), base .. "./orchard/animations-ausgewogen.lua")
check("ohne eigene, mit Profil", run(work .. "/b", false, true), base .. "./orchard-animations.lua")
check("mit eigene, mit Profil", run(work .. "/c", true, true), base .. "./orchard-animations.lua,./eigene.lua")
check("mit eigene, ohne Profil", run(work .. "/d", true, false), base .. "./orchard/animations-ausgewogen.lua,./eigene.lua")
print("ok")
