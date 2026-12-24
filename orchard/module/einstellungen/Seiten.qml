pragma Singleton

import QtQuick
import Quickshell
import qs.dienste

// Alle Einstellungen als Liste. Eine neue Einstellung braucht nur eine Zeile hier und eine Vorgabe in standard.json.
// art: schalter, regler (von, bis, schritt, einheit), wahl (werte: [[wert, de, en], …]), text, farbe, tasten, bilder, karten, widgets, befehl (befehl: im Terminal, knopf: [de, en]), info
Singleton {
    // mehr: steht zugeklappt unter „Mehr"; wenn: ["name", wert, …]: nur bei diesen Werten zeigen; gruppe: Zwischenüberschrift; bau: eigene Datei; reihe: Auswahl mit Reihenfolge
    readonly property var bereiche: ({ optik: ["Optik", "Look"], flaechen: ["Oberfläche", "Desktop"], apps: ["Programme", "Apps"], system: ["System", "System"] })
    readonly property var _zuordnung: ({
            aussehen: ["optik", "#b05ce0"], glas: ["optik", "#3d9be9"], bild: ["optik", "#17a398"], bewegung: ["optik", "#e8793a"], symbole: ["optik", "#2f9e8f"],
            leiste: ["flaechen", "#5b6cf0"], uebersicht: ["flaechen", "#e0557b"], raender: ["flaechen", "#2aa5c9"], schnellzugriff: ["flaechen", "#6b7280"], dock: ["flaechen", "#3b82f6"], suche: ["flaechen", "#8b5cf6"], widgets: ["flaechen", "#e6a117"], mitteilungen: ["flaechen", "#e5484d"],
            assistent: ["apps", "#a855f7"], programme: ["apps", "#22a06b"], dateien: ["apps", "#2f8fef"], musik: ["apps", "#f2545b"], terminal: ["apps", "#3f4652"], geschaeft: ["apps", "#c2803a"], infrastruktur: ["apps", "#0f9d8a"],
            aktualisierung: ["system", "#22a06b"], fenster: ["system", "#4f7cdb"], klang: ["system", "#ec4899"], sperre: ["system", "#f0803c"], tasten: ["system", "#6b7280"], system: ["system", "#64748b"], ueber: ["system", "#4b8b5a"]
        })
    readonly property var liste: Object.keys(_zuordnung).map(id => {
        const s = _alle.find(x => x.id === id);
        return s ? Object.assign({ bereich: _zuordnung[id][0], farbe: _zuordnung[id][1] }, s) : null;
    }).filter(s => s !== null)
    readonly property var _alle: [
        { id: "aussehen", symbol: "palette", de: "Aussehen", en: "Appearance", gruppe: "optik", punkte: [
            { w: "optik.modus", art: "wahl", de: "Modus", en: "Mode", werte: [["dunkel", "Dunkel", "Dark"], ["hell", "Hell", "Light"]] },
            { w: "optik.akzent", art: "wahl", de: "Akzentfarbe", en: "Accent colour", werte: [["auto", "Aus dem Bild", "From the wallpaper"], ["fest", "Fest", "Fixed"]] },
            { w: "optik.akzentFarbe", art: "farbe", de: "Feste Farbe", en: "Fixed colour", wenn: ["optik.akzent", "fest"] },
            { w: "optik.rundung", art: "regler", de: "Rundung", en: "Roundness", von: 0, bis: 48, schritt: 1, einheit: "px" },
            { art: "gruppe", de: "Schrift und Sprache", en: "Font and language" },
            { w: "optik.schrift", art: "text", de: "Schriftart", en: "Font" },
            { w: "optik.schriftGroesse", art: "regler", de: "Schriftgröße", en: "Font size", von: 10, bis: 20, schritt: 1, einheit: "px" },
            { w: "sprache", art: "wahl", de: "Sprache", en: "Language", werte: [["auto", "Wie das System", "Same as system"], ["de", "Deutsch", "Deutsch"], ["en", "English", "English"]] }] },
        { id: "glas", symbol: "blur_on", de: "Glas", en: "Glass", gruppe: "optik", punkte: [
            { art: "bau", datei: "GlasProbe", de: "Vorschau und Vorlagen", en: "Preview and presets" },
            { art: "gruppe", de: "Optik", en: "Surfaces" },
            { w: "optik.stufe", art: "wahl", de: "Art der Flächen", en: "Kind of surface", hde: "Schlicht ist am sparsamsten. Weich zeichnet alles dahinter weich. Glas bricht das Hintergrundbild wie eine Linse. Glas Plus zeigt zusätzlich die Fenster dahinter und braucht die meiste Leistung.", hen: "Plain uses the least power. Soft blurs whatever is behind. Glass bends the wallpaper like a lens. Glass Plus also shows the windows behind and needs the most power.", werte: [["schlicht", "Schlicht", "Plain"], ["weich", "Weich", "Soft"], ["glas", "Glas", "Glass"], ["glasplus", "Glas Plus", "Glass Plus"]] },
            { w: "optik.durchsichtig", art: "regler", de: "Durchsichtigkeit", en: "Transparency", von: 0, bis: 100, schritt: 1, einheit: "%", wenn: ["optik.stufe", "weich", "glas", "glasplus"] },
            { w: "optik.unschaerfe", art: "regler", de: "Unschärfe", en: "Blur", von: 0, bis: 100, schritt: 1, einheit: "%", wenn: ["optik.stufe", "weich", "glas", "glasplus"] },
            { w: "optik.brechung", art: "regler", de: "Lichtbrechung am Rand", en: "Refraction at the edge", von: 0, bis: 100, schritt: 1, einheit: "%", wenn: ["optik.stufe", "glas", "glasplus"] },
            { w: "optik.glanz", art: "regler", de: "Glanz", en: "Shine", von: 0, bis: 100, schritt: 1, einheit: "%", wenn: ["optik.stufe", "glas", "glasplus"] },
            { w: "optik.saettigung", art: "regler", de: "Farbkraft", en: "Vividness", von: 0, bis: 250, schritt: 5, einheit: "%", wenn: ["optik.stufe", "glas", "glasplus"] },
            { w: "optik.farbton", art: "regler", de: "Färbung mit der Akzentfarbe", en: "Tint with the accent colour", von: 0, bis: 100, schritt: 1, einheit: "%", wenn: ["optik.stufe", "glas", "glasplus"] },
            { w: "optik.karten", art: "regler", de: "Helligkeit der Karten", en: "Brightness of the cards", von: 0, bis: 100, schritt: 1, einheit: "%" }] },
        { id: "raender", symbol: "open_in_full", de: "Bildschirmränder", en: "Screen edges", gruppe: "raender", punkte: [
            { w: "raender.oben", art: "schalter", de: "Oben Mitte: Übersicht", en: "Top centre: overview", hde: "Maus an den Rand fahren genügt, ein Klick auf den Rand öffnet sofort.", hen: "Just move the pointer to the edge; a click on the edge opens at once." },
            { w: "raender.ecke", art: "schalter", de: "Ecke oben: Schnellzugriff", en: "Top corner: quick access", hde: "Auf der Seite, auf der er auch sonst aufgeht.", hen: "On the side where it normally opens." },
            { w: "raender.links", art: "schalter", de: "Links: Karten", en: "Left: cards" },
            { w: "raender.rechts", art: "schalter", de: "Rechts: Karten", en: "Right: cards" },
            { w: "raender.saum", art: "schalter", de: "Lichtsaum beim Hinfahren", en: "Glow when the pointer arrives", hde: "Eine feine Linie zeigt, dass gleich etwas aufgeht.", hen: "A thin line shows that something is about to open." },
            { w: "raender.dicke", mehr: true, art: "regler", de: "Dicke des Randstreifens", en: "Thickness of the edge strip", hde: "Oben bleibt er über der Leiste, ihre Knöpfe bleiben frei.", hen: "At the top it stays above the bar, its buttons stay free.", von: 2, bis: 8, schritt: 1, einheit: "px" },
            { w: "raender.verzoegerung", mehr: true, art: "regler", de: "Verzögerung", en: "Delay", von: 0, bis: 1000, schritt: 20, einheit: "ms" },
            { w: "raender.breite", mehr: true, art: "regler", de: "Empfindlicher Teil des Randes", en: "Active part of the edge", von: 10, bis: 100, schritt: 5, einheit: "%" },
            { w: "raender.imVollbild", mehr: true, art: "schalter", de: "Auch im Vollbild", en: "Also in full screen" },
            { art: "gruppe", de: "Karten links", en: "Cards on the left" },
            { w: "raender.linksKarten", art: "karten", de: "Karten", en: "Cards" },
            { art: "gruppe", de: "Karten rechts", en: "Cards on the right" },
            { w: "raender.rechtsKarten", art: "karten", de: "Karten", en: "Cards" }] },
        { id: "bewegung", symbol: "animation", de: "Bewegung", en: "Motion", gruppe: "bewegung", punkte: [
            { w: "bewegung.tempo", art: "regler", de: "Tempo", en: "Speed", hde: "0 schaltet alle Animationen aus.", hen: "0 turns all animations off.", von: 0, bis: 3, schritt: 0.25, einheit: "×" }] },
        { id: "symbole", symbol: "interests", de: "Symbole", en: "Icons", gruppe: "optik", punkte: [
            { art: "bau", datei: "SymbolThema", de: "Symbol-Thema für Programme", en: "Icon theme for apps", hde: "Gilt für Dock, Programmliste und fremde Programme. Orchard-Programme behalten ihre eigenen Symbole.", hen: "Used by the dock, the app list and other apps. Orchard apps keep their own icons." },
            { art: "gruppe", de: "Kleine Symbole der Oberfläche", en: "Small icons of the desktop" },
            { w: "optik.symbolStil", art: "wahl", de: "Füllung", en: "Fill", hde: "Gefüllt heißt sonst: eingeschaltet oder wichtig.", hen: "Otherwise filled means: switched on or important.", werte: [["umriss", "Umriss, Aktives gefüllt", "Outline, active filled"], ["gefuellt", "Alle gefüllt", "All filled"], ["linie", "Nur Umriss", "Outline only"]] },
            { w: "optik.symbolStaerke", art: "wahl", de: "Strichstärke", en: "Line weight", werte: [["duenn", "Dünn", "Thin"], ["normal", "Normal", "Regular"], ["kraeftig", "Kräftig", "Bold"]] }] },
        { id: "bild", symbol: "wallpaper", de: "Hintergrundbild", en: "Wallpaper", gruppe: "bild", punkte: [
            { art: "bilder", de: "Bild wählen", en: "Choose image" },
            { w: "bild.ansicht", art: "wahl", de: "Auswahl zeigen als", en: "Show picker as", werte: [["streifen", "Streifen", "Strip"], ["raster", "Raster", "Grid"]] },
            { w: "bild.ordner", art: "text", de: "Ordner", en: "Folder" },
            { w: "bild.uebergang", art: "wahl", de: "Übergang", en: "Transition", werte: [["zufall", "Zufall", "Random"], ["keiner", "Keiner", "None"], ["ueberblenden", "Überblenden", "Fade"], ["teilen", "Teilen", "Split"], ["kreis", "Kreis", "Circle"], ["wischen", "Wischen", "Wipe"], ["farbe", "Farbe", "Paint"], ["welle", "Welle", "Wave"], ["streifen", "Streifen", "Blinds"], ["uhr", "Uhr", "Clock"], ["waben", "Waben", "Hexagons"], ["tinte", "Tinte", "Ink"]] },
            { w: "bild.dauer", mehr: true, art: "regler", de: "Dauer", en: "Duration", von: 200, bis: 3000, schritt: 100, einheit: "ms" }] },
        { id: "fenster", symbol: "select_window", de: "Fenster und Bildschirm", en: "Windows and display", gruppe: "fenster", punkte: [
            { w: "fenster.skalierung", art: "wahl", de: "Größe der Anzeige", en: "Display scale", werte: [["auto", "Automatisch", "Automatic"], ["1", "100 %", "100 %"], ["1.25", "125 %", "125 %"], ["1.5", "150 %", "150 %"], ["2", "200 %", "200 %"]] },
            { w: "fenster.abstand", art: "regler", de: "Abstand zwischen Fenstern", en: "Gap between windows", von: 0, bis: 30, schritt: 1, einheit: "px" },
            { w: "fenster.schatten", art: "schalter", de: "Schatten", en: "Shadows" },
            { w: "fenster.natuerlichScrollen", mehr: true, art: "schalter", de: "Touchpad: Inhalt folgt den Fingern", en: "Touchpad: content follows your fingers" }] },
        { id: "leiste", symbol: "toolbar", de: "Leiste", en: "Bar", gruppe: "leiste", punkte: [
            { w: "leiste.an", art: "schalter", de: "Anzeigen", en: "Show" },
            { art: "bau", datei: "LeisteBauen", de: "Baukasten: Bausteine und Vorlagen", en: "Builder: items and presets" },
            { art: "gruppe", de: "Form", en: "Shape" },
            { w: "leiste.form", art: "wahl", de: "Form", en: "Shape", werte: [["inseln", "Inseln", "Islands"], ["schwebend", "Schwebend", "Floating"], ["voll", "Ganze Breite", "Full width"], ["pillen", "Einzelne Pillen", "Single pills"]] },
            { w: "leiste.lage", art: "wahl", de: "Lage", en: "Position", werte: [["oben", "Oben", "Top"], ["unten", "Unten", "Bottom"]] },
            { w: "leiste.hoehe", art: "regler", de: "Höhe", en: "Height", von: 28, bis: 56, schritt: 1, einheit: "px" },
            { w: "leiste.abstand", mehr: true, art: "regler", de: "Abstand zum Rand", en: "Distance from the edge", von: 0, bis: 30, schritt: 1, einheit: "px", wenn: ["leiste.form", "inseln", "schwebend", "pillen"] },
            { w: "leiste.lueckeBausteine", mehr: true, art: "regler", de: "Lücke zwischen Bausteinen", en: "Gap between items", von: 0, bis: 20, schritt: 1, einheit: "px" },
            { w: "leiste.grund", art: "schalter", de: "Glas hinter der Leiste", en: "Glass behind the bar", hde: "Aus: Die Bausteine liegen direkt auf dem Bild.", hen: "Off: the items sit directly on the wallpaper." },
            { w: "leiste.automatischAusblenden", art: "schalter", de: "Automatisch ausblenden", en: "Hide automatically", hde: "Kommt wieder, wenn die Maus den Rand berührt. Bei laufendem Fernzugriff bleibt sie stehen.", hen: "Returns when the pointer touches the edge. Stays visible during remote access." },
            { art: "gruppe", de: "Stil", en: "Style" },
            { w: "leiste.farbig", art: "schalter", de: "Farbige Knöpfe", en: "Coloured buttons", hde: "WLAN, Ton und Akku leuchten in der Akzentfarbe.", hen: "Wi-Fi, sound and battery light up in the accent colour." },
            { w: "leiste.beschriftung", art: "schalter", de: "Beschriftung", en: "Labels", hde: "Name des WLANs und Prozente neben den Symbolen.", hen: "Wi-Fi name and percentages next to the icons." },
            { w: "leiste.aufklapper", art: "schalter", de: "Kleine Infos beim Überfahren", en: "Small info panels on hover" },
            { w: "leiste.titelLaenge", mehr: true, art: "regler", de: "Programmname höchstens", en: "Longest app name", von: 80, bis: 480, schritt: 10, einheit: "px" },
            { art: "gruppe", de: "Arbeitsflächen", en: "Workspaces" },
            { w: "leiste.arbeitsflaechenStil", art: "wahl", de: "Arbeitsflächen als", en: "Show workspaces as", werte: [["punkte", "Punkte", "Dots"], ["striche", "Striche", "Dashes"], ["zahlen", "Zahlen", "Numbers"], ["symbole", "Offene Programme", "Open apps"]] },
            { w: "leiste.arbeitsflaechen", mehr: true, art: "regler", de: "Immer mindestens zeigen", en: "Always show at least", von: 1, bis: 10, schritt: 1, einheit: "" },
            { art: "gruppe", de: "Uhr und Datum", en: "Clock and date" },
            { w: "leiste.uhrStil", art: "wahl", de: "Uhr", en: "Clock", werte: [["zeile", "Eine Zeile", "One line"], ["gestapelt", "Gestapelt", "Stacked"], ["gross", "Groß", "Large"]] },
            { w: "leiste.sekunden", mehr: true, art: "schalter", de: "Sekunden", en: "Seconds" },
            { w: "leiste.datumFormat", art: "wahl", de: "Datum", en: "Date", werte: [["kurz", "So. 20. Dez.", "Sun 20 Dec"], ["lang", "Sonntag, 20. Dezember", "Sunday, 20 December"], ["zahlen", "20.12.2026", "20/12/2026"], ["iso", "2026-12-20", "2026-12-20"]], wenn: ["leiste.uhrStil", "zeile", "gross"] }] },
        { id: "dock", symbol: "dock_to_bottom", de: "Dock", en: "Dock", gruppe: "dock", punkte: [
            { w: "dock.an", art: "schalter", de: "Anzeigen", en: "Show" },
            { w: "dock.groesse", art: "regler", de: "Größe", en: "Size", von: 28, bis: 80, schritt: 2, einheit: "px" },
            { w: "dock.vergroessern", art: "schalter", de: "Beim Überfahren vergrößern", en: "Magnify on hover" },
            { w: "dock.faktor", mehr: true, art: "regler", de: "Vergrößerung", en: "Magnification", von: 1, bis: 2, schritt: 0.1, einheit: "×" },
            { w: "dock.automatischAusblenden", art: "schalter", de: "Automatisch ausblenden", en: "Hide automatically" },
            { art: "gruppe", de: "Form", en: "Shape" },
            { w: "dock.lage", art: "wahl", de: "Lage", en: "Position", werte: [["unten", "Unten", "Bottom"], ["links", "Links", "Left"], ["rechts", "Rechts", "Right"]] },
            { w: "dock.abstand", mehr: true, art: "regler", de: "Abstand zum Rand", en: "Distance to the edge", von: 0, bis: 40, schritt: 1, einheit: "px" },
            { w: "dock.hintergrund", art: "schalter", de: "Glas hinter den Symbolen", en: "Glass behind the icons" },
            { w: "dock.eigeneRundung", mehr: true, art: "schalter", de: "Eigene Rundung", en: "Own corner radius", hde: "Aus: wie überall.", hen: "Off: same as everywhere." },
            { w: "dock.rundung", mehr: true, art: "regler", de: "Rundung", en: "Corner radius", von: 0, bis: 40, schritt: 1, einheit: "px", wenn: ["dock.eigeneRundung", true] },
            { art: "gruppe", de: "Inhalt", en: "Content" },
            { w: "dock.anzeigeArt", art: "wahl", de: "Laufende Programme", en: "Running apps", werte: [["punkt", "Punkt", "Dot"], ["strich", "Strich", "Line"]] },
            { w: "dock.namen", art: "schalter", de: "Namen beim Überfahren", en: "Names on hover" },
            { w: "dock.nurAngeheftete", mehr: true, art: "schalter", de: "Nur angeheftete Programme", en: "Pinned apps only" },
            { w: "dock.programmeKnopf", mehr: true, art: "schalter", de: "Knopf für alle Programme", en: "Button for all apps" },
            { w: "dock.papierkorb", mehr: true, art: "schalter", de: "Papierkorb", en: "Trash" }] },
        { id: "schnellzugriff", symbol: "tune", de: "Schnellzugriff", en: "Quick access", gruppe: "schnellzugriff", punkte: [
            { w: "schnellzugriff.an", art: "schalter", de: "Schnellzugriff benutzen", en: "Use quick access" },
            { art: "bau", datei: "SchnellBauen", de: "Kacheln", en: "Tiles" },
            { art: "gruppe", de: "Form", en: "Shape" },
            { w: "schnellzugriff.seite", art: "wahl", de: "Seite", en: "Side", werte: [["links", "Links", "Left"], ["mitte", "Mitte", "Centre"], ["rechts", "Rechts", "Right"]] },
            { w: "schnellzugriff.haftet", art: "schalter", de: "Aus dem Rand wachsen", en: "Grow out of the edge", hde: "Aus: schwebt frei unter der Leiste.", hen: "Off: floats freely below the bar." },
            { w: "schnellzugriff.breite", mehr: true, art: "regler", de: "Breite", en: "Width", von: 320, bis: 560, schritt: 4, einheit: "px" },
            { w: "schnellzugriff.beschriftung", mehr: true, art: "schalter", de: "Namen in kleinen Kacheln", en: "Names in small tiles", hde: "Aus: nur das Symbol.", hen: "Off: only the symbol." },
            { art: "gruppe", de: "Einblendung", en: "Pop-up" },
            { w: "anzeige.an", art: "schalter", de: "Anzeige bei Lautstärke und Helligkeit", en: "Volume and brightness display" },
            { w: "anzeige.dauer", mehr: true, art: "regler", de: "Dauer der Anzeige", en: "Display duration", von: 500, bis: 5000, schritt: 100, einheit: "ms" },
            { w: "anzeige.art", art: "wahl", de: "Form der Anzeige", en: "Display style", werte: [["pille", "Schwebende Pille", "Floating pill"], ["rand", "Am Rand", "At the edge"]], hde: "Unten ist es immer die Pille.", hen: "At the bottom it is always the pill." },
            { w: "anzeige.lage", mehr: true, art: "wahl", de: "Lage der Anzeige", en: "Display position", werte: [["rechts", "Rechts", "Right"], ["links", "Links", "Left"], ["oben", "Oben", "Top"], ["unten", "Unten", "Bottom"]] },
            { w: "anzeige.prozent", mehr: true, art: "schalter", de: "Zahl zeigen", en: "Show the number" }] },
        { id: "uebersicht", symbol: "dashboard", de: "Übersicht", en: "Overview", gruppe: "uebersicht", punkte: [
            { w: "uebersicht.an", art: "schalter", de: "Übersicht benutzen", en: "Use the overview", hde: "Maus an den oberen Rand oder Klick auf die Uhr.", hen: "Move the mouse to the top edge or click the clock." },
            { w: "uebersicht.reiter", art: "reihe", de: "Reiter", en: "Tabs", werte: [["dashboard", "Dashboard", "Dashboard"], ["medien", "Medien", "Media"], ["wetter", "Wetter", "Weather"], ["auslastung", "Auslastung", "Performance"]] },
            { w: "uebersicht.start", art: "wahl", de: "Öffnet mit", en: "Opens with", werte: [["zuletzt", "Zuletzt offen", "Last used"], ["dashboard", "Dashboard", "Dashboard"], ["medien", "Medien", "Media"], ["wetter", "Wetter", "Weather"], ["auslastung", "Auslastung", "Performance"]] },
            { w: "uebersicht.groesse", mehr: true, art: "regler", de: "Größe", en: "Size", von: 80, bis: 130, schritt: 5, einheit: "%" },
            { art: "gruppe", de: "Dashboard", en: "Dashboard" },
            { w: "uebersicht.kacheln", art: "reihe", de: "Kacheln", en: "Tiles", hde: "Jede Kachel hat ihren festen Platz; die Reihenfolge ändert nichts.", hen: "Every tile has its fixed place; the order changes nothing.", werte: [["wetter", "Wetter", "Weather"], ["person", "Benutzer und System", "User and system"], ["uhr", "Uhr", "Clock"], ["kalender", "Kalender", "Calendar"], ["auslastung", "Auslastung", "Performance"], ["musik", "Musik", "Music"]] },
            { w: "uebersicht.karten", art: "karten", de: "Weitere Karten darunter", en: "More cards below" },
            { w: "uebersicht.woche", mehr: true, art: "wahl", de: "Woche beginnt am", en: "Week starts on", werte: [["mo", "Montag", "Monday"], ["so", "Sonntag", "Sunday"]] },
            { art: "gruppe", de: "Wetter", en: "Weather" },
            { w: "wetter.an", art: "schalter", de: "Wetter benutzen", en: "Use the weather", hde: "Aus heißt: keine Anfragen.", hen: "Off means: no requests." },
            { w: "wetter.ort", art: "text", leer: true, de: "Ort", en: "Place", wenn: ["wetter.an", true], hde: "Leer = Stadt der Zeitzone. Der Ort geht an open-meteo.com.", hen: "Empty = the time zone’s city. The place is sent to open-meteo.com." },
            { w: "wetter.einheit", art: "wahl", de: "Temperatur", en: "Temperature", wenn: ["wetter.an", true], werte: [["c", "°C", "°C"], ["f", "°F", "°F"]] },
            { art: "gruppe", de: "Medien und Auslastung", en: "Media and performance" },
            { w: "uebersicht.strahlen", art: "schalter", de: "Klangkranz um die Platte", en: "Sound ring around the record", hde: "Bewegt sich mit der Musik. Aus spart Strom.", hen: "Moves with the music. Off saves power." },
            { w: "klangregler.an", art: "schalter", de: "Equalizer", en: "Equalizer", hde: "Klang für den ganzen Rechner. Einstellen in der Übersicht → Medien.", hen: "Sound for the whole computer. Adjust in Overview → Media." },
            { w: "klangregler.mono", mehr: true, art: "schalter", de: "Mono", en: "Mono", hde: "Beide Ohren hören dasselbe.", hen: "Both ears hear the same." },
            { w: "musik.liedtextNetz", art: "schalter", de: "Liedtexte aus dem Netz", en: "Lyrics from the internet", hde: "Titel und Künstler gehen an lrclib.net. Aus: nur .lrc-Dateien.", hen: "Title and artist are sent to lrclib.net. Off: only .lrc files." },
            { w: "uebersicht.takt", mehr: true, art: "regler", de: "Neu messen alle", en: "Measure every", von: 1, bis: 10, schritt: 1, einheit: "s" }] },
        { id: "widgets", symbol: "widgets", de: "Widgets", en: "Widgets", gruppe: "widgets", punkte: [
            { w: "widgets.an", art: "schalter", de: "Widgets auf dem Schreibtisch", en: "Widgets on the desktop" },
            { w: "widgets.uhrStil", art: "wahl", de: "Uhr", en: "Clock", werte: [["karte", "Karte", "Card"], ["gross", "Groß", "Large"], ["analog", "Zeiger", "Analogue"]] },
            { w: "widgets.liste", art: "widgets", de: "Karten", en: "Cards", hde: "Auf dem Schreibtisch mit der Maus am Griff verschieben; das Kreuz entfernt sie.", hen: "Drag them by the handle on the desktop; the cross removes them." }] },
        { id: "programme", symbol: "apps", de: "Programme", en: "Apps", gruppe: "programme", punkte: [
            { w: "programme.an", art: "schalter", de: "Ansicht aller Programme", en: "View of all apps" },
            { w: "programme.groesse", mehr: true, art: "regler", de: "Größe der Felder", en: "Tile size", von: 84, bis: 160, schritt: 4, einheit: "px" },
            { w: "programme.symbolGroesse", mehr: true, art: "regler", de: "Größe der Symbole", en: "Icon size", von: 32, bis: 112, schritt: 4, einheit: "px" },
            { w: "programme.ansicht", art: "wahl", de: "Blättern", en: "Browsing", werte: [["scrollen", "Scrollen", "Scroll"], ["seiten", "Seiten", "Pages"]] },
            { art: "gruppe", de: "Ordner der Programme", en: "App folders" },
            { w: "notizen.ordner", art: "text", de: "Notizordner", en: "Notes folder" },
            { w: "fotos.ordner", art: "text", de: "Bilderordner für Fotos", en: "Pictures folder for Photos" },
            { w: "rechner.grad", art: "schalter", de: "Rechner in Grad", en: "Calculator in degrees" }] },
        { id: "klang", symbol: "volume_up", de: "Klänge", en: "Sounds", gruppe: "klang", punkte: [
            { w: "klang.an", art: "schalter", de: "Klänge", en: "Sounds" },
            { w: "klang.art", art: "wahl", de: "Klangfarbe", en: "Sound style", werte: [["holz", "Holz", "Wood"], ["glas", "Glas", "Glass"], ["weich", "Weich", "Soft"]] },
            { w: "klang.lautstaerke", art: "regler", de: "Lautstärke", en: "Volume", von: 5, bis: 100, schritt: 5, einheit: "%" },
            { w: "klang.klicks", art: "schalter", de: "Bei Klicks", en: "On clicks" },
            { w: "klang.regler", mehr: true, art: "schalter", de: "Bei Reglern", en: "On sliders" },
            { w: "klang.mitteilungen", art: "schalter", de: "Bei Mitteilungen", en: "On notifications" },
            { w: "klang.sperre", art: "schalter", de: "Beim Sperren und Entsperren", en: "On lock and unlock" },
            { w: "klang.geraete", art: "schalter", de: "Bei Ladekabel und Bildschirmfoto", en: "On charger and screenshot" }] },
        { id: "suche", symbol: "search", de: "Suche", en: "Search", gruppe: "suche", punkte: [
            { w: "suche.an", art: "schalter", de: "Suche benutzen", en: "Use search" },
            { art: "gruppe", de: "Aussehen", en: "Look" },
            { w: "suche.lage", art: "wahl", de: "Lage", en: "Position", werte: [["oben", "Oben", "Top"], ["mitte", "Mitte", "Middle"], ["unten", "Unten", "Bottom"]] },
            { w: "suche.haftet", art: "schalter", de: "Aus dem Rand wachsen", en: "Grow out of the edge", wenn: ["suche.lage", "oben", "unten"] },
            { w: "suche.breite", mehr: true, art: "regler", de: "Breite", en: "Width", von: 480, bis: 1100, schritt: 20, einheit: "px" },
            { w: "suche.symbolGroesse", mehr: true, art: "regler", de: "Größe der Symbole", en: "Icon size", von: 28, bis: 72, schritt: 4, einheit: "px" },
            { w: "suche.vorschau", art: "schalter", de: "Vorschau neben der Liste", en: "Preview beside the list", hde: "Bild, Größe und weitere Aktionen zum gewählten Treffer. Ab 620 px Breite.", hen: "Picture, size and more actions for the selected result. From a width of 620 px." },
            { art: "gruppe", de: "Was gefunden wird", en: "What is found" },
            { w: "suche.gruppen", art: "reihe", de: "Gruppen und ihre Reihenfolge", en: "Groups and their order", werte: [["rechnen", "Rechnen und Einheiten", "Calculator and units"], ["programme", "Programme", "Apps"], ["fenster", "Offene Fenster", "Open windows"], ["aktionen", "Aktionen", "Actions"], ["einstellungen", "Einstellungen", "Settings"], ["dateien", "Dateien", "Files"], ["assistent", "Assistent", "Assistant"], ["web", "Internet", "Web"]] },
            { w: "suche.treffer", mehr: true, art: "regler", de: "Programme in der Liste", en: "Apps in the list", von: 3, bis: 20, schritt: 1, einheit: "" },
            { w: "suche.emojis", art: "schalter", de: "Emojis mit :", en: "Emojis with :" },
            { art: "gruppe", de: "Im Internet suchen", en: "Search the web" },
            { w: "suche.webSeite", art: "wahl", de: "Suchseite", en: "Search site", werte: [["https://duckduckgo.com/?q=%s", "DuckDuckGo", "DuckDuckGo"], ["https://www.startpage.com/do/search?q=%s", "Startpage", "Startpage"], ["https://www.google.com/search?q=%s", "Google", "Google"]] },
            { w: "suche.webSeite", art: "text", de: "Eigene Suchseite", en: "Your own search site", hde: "Adresse mit %s an der Stelle des Suchworts. Ohne %s gilt DuckDuckGo.", hen: "Address with %s where the search term goes. Without %s, DuckDuckGo is used." }] },
        { id: "mitteilungen", symbol: "notifications", de: "Mitteilungen", en: "Notifications", gruppe: "mitteilungen", punkte: [
            { w: "mitteilungen.an", art: "schalter", de: "Einblenden", en: "Show pop-ups" },
            { w: "mitteilungen.ruhe", art: "schalter", de: "Nicht stören", en: "Do not disturb" },
            { w: "mitteilungen.dauer", mehr: true, art: "regler", de: "Dauer", en: "Duration", von: 2000, bis: 15000, schritt: 500, einheit: "ms" },
            { w: "mitteilungen.verlauf", mehr: true, art: "regler", de: "Im Verlauf behalten", en: "Keep in history", von: 5, bis: 100, schritt: 5, einheit: "" },
            { w: "mitteilungen.lage", art: "wahl", de: "Lage", en: "Position", werte: [["obenrechts", "Oben rechts", "Top right"], ["obenlinks", "Oben links", "Top left"], ["mitte", "Oben Mitte", "Top centre"], ["untenrechts", "Unten rechts", "Bottom right"], ["untenlinks", "Unten links", "Bottom left"]] },
            { w: "mitteilungen.breite", mehr: true, art: "regler", de: "Breite", en: "Width", von: 280, bis: 520, schritt: 10, einheit: "px" },
            { w: "mitteilungen.gruppieren", art: "schalter", de: "Nach Programm gruppieren", en: "Group by app", hde: "In der Mitteilungszentrale liegen Mitteilungen desselben Programms als Stapel", hen: "Notifications from the same app stack up in the notification centre" },
            { w: "mitteilungen.vorschau", mehr: true, art: "schalter", de: "Vorschau zeigen", en: "Show previews", hde: "Aus: nur Programm und Titel, ohne Text und Bild", hen: "Off: only app and title, no text or image" }] },
        { id: "sperre", symbol: "lock", de: "Sperre und Energie", en: "Lock and power", gruppe: "sperre", punkte: [
            { w: "sperre.an", art: "schalter", de: "Sperre benutzen", en: "Use the lock screen" },
            { w: "sperre.nachMinuten", art: "regler", de: "Sperren nach", en: "Lock after", hde: "0 = nie", hen: "0 = never", von: 0, bis: 60, schritt: 1, einheit: "min" },
            { w: "sperre.beimZuklappen", art: "schalter", de: "Vor dem Schlafen sperren", en: "Lock before sleep" },
            { w: "sperre.musik", art: "schalter", de: "Musik auf der Sperre", en: "Music on the lock screen" },
            { w: "sperre.wetter", art: "schalter", de: "Wetter auf der Sperre", en: "Weather on the lock screen" },
            { w: "sperre.uhrStil", mehr: true, art: "wahl", de: "Uhr", en: "Clock", werte: [["gross", "Groß", "Large"], ["gestapelt", "Gestapelt", "Stacked"]] },
            { w: "energie.bildschirmAusMinuten", art: "regler", de: "Bildschirm aus nach", en: "Screen off after", von: 0, bis: 60, schritt: 1, einheit: "min" },
            { w: "energie.schlafMinuten", art: "regler", de: "Schlafen nach", en: "Sleep after", von: 0, bis: 120, schritt: 5, einheit: "min" },
            { w: "energie.schlafNurAkku", art: "schalter", de: "Nur im Akkubetrieb schlafen", en: "Sleep on battery only" },
            { w: "energie.nachtWaerme", mehr: true, art: "regler", de: "Farbe des Nachtlichts", en: "Night light colour", von: 2500, bis: 6000, schritt: 100, einheit: "K" }] },
        { id: "musik", symbol: "library_music", de: "Musik", en: "Music", gruppe: "musik", punkte: [
            { w: "musik.normalisieren", art: "wahl", de: "Lautstärke angleichen", en: "Normalize volume", werte: [["aus", "Aus", "Off"], ["track", "Je Titel", "Per track"], ["album", "Je Album", "Per album"]] },
            { w: "musik.ueberblenden", art: "wahl", de: "Überblenden", en: "Crossfade", werte: [[0, "Aus", "Off"], [3, "3 s", "3 s"], [6, "6 s", "6 s"], [10, "10 s", "10 s"]] },
            { w: "musik.platz", art: "wahl", de: "Platz für Offline-Musik", en: "Space for offline music", werte: [[5, "5 GB", "5 GB"], [10, "10 GB", "10 GB"], [20, "20 GB", "20 GB"], [50, "50 GB", "50 GB"]] },
            { w: "musik.scrobbeln", art: "schalter", de: "Gehörtes an den Server melden", en: "Report plays to the server" },
            { w: "musik.lueckenlos", mehr: true, art: "schalter", de: "Lückenlos abspielen", en: "Gapless playback" },
            { w: "musik.qualitaetGetaktet", mehr: true, art: "wahl", de: "Qualität im Handy-Netz", en: "Quality on metered networks", werte: [["original", "Original", "Original"], ["320", "320 kbit/s", "320 kbit/s"], ["192", "192 kbit/s", "192 kbit/s"], ["128", "128 kbit/s", "128 kbit/s"]] }] },
        { id: "dateien", symbol: "folder", de: "Dateien", en: "Files", gruppe: "dateien", punkte: [
            { w: "dateien.ansicht", art: "wahl", werte: [["symbole", "Symbole", "Icons"], ["liste", "Liste", "List"]], de: "Ansicht", en: "View" },
            { w: "dateien.symbolGroesse", mehr: true, art: "regler", de: "Größe der Symbole", en: "Icon size", von: 48, bis: 192, schritt: 8, einheit: "px" },
            { w: "dateien.sortierung", art: "wahl", werte: [["name", "Name", "Name"], ["groesse", "Größe", "Size"], ["zeit", "Geändert", "Modified"], ["art", "Art", "Kind"]], de: "Sortieren nach", en: "Sort by" },
            { w: "dateien.absteigend", art: "schalter", de: "Absteigend sortieren", en: "Sort descending" },
            { w: "dateien.versteckt", art: "schalter", de: "Versteckte Dateien zeigen", en: "Show hidden files" },
            { w: "dateien.vorschaubilder", art: "schalter", de: "Vorschaubilder", en: "Thumbnails", hde: "Kleine Bilder statt Symbolen.", hen: "Small pictures instead of icons." }] },
        { id: "terminal", symbol: "terminal", de: "Terminal", en: "Terminal", gruppe: "terminal", punkte: [
            { w: "terminal.farben", art: "bau", datei: "TerminalVorschau", de: "Vorschau und Farben", en: "Preview and colours" },
            { w: "terminal.prompt", art: "wahl", werte: [["pillen", "Pillen", "Pills"], ["zeilen", "Zweizeilig", "Two lines"], ["schlicht", "Schlicht", "Plain"], ["eigen", "Eigener", "Your own"]], de: "Prompt", en: "Prompt", hde: "„Eigener“ lässt den Prompt aus ~/.zshrc oder ~/.bashrc stehen.", hen: "“Your own” keeps the prompt from ~/.zshrc or ~/.bashrc." },
            { w: "terminal.schriftGroesse", art: "regler", de: "Schriftgröße", en: "Font size", von: 6, bis: 32, schritt: 1, einheit: "pt" },
            { w: "terminal.deckkraft", art: "regler", de: "Deckkraft", en: "Opacity", von: 30, bis: 100, schritt: 5, einheit: "%" },
            { w: "terminal.begruessung", art: "wahl", werte: [["klein", "Kurz", "Short"], ["info", "Mit Systemdaten", "With system details"], ["aus", "Aus", "Off"]], de: "Begrüßung", en: "Greeting" },
            { w: "terminal.schrift", mehr: true, art: "text", de: "Schriftart", en: "Font", hde: "Name einer Schrift mit fester Breite.", hen: "Name of a monospaced font." },
            { w: "terminal.schale", mehr: true, art: "wahl", werte: [["zsh", "zsh", "zsh"], ["bash", "bash", "bash"]], de: "Shell", en: "Shell", hde: "Beide mit Prompt und Farben, zsh zusätzlich mit Vorschlägen. Deine ~/.zshrc oder ~/.bashrc wird zum Schluss geladen.", hen: "Both with prompt and colours, zsh also with suggestions. Your ~/.zshrc or ~/.bashrc is loaded last." },
            { w: "terminal.hilfen", mehr: true, art: "schalter", de: "Vorschläge und Farben beim Tippen", en: "Suggestions and colours while typing", hde: "Wirkt in neuen Fenstern.", hen: "Applies to new windows." },
            { w: "terminal.zeilenhoehe", mehr: true, art: "regler", de: "Zeilenhöhe", en: "Line height", von: 80, bis: 200, schritt: 5, einheit: "%" },
            { w: "terminal.innenabstand", mehr: true, art: "regler", de: "Innenabstand", en: "Padding", von: 0, bis: 60, schritt: 2, einheit: "pt" },
            { w: "terminal.weichzeichnen", mehr: true, art: "schalter", de: "Hintergrund weichzeichnen", en: "Blur the background", hde: "Wirkt nur bei einer Deckkraft unter 100 %.", hen: "Only with an opacity below 100%." },
            { w: "terminal.zeiger", mehr: true, art: "wahl", werte: [["strich", "Strich", "Bar"], ["block", "Block", "Block"], ["unterstrich", "Unterstrich", "Underline"]], de: "Zeigerform", en: "Cursor shape" },
            { w: "terminal.blinken", mehr: true, art: "schalter", de: "Zeiger blinkt", en: "Blinking cursor" },
            { w: "terminal.reiter", mehr: true, art: "wahl", werte: [["oben", "Oben", "Top"], ["unten", "Unten", "Bottom"], ["aus", "Aus", "Off"]], de: "Reiterleiste", en: "Tab bar", hde: "Erscheint ab dem zweiten Reiter.", hen: "Appears from the second tab on." },
            { w: "terminal.reiterStil", mehr: true, art: "wahl", werte: [["pillen", "Pillen", "Pills"], ["schlicht", "Schlicht", "Plain"], ["verlauf", "Verlauf", "Fade"], ["schraeg", "Schräg", "Slanted"], ["pfeile", "Pfeile", "Arrows"]], de: "Aussehen der Reiter", en: "Tab style" },
            { w: "terminal.verlauf", mehr: true, art: "regler", de: "Zeilen zum Zurückrollen", en: "Scrollback lines", von: 0, bis: 50000, schritt: 1000, einheit: "", hde: "Viele Zeilen brauchen mehr Arbeitsspeicher.", hen: "Many lines need more memory." },
            { w: "terminal.meldung", mehr: true, art: "schalter", de: "Melden, wenn ein langer Befehl fertig ist", en: "Notify when a long command finishes", hde: "Nur wenn das Terminal gerade nicht vorne ist, ab 20 Sekunden.", hen: "Only when the terminal is not in front, from 20 seconds on." },
            { w: "terminal.auswahlKopiert", mehr: true, art: "schalter", de: "Auswahl gleich kopieren", en: "Copy on select" },
            { w: "terminal.glocke", mehr: true, art: "schalter", de: "Signalton", en: "Bell" },
            { w: "terminal.shell", mehr: true, art: "text", leer: true, de: "Andere Shell", en: "Other shell", hde: "Voller Pfad, zum Beispiel /usr/bin/fish. Hat Vorrang und startet ohne Orchards Zugaben.", hen: "Full path, such as /usr/bin/fish. Takes precedence and starts without Orchard’s extras." }] },
        { id: "assistent", symbol: "forum", de: "Assistent", en: "Assistant", gruppe: "assistent", punkte: [
            { w: "assistent.an", art: "schalter", de: "Assistent zeigen", en: "Show the assistant", hde: "Chat mit einer KI deiner Wahl. Gesendet wird erst, wenn du einen Anbieter gewählt hast. Ordner und Rechte stellst du in der App ein.", hen: "Chat with an AI of your choice. Nothing is sent before you have chosen a provider. Folders and permissions are set in the app." },
            { w: "assistent.seite", art: "wahl", de: "Seite", en: "Side", werte: [["links", "Links", "Left"], ["rechts", "Rechts", "Right"]] },
            { w: "assistent.breite", mehr: true, art: "regler", de: "Breite", en: "Width", von: 360, bis: 600, schritt: 20, einheit: "px" },
            { w: "assistent.verlauf", art: "schalter", de: "Gespräche behalten", en: "Keep conversations", hde: "Aus: Beim Schließen wird das Gespräch gelöscht.", hen: "Off: the conversation is deleted when you close it." },
            { w: "assistent.schnellfragen", art: "reihe", de: "Schnellfragen ohne KI", en: "Quick questions without AI", werte: [["akku", "Akku", "Battery"], ["speicher", "Speicher", "Memory"], ["platz", "Platz", "Storage"], ["prozesse", "Langsam?", "Slow?"], ["ip", "Adresse", "Address"], ["warnungen", "Warnungen", "Warnings"]] }] },
        { id: "geschaeft", symbol: "storefront", de: "Geschäft", en: "Business", gruppe: "geschaeft", punkte: [
            { w: "geschaeft.an", art: "schalter", de: "Geschäft einschalten", en: "Turn on Business", hde: "Kunden, Angebote, Rechnungen, Ausgaben und Wartung. Alles bleibt auf diesem Gerät. Ausschalten löscht nichts.", hen: "Customers, quotes, invoices, expenses and maintenance. Everything stays on this device. Turning it off deletes nothing." }] },
        { id: "infrastruktur", symbol: "dns", de: "Infrastruktur", en: "Infrastructure", gruppe: "infrastruktur", punkte: [
            { w: "infrastruktur.nurNetzteil", art: "schalter", de: "Geräte nur am Netzteil prüfen", en: "Check devices only on mains power", hde: "Ein- und ausgeschaltet wird die Infrastruktur in ihrer App.", hen: "Infrastructure is turned on and off in its app." },
            { w: "infrastruktur.internetZiel", art: "text", de: "Adresse für die Internetmessung", en: "Address for the internet measurement" }] },
        { id: "aktualisierung", symbol: "system_update_alt", de: "Updates", en: "Updates", gruppe: "aktualisierung", punkte: [
            { art: "bau", datei: "SeiteAktualisierung", de: "Updates", en: "Updates" },
            { w: "aktualisierung.stunden", art: "wahl", de: "Nachsehen", en: "Check", hde: "Nie im Akkubetrieb unter 30 % und nicht über getaktete Verbindungen wie einen Handy-Hotspot. Installiert wird nur, wenn du es startest.", hen: "Never on battery below 30% and not over metered connections such as a phone hotspot. Nothing is installed unless you start it.", werte: [[0, "Nur von Hand", "Only by hand"], [6, "Alle 6 Stunden", "Every 6 hours"], [12, "Alle 12 Stunden", "Every 12 hours"], [24, "Täglich", "Daily"], [168, "Wöchentlich", "Weekly"]] },
            { w: "aktualisierung.melden", art: "schalter", de: "Bei wichtigen Updates Bescheid sagen", en: "Notify about important updates", hde: "Sicherheitsupdates und neue Orchard-Versionen, jedes nur einmal.", hen: "Security updates and new Orchard versions, each only once." },
            { w: "aktualisierung.nachrichten", art: "schalter", de: "Arch-Nachrichten zeigen", en: "Show Arch news", hde: "Manche Updates brauchen vorher einen Handgriff. Wird nur geladen, wenn Updates da sind.", hen: "Some updates need a manual step first. Only fetched when updates are available." }] },
        { id: "tasten", symbol: "keyboard", de: "Tasten", en: "Keyboard shortcuts", gruppe: "", punkte: [{ art: "tasten", de: "Tasten", en: "Keyboard shortcuts" }] },
        { id: "system", symbol: "build", de: "System", en: "System", gruppe: "", punkte: [
            { art: "befehl", befehl: ["orchard-programme"], knopf: ["Auswählen", "Choose"], de: "Programme installieren", en: "Install apps", hde: "Browser, Chat, Büro, Medien und mehr zum Ankreuzen.", hen: "Browsers, chat, office, media and more to tick." },
            { art: "befehl", befehl: ["orchard-pruefen"], knopf: ["Prüfen", "Check"], de: "Orchard prüfen", en: "Check Orchard", hde: "Zeigt, ob alles da ist und läuft.", hen: "Shows whether everything is in place and running." },
            { art: "befehl", befehl: ["orchard-startmenue", "zeige"], knopf: ["Ansehen", "Show"], de: "Start-Auswahl des Computers", en: "Boot menu of the computer", hde: "Zeigt zuerst nur, was es gibt. Einrichten: orchard-startmenue einrichten", hen: "Only shows what there is. To set it up: orchard-startmenue setup" },
            { art: "befehl", befehl: ["orchard-cyber"], knopf: ["Öffnen", "Open"], de: "Cyber-Umgebung", en: "Security lab", hde: "Werkzeuge zum Lernen und für erlaubte Tests, in einem eigenen Container. Nur für eigene Systeme oder mit Erlaubnis.", hen: "Tools for learning and permitted tests, in a separate container. Only for your own systems or with permission." }] },
        { id: "ueber", symbol: "info", de: "Über Orchard", en: "About Orchard", gruppe: "", punkte: [{ art: "info", de: "Über Orchard", en: "About Orchard" }] }
    ]

    function suche(frage) {
        const f = frage.trim().toLowerCase();
        if (f === "")
            return [];
        const l = [];
        for (const s of liste)
            for (const p of s.punkte)
                if (p.art !== "gruppe" && [p.de, p.en, p.hde, p.hen, s.de, s.en].some(t => t && t.toLowerCase().includes(f)))
                    l.push(Object.assign({ seite: s.id }, p));
        return l;
    }
}
