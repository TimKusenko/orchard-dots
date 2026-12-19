-- Kleinste Hyprland-Konfiguration für die Probe in der Testumgebung
hl.monitor({ output = "", mode = "1920x1080@60", position = "auto", scale = 1 })
hl.config({ input = { kb_layout = "de" } })
hl.bind("SUPER + Return", hl.dsp.exec_cmd("kitty"))
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -p ~/probe")
end)
