-- Lädt orchard/keybinds.lua mit einem Stub für `hl` und meldet doppelt belegte Tastenkombinationen.
-- Aufruf: lua tests/lua/binds_check.lua <pfad/zu/keybinds.lua>
local seen, dups = {}, {}
local function noop() return {} end
local dsp = setmetatable({}, { __index = function() return setmetatable({}, { __index = function() return noop end, __call = noop }) end })
-- hl.dsp.x(...) und hl.dsp.x.y(...) liefern beide irgendeinen Wert
dsp = setmetatable({}, { __index = function()
  return setmetatable({}, { __call = function() return {} end, __index = function() return function() return {} end end })
end })
_G.hl = {
  dsp = dsp,
  bind = function(key)
    if seen[key] then dups[#dups + 1] = key end
    seen[key] = true
    return {}
  end,
}
dofile(arg[1])
if #dups > 0 then
  print("doppelt: " .. table.concat(dups, ", "))
  os.exit(1)
end
print("ok " .. (function() local n = 0 for _ in pairs(seen) do n = n + 1 end return n end)())
