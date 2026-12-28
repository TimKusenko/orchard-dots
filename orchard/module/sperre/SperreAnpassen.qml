import QtQuick
import QtQuick.Dialogs
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import "anpassen.js" as Anpassen

// Sperrbildschirm anpassen: die echte Sperransicht bildschirmfüllend im Bearbeiten-Modus. Uhr und Widgets
// antippen, Uhr und Passwortfeld ziehen, unten die passenden Möglichkeiten – jede Änderung gilt sofort (live).
// „Fertig“ behält, „Abbrechen“ (oder Esc) stellt den Stand von vorher wieder her.
// SICHERHEIT: Das ist KEINE Sperre, sondern eine gewöhnliche Fläche über der entsperrten Sitzung. Sperre.qml lädt
// sie nur, solange nicht gesperrt ist, und schließt sie beim Sperren; die echte Sperre (WlSessionLock) bleibt
// unverändert und kennt keinen Bearbeiten-Modus. Gezeigt werden nur Beispiel-Mitteilungen und -Musik.
PanelWindow {
    id: fenster

    signal fertig

    // Alles, was dieser Modus ändern kann – für „Abbrechen“.
    readonly property var schluessel: ["sperre.uhrStil", "anmeldung.uhrFarbe", "anmeldung.uhrFarbeEigen", "anmeldung.uhrSchrift", "anmeldung.uhrGewicht", "anmeldung.uhrGroesse", "anmeldung.datum", "anmeldung.uhrLage", "anmeldung.lage", "sperre.wetter", "sperre.musik", "sperre.kalender", "sperre.wecker", "sperre.mitteilungen", "sperre.ausschalten", "anmeldung.akku", "anmeldung.netz", "anmeldung.tastatur", "anmeldung.hintergrund", "anmeldung.bild", "anmeldung.unschaerfe", "anmeldung.abdunkeln", "anmeldung.verlauf", "anmeldung.verlaufFarbe"]
    property var vorher: ({})
    property string bereich: "uhr" // uhr, widgets, hintergrund, anordnung
    readonly property var bereiche: [["uhr", "schedule", "Uhr", "Clock"], ["widgets", "widgets", "Widgets", "Widgets"], ["hintergrund", "wallpaper", "Hintergrund", "Background"], ["anordnung", "open_with", "Anordnung", "Layout"]]

    function w(k, v) {
        return Einstellungen.wert(k, v);
    }
    function setze(k, v) {
        Einstellungen.setze(k, v);
    }
    function abbrechen() {
        for (const k of schluessel)
            if (JSON.stringify(Einstellungen.wert(k)) !== JSON.stringify(vorher[k]))
                Einstellungen.setze(k, vorher[k]);
        fertig();
    }
    Component.onCompleted: {
        const v = {};
        for (const k of schluessel)
            v[k] = Einstellungen.wert(k);
        vorher = v;
    }

    screen: Quickshell.screens.find(s => s.name === Hypr.fokusSchirm) ?? Quickshell.screens[0]
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-sperre-anpassen"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "#000000"

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: fenster.abbrechen()
        Keys.onReturnPressed: fenster.fertig()

        // Die Bühne: dieselbe Sperransicht in voller Größe, verkleinert auf den Platz zwischen Kopfzeile und Blatt.
        Rectangle {
            x: buehne.x - 1
            y: buehne.y - 1
            width: buehne.width * buehne.scale + 2
            height: buehne.height * buehne.scale + 2
            radius: 18
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.25)
        }
        Item {
            id: buehne
            readonly property real oben: 72
            readonly property real platz: blatt.y - 18 - oben
            width: parent.width
            height: parent.height
            scale: Math.min(1, platz / height)
            transformOrigin: Item.TopLeft
            x: Math.round((parent.width - width * scale) / 2)
            y: oben
            clip: true

        Sperransicht {
            id: ansicht
            anchors.fill: parent
            vorschau: true
            name: Einstellungen.wert("anmeldung.anzeigeName", "") || Quickshell.env("USER") || ""
        }
        // Daneben antippen: Hintergrund.
        MouseArea {
            anchors.fill: parent
            onClicked: fenster.bereich = "hintergrund"
        }

        // Rahmen um antippbare Teile. Uhr und Passwortfeld lassen sich ziehen: wo man loslässt, rasten sie ein.
        component Rahmen: Item {
            id: rahmen
            required property Item teil
            required property string ziel
            property string ziehen: "" // "uhr" oder "anmeldung"
            property point start
            property bool zieht: false
            readonly property bool gewaehlt: fenster.bereich === ziel
            visible: teil !== null && teil.visible && teil.width > 0
            x: (teil?.x ?? 0) - 12
            y: (teil?.y ?? 0) - 10
            width: (teil?.width ?? 0) + 24
            height: (teil?.height ?? 0) + 20
            Rectangle {
                anchors.fill: parent
                radius: 22
                color: rahmen.gewaehlt ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                border.width: rahmen.gewaehlt || maus.containsMouse ? 2 : 1.5
                border.color: rahmen.gewaehlt ? Optik.akzent : Qt.rgba(1, 1, 1, maus.containsMouse ? 0.8 : 0.45)
                opacity: rahmen.zieht ? 0.4 : 1
            }
            // Was beim Ziehen mitwandert.
            Rectangle {
                visible: rahmen.zieht
                x: maus.mouseX - width / 2
                y: maus.mouseY - height / 2
                width: rahmen.width
                height: rahmen.height
                radius: 22
                color: Qt.alpha(Optik.akzent, 0.25)
                border.width: 2
                border.color: Optik.akzent
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: rahmen.ziehen !== "" ? Qt.OpenHandCursor : Qt.PointingHandCursor
                onPressed: e => {
                    rahmen.start = Qt.point(e.x, e.y);
                    fenster.bereich = rahmen.ziel;
                }
                onPositionChanged: e => {
                    if (pressed && rahmen.ziehen !== "" && Math.abs(e.x - rahmen.start.x) + Math.abs(e.y - rahmen.start.y) > 24)
                        rahmen.zieht = true;
                }
                onReleased: e => {
                    if (!rahmen.zieht)
                        return;
                    rahmen.zieht = false;
                    const p = mapToItem(ansicht, e.x, e.y);
                    fenster.einrasten(rahmen.ziehen, p.x / ansicht.width, p.y / ansicht.height);
                }
            }
        }
        Rahmen {
            teil: ansicht.teile.uhr
            ziel: "uhr"
            ziehen: "uhr"
        }
        Rahmen {
            teil: ansicht.teile.woche
            ziel: "widgets"
        }
        Rahmen {
            teil: ansicht.teile.infos
            ziel: "widgets"
        }
        Rahmen {
            teil: ansicht.teile.musik
            ziel: "widgets"
        }
        Rahmen {
            teil: ansicht.teile.mitteilungen
            ziel: "widgets"
        }
        Rahmen {
            teil: ansicht.teile.anmeldung
            ziel: "anordnung"
            ziehen: "anmeldung"
        }

        }

        // ── Oben: Abbrechen · Titel · Fertig ──
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 18
            spacing: 12
            Knopf {
                height: 40
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: fenster.abbrechen()
            }
            Rectangle {
                height: 40
                width: titel.implicitWidth + 32
                radius: 20
                color: Qt.rgba(0.1, 0.1, 0.12, 0.78)
                Schrift {
                    id: titel
                    anchors.centerIn: parent
                    text: Sprache.t("Sperrbildschirm anpassen", "Customise lock screen")
                    color: "#ffffff"
                    font.weight: Font.DemiBold
                }
            }
            Knopf {
                height: 40
                aktiv: true
                symbol: "check"
                text: Sprache.t("Fertig", "Done")
                onGedrueckt: fenster.fertig()
            }
        }

        // ── Unten: Möglichkeiten zum gewählten Teil ──
        Rectangle {
            id: blatt
            readonly property real innen: 18
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - 22
            width: Math.min(820, parent.width - 40)
            height: reiter.height + inhalt.height + 3 * innen
            radius: 26
            color: Qt.rgba(0.08, 0.08, 0.1, 0.92)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)
            MouseArea {
                anchors.fill: parent // nichts fällt zum Hintergrund durch
            }
            Row {
                id: reiter
                x: blatt.innen
                y: blatt.innen
                spacing: 6
                Repeater {
                    model: fenster.bereiche
                    Knopf {
                        required property var modelData
                        height: 34
                        flach: true
                        symbol: modelData[1]
                        text: Sprache.t(modelData[2], modelData[3])
                        aktiv: fenster.bereich === modelData[0]
                        onGedrueckt: fenster.bereich = modelData[0]
                    }
                }
            }
            Column {
                id: inhalt
                x: blatt.innen
                y: reiter.y + reiter.height + blatt.innen
                width: blatt.width - 2 * blatt.innen
                spacing: 12
                Loader {
                    width: parent.width
                    sourceComponent: ({ uhr: teilUhr, widgets: teilWidgets, hintergrund: teilHintergrund, anordnung: teilAnordnung })[fenster.bereich] ?? teilUhr
                }
            }
        }
    }

    // ── Bausteine für das Blatt ──
    component Zeile: Row {
        property string titel
        spacing: 8
        Schrift {
            width: 116
            height: 34
            verticalAlignment: Text.AlignVCenter
            text: parent.titel
            color: "#ffffff"
            opacity: 0.75
            groesse: Optik.klein + 1
        }
    }
    component Wahl: Knopf {
        required property string k
        required property var wert
        height: 34
        aktiv: JSON.stringify(fenster.w(k)) === JSON.stringify(wert)
        onGedrueckt: fenster.setze(k, wert)
    }
    component Farbpunkt: Rectangle {
        required property color farbe
        property bool gewaehlt: false
        signal gewaehltWorden
        width: 30
        height: 30
        radius: 15
        color: farbe
        border.width: gewaehlt ? 3 : 1
        border.color: gewaehlt ? Optik.akzent : Qt.rgba(1, 1, 1, 0.35)
        anchors.verticalCenter: parent?.verticalCenter
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.gewaehltWorden()
        }
    }
    // Ein Wert mit − und +.
    component Stufe: Row {
        id: stufe
        required property string k
        required property real von
        required property real bis
        required property real schritt
        property string einheit: ""
        readonly property real jetzt: Number(fenster.w(k, von)) || 0
        spacing: 6
        Knopf {
            height: 34
            symbol: "remove"
            enabled: stufe.jetzt > stufe.von
            onGedrueckt: fenster.setze(stufe.k, Math.max(stufe.von, stufe.jetzt - stufe.schritt))
        }
        Schrift {
            width: 64
            height: 34
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: Math.round(stufe.jetzt) + " " + stufe.einheit
            color: "#ffffff"
        }
        Knopf {
            height: 34
            symbol: "add"
            enabled: stufe.jetzt < stufe.bis
            onGedrueckt: fenster.setze(stufe.k, Math.min(stufe.bis, stufe.jetzt + stufe.schritt))
        }
    }

    readonly property var uhrFarben: ["#ffe8b0", "#b8e0ff", "#c8f5d4", "#ffc9de", "#e2d4ff", "#ffd2a8"]
    // Schriften: Standard und, was davon installiert ist.
    readonly property var schriften: {
        const da = Qt.fontFamilies();
        return [""].concat(["Inter", "Noto Serif", "DejaVu Serif", "Cantarell", "Fira Sans", "JetBrains Mono", "Noto Sans Mono"].filter(f => da.indexOf(f) >= 0)).slice(0, 6);
    }

    Component {
        id: teilUhr
        Column {
            spacing: 8
            Zeile {
                titel: Sprache.t("Stil", "Style")
                Repeater {
                    model: [["gross", "Groß", "Large"], ["gestapelt", "Gestapelt", "Stacked"], ["klein", "Klein", "Small"], ["analog", "Zifferblatt", "Analogue"], ["aus", "Aus", "Off"]]
                    Wahl {
                        required property var modelData
                        k: "sperre.uhrStil"
                        wert: modelData[0]
                        text: Sprache.t(modelData[1], modelData[2])
                    }
                }
            }
            Zeile {
                titel: Sprache.t("Farbe", "Colour")
                Farbpunkt {
                    farbe: "#ffffff"
                    gewaehlt: fenster.w("anmeldung.uhrFarbe", "weiss") === "weiss"
                    onGewaehltWorden: fenster.setze("anmeldung.uhrFarbe", "weiss")
                }
                Farbpunkt {
                    farbe: Optik.akzent
                    gewaehlt: fenster.w("anmeldung.uhrFarbe", "weiss") === "akzent"
                    onGewaehltWorden: fenster.setze("anmeldung.uhrFarbe", "akzent")
                }
                Repeater {
                    model: fenster.uhrFarben
                    Farbpunkt {
                        required property string modelData
                        farbe: modelData
                        gewaehlt: fenster.w("anmeldung.uhrFarbe", "weiss") === "eigen" && String(fenster.w("anmeldung.uhrFarbeEigen", "")).toLowerCase() === modelData
                        onGewaehltWorden: {
                            fenster.setze("anmeldung.uhrFarbeEigen", modelData);
                            fenster.setze("anmeldung.uhrFarbe", "eigen");
                        }
                    }
                }
            }
            Zeile {
                titel: Sprache.t("Schrift", "Font")
                Repeater {
                    model: fenster.schriften
                    Wahl {
                        required property string modelData
                        k: "anmeldung.uhrSchrift"
                        wert: modelData
                        text: modelData === "" ? Sprache.t("Standard", "Default") : modelData
                    }
                }
            }
            Zeile {
                titel: Sprache.t("Stärke", "Weight")
                Repeater {
                    model: [["duenn", "Dünn", "Light"], ["normal", "Normal", "Regular"], ["halbfett", "Halbfett", "Semibold"], ["fett", "Fett", "Bold"]]
                    Wahl {
                        required property var modelData
                        k: "anmeldung.uhrGewicht"
                        wert: modelData[0]
                        text: Sprache.t(modelData[1], modelData[2])
                    }
                }
            }
            Zeile {
                titel: Sprache.t("Größe", "Size")
                Stufe {
                    k: "anmeldung.uhrGroesse"
                    von: 50
                    bis: 160
                    schritt: 10
                    einheit: "%"
                }
                Knopf {
                    height: 34
                    symbol: "calendar_today"
                    text: Sprache.t("Datum", "Date")
                    aktiv: fenster.w("anmeldung.datum", true) === true
                    onGedrueckt: fenster.setze("anmeldung.datum", !aktiv)
                }
            }
        }
    }

    // Widgets antippen: an/aus. Was an ist, leuchtet.
    Component {
        id: teilWidgets
        Column {
            spacing: 8
            Schrift {
                text: Sprache.t("Antippen zum Hinzufügen oder Entfernen.", "Tap to add or remove.")
                color: "#ffffff"
                opacity: 0.7
                groesse: Optik.klein
            }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: [["sperre.wetter", true, "partly_cloudy_day", "Wetter", "Weather"], ["sperre.musik", true, "music_note", "Musik", "Music"], ["sperre.kalender", false, "calendar_month", "Woche", "Week"], ["sperre.wecker", true, "alarm", "Wecker", "Alarm"], ["sperre.mitteilungen", "anzahl", "notifications", "Mitteilungen", "Notifications"], ["anmeldung.akku", true, "battery_full", "Akku", "Battery"], ["anmeldung.netz", false, "wifi", "Netzwerk", "Network"], ["anmeldung.tastatur", true, "keyboard", "Tastatur", "Keyboard"], ["sperre.ausschalten", true, "power_settings_new", "Ausschalten", "Power"]]
                    Knopf {
                        required property var modelData
                        readonly property bool istWahl: typeof modelData[1] === "string"
                        height: 36
                        symbol: modelData[2]
                        text: Sprache.t(modelData[3], modelData[4])
                        aktiv: istWahl ? fenster.w(modelData[0], modelData[1]) !== "aus" : fenster.w(modelData[0], modelData[1]) === true
                        onGedrueckt: fenster.setze(modelData[0], istWahl ? (aktiv ? "aus" : "anzahl") : !aktiv)
                    }
                }
            }
        }
    }

    Component {
        id: teilHintergrund
        Column {
            spacing: 8
            Zeile {
                titel: Sprache.t("Bild", "Picture")
                Repeater {
                    model: [["bild", "Wie der Schreibtisch", "Same as desktop"], ["farbe", "Farbverlauf", "Gradient"], ["diashow", "Diashow", "Slideshow"]]
                    Wahl {
                        required property var modelData
                        k: "anmeldung.hintergrund"
                        wert: modelData[0]
                        text: Sprache.t(modelData[1], modelData[2])
                    }
                }
                Knopf {
                    height: 34
                    symbol: "image"
                    text: Sprache.t("Eigenes …", "Own …")
                    aktiv: fenster.w("anmeldung.hintergrund", "bild") === "eigen"
                    onGedrueckt: bildWahl.open()
                }
            }
            Zeile {
                titel: Sprache.t("Verlauf", "Gradient")
                visible: fenster.w("anmeldung.hintergrund", "bild") === "farbe"
                Farbpunkt {
                    farbe: Optik.akzent
                    gewaehlt: fenster.w("anmeldung.verlauf", "akzent") === "akzent"
                    onGewaehltWorden: fenster.setze("anmeldung.verlauf", "akzent")
                }
                Repeater {
                    model: ["#7c5cff", "#2f8fef", "#17a398", "#e8793a", "#e5484d"]
                    Farbpunkt {
                        required property string modelData
                        farbe: modelData
                        gewaehlt: fenster.w("anmeldung.verlauf", "akzent") === "eigen" && String(fenster.w("anmeldung.verlaufFarbe", "")).toLowerCase() === modelData
                        onGewaehltWorden: {
                            fenster.setze("anmeldung.verlaufFarbe", modelData);
                            fenster.setze("anmeldung.verlauf", "eigen");
                        }
                    }
                }
            }
            Zeile {
                titel: Sprache.t("Unschärfe", "Blur")
                visible: fenster.w("anmeldung.hintergrund", "bild") !== "farbe"
                Stufe {
                    k: "anmeldung.unschaerfe"
                    von: 0
                    bis: 60
                    schritt: 6
                    einheit: "px"
                }
            }
            Zeile {
                titel: Sprache.t("Abdunkeln", "Dim")
                Stufe {
                    k: "anmeldung.abdunkeln"
                    von: 0
                    bis: 80
                    schritt: 5
                    einheit: "%"
                }
            }
        }
    }

    Component {
        id: teilAnordnung
        Column {
            spacing: 8
            Schrift {
                text: Sprache.t("Oder Uhr und Passwortfeld direkt ziehen.", "Or drag the clock and the password field directly.")
                color: "#ffffff"
                opacity: 0.7
                groesse: Optik.klein
            }
            Zeile {
                titel: Sprache.t("Uhr", "Clock")
                Repeater {
                    model: [["oben", "Oben", "Top"], ["mitte", "Mitte", "Centre"], ["links", "Links", "Left"], ["rechts", "Rechts", "Right"]]
                    Wahl {
                        required property var modelData
                        k: "anmeldung.uhrLage"
                        wert: modelData[0]
                        text: Sprache.t(modelData[1], modelData[2])
                    }
                }
            }
            Zeile {
                titel: Sprache.t("Passwortfeld", "Password field")
                Repeater {
                    model: [["unten", "Unten", "Bottom"], ["mitte", "Mitte", "Centre"], ["links", "Links", "Left"]]
                    Wahl {
                        required property var modelData
                        k: "anmeldung.lage"
                        wert: modelData[0]
                        text: Sprache.t(modelData[1], modelData[2])
                    }
                }
            }
        }
    }

    // Losgelassen bei (fx, fy) – Anteile der Breite und Höhe. Die Regel steht in anpassen.js (getestet).
    function einrasten(was, fx, fy) {
        if (was === "uhr")
            setze("anmeldung.uhrLage", Anpassen.uhrLage(fx, fy));
        else if (was === "anmeldung")
            setze("anmeldung.lage", Anpassen.feldLage(fx, fy));
    }

    FileDialog {
        id: bildWahl
        title: Sprache.t("Bild für Anmeldung und Sperre", "Picture for login and lock screen")
        nameFilters: [Sprache.t("Bilder", "Pictures") + " (*.jpg *.jpeg *.png *.webp)"]
        onAccepted: {
            fenster.setze("anmeldung.bild", decodeURIComponent(String(selectedFile).replace(/^file:\/\//, "")));
            fenster.setze("anmeldung.hintergrund", "eigen");
        }
    }
}
