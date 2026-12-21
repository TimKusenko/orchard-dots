import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Seite „Updates": großer Zustand, zwei Knöpfe, Hinweise, Pakete nach Quelle zum Aufklappen, darunter Eckdaten.
Item {
    id: wurzel

    readonly property var a: Aktualisierung
    readonly property int n: a.anzahl
    readonly property bool da: a.stand !== null
    property string auf: "" // aufgeklappte Quelle
    function zahl(k, de, en) {
        return k === 1 ? "1 " + Sprache.t(de, en) : k + " " + Sprache.t(de + "s", en + "s");
    }

    implicitHeight: spalte.implicitHeight

    ColumnLayout {
        id: spalte
        width: parent.width
        spacing: 14

        // --- Zustand; ist es eng, rutschen die Knöpfe unter die Zahl ---
        GridLayout {
            readonly property bool schmal: wurzel.width < 640
            Layout.fillWidth: true
            columns: schmal ? 2 : 3
            columnSpacing: 14
            rowSpacing: 10
            Rectangle {
                Layout.preferredWidth: 60
                Layout.preferredHeight: 60
                radius: 30
                color: wurzel.n > 0 ? Optik.akzent : Optik.beruehrt
                Symbol {
                    id: kreisBild
                    anchors.centerIn: parent
                    name: wurzel.a.sucht ? "progress_activity" : wurzel.n > 0 ? "download" : wurzel.da && wurzel.a.fehler.length === 0 ? "check" : "update"
                    groesse: 30
                    voll: true
                    color: wurzel.n > 0 ? Optik.aufAkzent : wurzel.da && wurzel.a.fehler.length === 0 ? Optik.gut : Optik.text
                    RotationAnimation on rotation {
                        running: wurzel.a.sucht && Bewegung.an
                        from: 0
                        to: 360
                        duration: 1100
                        loops: Animation.Infinite
                        onRunningChanged: if (!running)
                            kreisBild.rotation = 0
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Schrift {
                    Layout.fillWidth: true
                    text: wurzel.n > 0 ? wurzel.zahl(wurzel.n, "Update", "update") : !wurzel.da ? Sprache.t("Noch nicht gesucht", "Not checked yet") : wurzel.a.fehler.length > 0 ? Sprache.t("Suche unvollständig", "Check incomplete") : Sprache.t("Alles aktuell", "Everything is up to date")
                    groesse: 26
                    font.weight: Font.Bold
                }
                Schrift {
                    Layout.fillWidth: true
                    leise: true
                    text: wurzel.a.laeuft ? Sprache.t("Läuft im Terminal …", "Running in the terminal …") : wurzel.a.sucht ? Sprache.t("Sucht gerade …", "Checking …") : !wurzel.da ? Sprache.t("Ein Klick auf Suchen sieht nach.", "Click Check to look.") : (wurzel.n > 0 && wurzel.a.laden > 0 ? System.menge(wurzel.a.laden) + Sprache.t(" zu laden · ", " to download · ") : "") + Sprache.t("Gesucht ", "Checked ") + wurzel.a.wann(wurzel.a.stand.zeit)
                }
            }
            RowLayout {
                Layout.columnSpan: parent.schmal ? 2 : 1
                Layout.alignment: Qt.AlignRight
                spacing: 8
                Knopf {
                    symbol: "refresh"
                    text: Sprache.t("Suchen", "Check")
                    enabled: !wurzel.a.sucht
                    onGedrueckt: wurzel.a.suche()
                }
                Knopf {
                    visible: wurzel.n > 0
                    aktiv: true
                    symbol: "download"
                    text: Sprache.t("Alles aktualisieren", "Update all")
                    enabled: !wurzel.a.laeuft
                    onGedrueckt: wurzel.a.installiere("alles")
                }
            }
        }

        // --- Hinweise: nur, was gerade zählt ---
        ColumnLayout {
            Layout.fillWidth: true
            visible: hinweise.count > 0
            spacing: 2
        Repeater {
            id: hinweise
            model: {
                const l = [], a = wurzel.a;
                if (a.neustart !== "")
                    l.push({ s: "restart_alt", warn: true, de: a.neustart === "kern" ? "Neustart empfohlen: Der neue Kernel läuft erst danach." : "Neustart empfohlen: Wichtige Teile des Systems sind neu.", en: a.neustart === "kern" ? "Restart recommended: the new kernel only runs after that." : "Restart recommended: important parts of the system are new." });
                for (const f of a.fehler)
                    l.push({ s: "cloud_off", warn: true, de: f.de, en: f.en });
                if (a.lauf === "fehler" && !a.laeuft)
                    l.push({ s: "error", warn: true, de: "Der letzte Lauf ist nicht ganz durchgelaufen (" + a.wann(a.laufZeit) + ").", en: "The last run did not finish completely (" + a.wann(a.laufZeit) + ")." });
                for (const m of a.nachrichten)
                    l.push({ s: "campaign", warn: false, de: "Arch meldet: " + m.titel, en: "Arch news: " + m.titel, adresse: m.adresse });
                if (a.pacnew > 0)
                    l.push({ s: "difference", warn: false, de: (a.pacnew === 1 ? "Eine neue Einstellungsdatei in /etc wartet" : a.pacnew + " neue Einstellungsdateien in /etc warten") + " (.pacnew). Vergleichen: sudo pacdiff", en: (a.pacnew === 1 ? "A new config file in /etc is waiting" : a.pacnew + " new config files in /etc are waiting") + " (.pacnew). Compare: sudo pacdiff" });
                return l;
            }
            RowLayout {
                id: hinweis
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumHeight: 30
                spacing: 10
                Symbol {
                    name: hinweis.modelData.s
                    color: hinweis.modelData.warn ? Optik.warnung : Optik.akzent
                    voll: true
                }
                Schrift {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    groesse: Optik.klein + 1
                    text: Sprache.t(hinweis.modelData.de, hinweis.modelData.en)
                }
                Knopf {
                    visible: hinweis.modelData.adresse !== undefined
                    flach: true
                    Layout.preferredHeight: 28
                    symbol: "open_in_new"
                    text: Sprache.t("Lesen", "Read")
                    onGedrueckt: Quickshell.execDetached(["xdg-open", hinweis.modelData.adresse])
                }
            }
        }
        }

        // --- Quellen zum Aufklappen ---
        Karte {
            Layout.fillWidth: true
            Layout.preferredHeight: quellen.implicitHeight
            visible: wurzel.da
            ColumnLayout {
                id: quellen
                width: parent.width
                spacing: 0
                Repeater {
                    model: [
                        { id: "arch", s: "deployed_code", de: "Arch-Pakete", en: "Arch packages", liste: wurzel.a.arch, da: wurzel.a.stand?.arch?.da ?? false },
                        { id: "aur", s: "group", de: "AUR", en: "AUR", liste: wurzel.a.aur, da: wurzel.a.stand?.aur?.da ?? false },
                        { id: "flatpak", s: "inventory_2", de: "Flatpak", en: "Flatpak", liste: wurzel.a.flatpak, da: wurzel.a.stand?.flatpak?.da ?? false },
                        { id: "orchard", s: "potted_plant", de: "Orchard", en: "Orchard", liste: [], da: true }
                    ].filter(q => q.da)
                    Quelle {}
                }
            }
        }

        // --- Eckdaten ---
        GridLayout {
            Layout.fillWidth: true
            visible: wurzel.da
            columns: wurzel.width < 640 ? 1 : 3
            columnSpacing: 10
            rowSpacing: 10
            Eckdatum {
                symbol: "potted_plant"
                name: "Orchard"
                wert: (wurzel.a.stand?.orchard?.stand ?? "") === "" ? Sprache.t("unbekannt", "unknown") : wurzel.a.stand.orchard.stand.slice(0, 7) + (wurzel.a.stand.orchard.datum ? " · " + new Date(wurzel.a.stand.orchard.datum * 1000).toLocaleDateString(Sprache.gebiet, Sprache.deutsch ? "d. MMM" : "d MMM") : "")
            }
            Eckdatum {
                symbol: "history"
                name: Sprache.t("Letztes Update", "Last update")
                wert: wurzel.a.wann(wurzel.a.stand?.letztes ?? 0)
            }
            Eckdatum {
                symbol: "hard_drive"
                name: Sprache.t("Frei", "Free")
                wert: System.menge(wurzel.a.stand?.frei ?? 0)
            }
        }
    }

    component Eckdatum: Karte {
        id: eck
        property string symbol
        property string name
        property string wert
        Layout.fillWidth: true
        Layout.preferredHeight: 56
        Symbol {
            id: bild
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            name: eck.symbol
            color: Optik.akzent
        }
        Column {
            anchors {
                left: bild.right
                leftMargin: 10
                right: parent.right
                rightMargin: 10
                verticalCenter: parent.verticalCenter
            }
            Schrift {
                width: parent.width
                leise: true
                groesse: Optik.klein
                text: eck.name
            }
            Schrift {
                width: parent.width
                font.weight: Font.DemiBold
                font.features: ({ tnum: 1 })
                text: eck.wert
            }
        }
    }

    // Eine Quelle: Kopfzeile, aufgeklappt die Pakete und ein eigener Knopf.
    component Quelle: ColumnLayout {
        id: quelle
        required property var modelData
        required property int index
        readonly property var q: modelData
        readonly property bool orchard: q.id === "orchard"
        readonly property int menge: orchard ? (wurzel.a.orchardNeu ? 1 : 0) : q.liste.length
        readonly property bool offen: wurzel.auf === q.id && (menge > 0 || orchard)
        readonly property bool kaputt: (wurzel.a.stand?.[q.id]?.fehler ?? null) !== null
        Layout.fillWidth: true
        spacing: 0
        Rectangle {
            visible: quelle.index > 0
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.preferredHeight: 1
            color: Optik.linie
        }
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            MouseArea {
                id: kopfMaus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.auf = wurzel.auf === quelle.q.id ? "" : quelle.q.id
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: Math.max(6, Optik.kartenRundung - 6)
                color: kopfMaus.containsMouse ? Optik.beruehrt : "transparent"
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 14
                spacing: 12
                Symbol {
                    name: quelle.q.s
                    color: quelle.menge > 0 ? Optik.akzent : Optik.leise
                }
                Schrift {
                    Layout.fillWidth: true
                    text: Sprache.t(quelle.q.de, quelle.q.en)
                    font.weight: Font.DemiBold
                }
                Schrift {
                    leise: quelle.menge === 0
                    color: quelle.kaputt && quelle.menge === 0 ? Optik.warnung : leise ? Optik.leise : Optik.text
                    text: quelle.kaputt && quelle.menge === 0 ? Sprache.t("nicht erreichbar", "unreachable") : quelle.orchard ? (wurzel.a.orchardNeu ? Sprache.t("Neue Version", "New version") : (wurzel.a.stand?.orchard?.stand ?? "") === "" ? Sprache.t("Stand unbekannt", "version unknown") : Sprache.t("aktuell", "up to date")) : quelle.menge > 0 ? String(quelle.menge) : Sprache.t("aktuell", "up to date")
                    font.features: ({ tnum: 1 })
                }
                Symbol {
                    name: "expand_more"
                    color: Optik.leise
                    rotation: quelle.offen ? 180 : 0
                    opacity: quelle.menge > 0 || quelle.orchard ? 1 : 0
                    Behavior on rotation {
                        NumberAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                }
            }
        }
        // Pakete: nur so hoch wie nötig, höchstens acht Zeilen; mehr rollt.
        ListView {
            visible: quelle.offen && !quelle.orchard
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 14
            Layout.preferredHeight: visible ? Math.min(count, 8) * 26 : 0
            clip: true
            interactive: count > 8
            boundsBehavior: Flickable.StopAtBounds
            model: quelle.offen ? quelle.q.liste : []
            delegate: RowLayout {
                id: paket
                required property var modelData
                width: ListView.view.width
                height: 26
                spacing: 10
                Rectangle {
                    Layout.preferredWidth: 6
                    Layout.preferredHeight: 6
                    radius: 3
                    color: paket.modelData.wichtig ? Optik.warnung : Optik.linie
                }
                Schrift {
                    Layout.fillWidth: true
                    groesse: Optik.klein + 1
                    text: paket.modelData.name
                }
                Schrift {
                    Layout.maximumWidth: 260
                    groesse: Optik.klein
                    leise: true
                    text: (paket.modelData.alt !== "" ? paket.modelData.alt + "  →  " : "") + paket.modelData.neu
                    font.features: ({ tnum: 1 })
                }
                Schrift {
                    Layout.preferredWidth: 64
                    horizontalAlignment: Text.AlignRight
                    groesse: Optik.klein
                    leise: true
                    text: paket.modelData.groesse > 0 ? System.menge(paket.modelData.groesse) : ""
                }
            }
        }
        Schrift {
            visible: quelle.offen && quelle.orchard
            Layout.fillWidth: true
            Layout.leftMargin: 48
            Layout.rightMargin: 14
            wrapMode: Text.Wrap
            groesse: Optik.klein + 1
            leise: true
            text: wurzel.a.orchardNeu ? Sprache.t("Stand " + wurzel.a.stand.orchard.stand.slice(0, 7) + " → " + wurzel.a.stand.orchard.neu.slice(0, 7) + ". Deine Einstellungen bleiben; was ersetzt wird, wird vorher gesichert.", "Version " + wurzel.a.stand.orchard.stand.slice(0, 7) + " → " + wurzel.a.stand.orchard.neu.slice(0, 7) + ". Your settings stay; anything replaced is backed up first.") : (wurzel.a.stand?.orchard?.stand ?? "") === "" ? Sprache.t("Welcher Stand eingerichtet ist, weiß Orchard erst nach einer Einrichtung mit install.sh.", "Orchard only knows its version after being set up with install.sh.") : Sprache.t("Orchard ist auf dem neuesten Stand.", "Orchard is up to date.")
        }
        Knopf {
            visible: quelle.offen && quelle.menge > 0 && (quelle.q.id === "arch" || quelle.orchard)
            Layout.alignment: Qt.AlignRight
            Layout.rightMargin: 14
            Layout.topMargin: 6
            Layout.bottomMargin: 12
            enabled: !wurzel.a.laeuft
            symbol: "download"
            text: quelle.orchard ? Sprache.t("Nur Orchard aktualisieren", "Update Orchard only") : Sprache.t("Nur Arch-Pakete", "Arch packages only")
            onGedrueckt: wurzel.a.installiere(quelle.q.id)
        }
        Item {
            visible: quelle.offen && !(quelle.menge > 0 && (quelle.q.id === "arch" || quelle.orchard))
            Layout.preferredHeight: 10
        }
    }
}
