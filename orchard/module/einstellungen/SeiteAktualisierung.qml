import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Seite „Updates": Zustand mit einem großen Knopf, beim Lauf Fortschritt und Protokoll, Meldungen,
// Pakete nach Quelle zum Aufklappen, Reste der alten Oberfläche, darunter Eckdaten.
Item {
    id: wurzel

    readonly property var a: Aktualisierung
    readonly property int n: a.anzahl
    readonly property bool da: a.stand !== null
    readonly property var m: a.meldung
    property string auf: "" // aufgeklappte Quelle
    function zahl(k, de, en) {
        return k === 1 ? "1 " + Sprache.t(de, en) : k + " " + Sprache.t(de + "s", en + "s");
    }
    function summe(liste) {
        return liste.reduce((s, p) => s + (p.groesse ?? 0), 0);
    }
    // Ein Lauf nur mit AUR-Paketen braucht kein Passwort, aber das Terminal.
    readonly property bool nurAur: n > 0 && n === a.aur.length

    implicitHeight: spalte.implicitHeight
    Component.onCompleted: a.auffrischen()
    Component.onDestruction: a.protokollAn = false

    ColumnLayout {
        id: spalte
        width: parent.width
        spacing: 14

        // --- Zustand und der eine Knopf ---
        Karte {
            Layout.fillWidth: true
            Layout.preferredHeight: kopf.implicitHeight + 36
            ColumnLayout {
                id: kopf
                x: 18
                y: 18
                width: parent.width - 36
                spacing: 14
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14
                    Rectangle {
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 56
                        radius: 28
                        color: wurzel.n > 0 || wurzel.a.laeuft ? Optik.akzent : Optik.beruehrt
                        Symbol {
                            id: kreisBild
                            anchors.centerIn: parent
                            name: wurzel.a.laeuft || wurzel.a.sucht ? "progress_activity" : wurzel.n > 0 ? "download" : wurzel.da && wurzel.a.fehler.length === 0 ? "check" : "update"
                            groesse: 28
                            voll: true
                            color: wurzel.n > 0 || wurzel.a.laeuft ? Optik.aufAkzent : wurzel.da && wurzel.a.fehler.length === 0 ? Optik.gut : Optik.text
                            RotationAnimation on rotation {
                                running: (wurzel.a.sucht || wurzel.a.laeuft) && Bewegung.an && wurzel.visible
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
                            elide: Text.ElideRight
                            text: wurzel.a.laeuft ? Sprache.t("Wird aktualisiert …", "Updating …") : wurzel.n > 0 ? Sprache.t(wurzel.n === 1 ? "1 Update verfügbar" : wurzel.n + " Updates verfügbar", wurzel.n === 1 ? "1 update available" : wurzel.n + " updates available") : !wurzel.da ? Sprache.t("Noch nicht gesucht", "Not checked yet") : wurzel.a.fehler.length > 0 ? Sprache.t("Suche unvollständig", "Check incomplete") : Sprache.t("Alles ist aktuell", "Everything is up to date")
                            groesse: 24
                            font.weight: Font.Bold
                        }
                        Schrift {
                            Layout.fillWidth: true
                            leise: true
                            wrapMode: Text.Wrap
                            text: wurzel.a.laeuft ? Sprache.t("Du kannst weiterarbeiten. Orchard sagt Bescheid, wenn es fertig ist.", "You can keep working. Orchard lets you know when it is done.") : wurzel.a.sucht ? Sprache.t("Sucht gerade …", "Checking …") : !wurzel.da ? Sprache.t("Orchard sieht gleich nach.", "Orchard checks in a moment.") : (wurzel.n > 0 && wurzel.a.laden > 0 ? System.menge(wurzel.a.laden) + Sprache.t(" zu laden · ", " to download · ") : "") + Sprache.t("Zuletzt gesucht ", "Last checked ") + wurzel.a.wann(wurzel.a.stand.zeit)
                        }
                    }
                    Knopf {
                        visible: !wurzel.a.laeuft
                        flach: true
                        symbol: "refresh"
                        text: wurzel.width < 560 ? "" : Sprache.t("Suchen", "Check")
                        enabled: !wurzel.a.sucht
                        onGedrueckt: wurzel.a.suche()
                    }
                }
                // Der eine Knopf
                Knopf {
                    visible: !wurzel.a.laeuft && wurzel.n > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    aktiv: true
                    symbol: wurzel.nurAur ? "terminal" : "download"
                    symbolGroesse: 20
                    text: wurzel.nurAur ? Sprache.t("Im Terminal aktualisieren", "Update in the terminal") : Sprache.t("Jetzt aktualisieren", "Update now")
                    onGedrueckt: wurzel.nurAur ? wurzel.a.installiere("aur") : wurzel.a.starte(false)
                }
                Schrift {
                    visible: !wurzel.a.laeuft && wurzel.n > 0 && !wurzel.nurAur
                    Layout.fillWidth: true
                    Layout.topMargin: -6
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    leise: true
                    groesse: Optik.klein
                    text: Sprache.t("Einmal das Passwort, der Rest läuft von selbst.", "Your password once, the rest runs by itself.")
                }

                // Fortschritt
                ColumnLayout {
                    id: fortschritt
                    visible: wurzel.a.laeuft
                    Layout.fillWidth: true
                    spacing: 8
                    readonly property var jetzt: wurzel.a.schritte.find(s => s.id === wurzel.a.schritt) ?? null
                    RowLayout {
                        Layout.fillWidth: true
                        Schrift {
                            Layout.fillWidth: true
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            text: wurzel.a.schritt === "suche" || wurzel.a.schritte.length === 0 ? Sprache.t("Prüfen, ob alles bereit ist …", "Checking that everything is ready …") : fortschritt.jetzt ? Sprache.t(fortschritt.jetzt.de, fortschritt.jetzt.en) + (wurzel.a.schritt === "arch" && wurzel.a.prozent === 0 ? Sprache.t(" · wartet auf dein Passwort", " · waiting for your password") : "") : ""
                        }
                        Schrift {
                            visible: wurzel.a.prozent > 0
                            leise: true
                            font.features: ({ tnum: 1 })
                            text: wurzel.a.prozent + " %"
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 6
                        radius: 3
                        color: Optik.beruehrt
                        Rectangle {
                            width: parent.width * Math.max(0.02, wurzel.a.prozent / 100)
                            height: parent.height
                            radius: 3
                            color: Optik.akzent
                            Behavior on width {
                                NumberAnimation {
                                    duration: Bewegung.effekt * 2
                                }
                            }
                        }
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 14
                        Repeater {
                            model: wurzel.a.schritte
                            Row {
                                id: chip
                                required property var modelData
                                spacing: 5
                                Symbol {
                                    anchors.verticalCenter: parent.verticalCenter
                                    groesse: 16
                                    voll: true
                                    name: ({ fertig: "check_circle", fehler: "error", laeuft: "pending", selbst: "terminal" })[chip.modelData.zustand] ?? "radio_button_unchecked"
                                    color: chip.modelData.zustand === "fertig" ? Optik.gut : chip.modelData.zustand === "fehler" ? Optik.warnung : chip.modelData.zustand === "laeuft" ? Optik.akzent : Optik.leise
                                }
                                Schrift {
                                    anchors.verticalCenter: parent.verticalCenter
                                    groesse: Optik.klein
                                    leise: chip.modelData.zustand !== "laeuft"
                                    text: Sprache.t(chip.modelData.de, chip.modelData.en)
                                }
                            }
                        }
                    }
                }

                // Protokoll zum Aufklappen
                Knopf {
                    visible: wurzel.a.laeuft || wurzel.a.lauf !== "" && wurzel.a.schritte.length > 0
                    flach: true
                    Layout.preferredHeight: 28
                    symbol: wurzel.a.protokollAn ? "expand_less" : "subject"
                    text: wurzel.a.protokollAn ? Sprache.t("Protokoll ausblenden", "Hide log") : Sprache.t("Protokoll zeigen", "Show log")
                    onGedrueckt: wurzel.a.protokollAn = !wurzel.a.protokollAn
                }
                Rectangle {
                    visible: wurzel.a.protokollAn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 200
                    radius: Math.max(6, Optik.kartenRundung - 8)
                    color: Optik.dunkel ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(0, 0, 0, 0.05)
                    Flickable {
                        id: blatt
                        anchors.fill: parent
                        anchors.margins: 10
                        clip: true
                        contentHeight: protokollText.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        onContentHeightChanged: contentY = Math.max(0, contentHeight - height)
                        Text {
                            id: protokollText
                            width: blatt.width
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                            font.family: Optik.schriftFest
                            font.pixelSize: Optik.klein
                            color: Optik.leise
                            text: wurzel.a.protokoll !== "" ? wurzel.a.protokoll : Sprache.t("Noch nichts.", "Nothing yet.")
                        }
                    }
                }
            }
        }

        // --- Meldung des letzten Laufs: Was angehalten hat und was jetzt hilft ---
        Karte {
            visible: wurzel.m !== null && !wurzel.a.laeuft
            Layout.fillWidth: true
            Layout.preferredHeight: meldungInhalt.implicitHeight + 32
            ColumnLayout {
                id: meldungInhalt
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Symbol {
                        Layout.alignment: Qt.AlignTop
                        name: wurzel.m?.art === "nachricht" ? "campaign" : wurzel.m?.art === "abgebrochen" ? "info" : "warning"
                        voll: true
                        groesse: 22
                        color: wurzel.m?.art === "abgebrochen" ? Optik.akzent : Optik.warnung
                    }
                    Schrift {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        text: wurzel.m ? Sprache.t(wurzel.m.de, wurzel.m.en) : ""
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    Layout.leftMargin: 34
                    spacing: 8
                    Knopf {
                        visible: wurzel.m?.adresse !== undefined
                        symbol: "open_in_new"
                        text: Sprache.t("Nachricht lesen", "Read the news")
                        onGedrueckt: Quickshell.execDetached(["xdg-open", wurzel.m.adresse])
                    }
                    Knopf {
                        visible: wurzel.m?.art === "nachricht"
                        aktiv: true
                        symbol: "done"
                        text: Sprache.t("Erledigt, weiter", "Done, continue")
                        onGedrueckt: wurzel.a.erledigt(wurzel.m.adresse)
                    }
                    Knopf {
                        visible: wurzel.m?.art === "warnung"
                        symbol: "download"
                        text: Sprache.t("Trotzdem aktualisieren", "Update anyway")
                        onGedrueckt: wurzel.a.starte(true)
                    }
                    Knopf {
                        visible: wurzel.m?.art === "konflikt" || wurzel.m?.art === "fehler"
                        symbol: "terminal"
                        text: Sprache.t("Im Terminal lösen", "Solve in the terminal")
                        onGedrueckt: wurzel.a.installiere("arch")
                    }
                    Knopf {
                        visible: ["abgebrochen", "netz", "passwort", "sperre", "orchard"].indexOf(wurzel.m?.art ?? "") >= 0 && wurzel.n > 0
                        symbol: "refresh"
                        text: Sprache.t("Noch einmal", "Try again")
                        onGedrueckt: wurzel.a.starte(false)
                    }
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
                if (a.lauf === "fehler" && !a.laeuft && a.meldung === null)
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
                        { id: "arch", s: "deployed_code", de: "Arch-Pakete", en: "Arch packages", liste: wurzel.a.arch, da: wurzel.a.stand?.arch?.da ?? false, groesse: wurzel.a.laden },
                        { id: "aur", s: "group", de: "AUR", en: "AUR", liste: wurzel.a.aur, da: wurzel.a.stand?.aur?.da ?? false, groesse: 0 },
                        { id: "flatpak", s: "inventory_2", de: "Flatpak", en: "Flatpak", liste: wurzel.a.flatpak, da: wurzel.a.stand?.flatpak?.da ?? false, groesse: wurzel.summe(wurzel.a.flatpak) },
                        { id: "orchard", s: "potted_plant", de: "Orchard", en: "Orchard", liste: [], da: true, groesse: 0 }
                    ].filter(q => q.da)
                    Quelle {}
                }
            }
        }

        // --- Reste der alten Oberfläche (von orchard-altlasten; fehlt es, bleibt der Abschnitt weg) ---
        Karte {
            visible: wurzel.a.altlasten !== null
            Layout.fillWidth: true
            Layout.preferredHeight: 72
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 14
                spacing: 12
                Symbol {
                    name: "cleaning_services"
                    color: Optik.akzent
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Schrift {
                        Layout.fillWidth: true
                        font.weight: Font.DemiBold
                        text: Sprache.t("Reste der alten Oberfläche", "Leftovers of the old interface") + " (" + (wurzel.a.altlasten?.anzahl ?? 0) + ")"
                    }
                    Schrift {
                        Layout.fillWidth: true
                        leise: true
                        groesse: Optik.klein
                        elide: Text.ElideRight
                        text: Sprache.t("Pakete und Dateien, die Orchard nicht mehr braucht. Vor dem Entfernen siehst du jedes einzeln.", "Packages and files Orchard no longer needs. You see each one before removing.")
                    }
                }
                Knopf {
                    symbol: "delete_sweep"
                    text: Sprache.t("Entfernen …", "Remove …")
                    enabled: !wurzel.a.laeuft
                    onGedrueckt: wurzel.a.altlastenEntfernen()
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
                    text: quelle.kaputt && quelle.menge === 0 ? Sprache.t("nicht erreichbar", "unreachable") : quelle.orchard ? (wurzel.a.orchardNeu ? Sprache.t("Neue Version", "New version") : (wurzel.a.stand?.orchard?.stand ?? "") === "" ? Sprache.t("Stand unbekannt", "version unknown") : Sprache.t("aktuell", "up to date")) : quelle.menge > 0 ? quelle.menge + (quelle.q.groesse > 0 ? " · " + System.menge(quelle.q.groesse) : "") : Sprache.t("aktuell", "up to date")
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
        Schrift {
            visible: quelle.offen && quelle.q.id === "aur"
            Layout.fillWidth: true
            Layout.leftMargin: 48
            Layout.rightMargin: 14
            Layout.topMargin: 6
            wrapMode: Text.Wrap
            groesse: Optik.klein + 1
            leise: true
            text: Sprache.t("AUR-Pakete werden aus fremdem Quelltext gebaut. Darum laufen sie nicht von selbst mit, sondern im Terminal, wo du jeden Schritt siehst.", "AUR packages are built from other people's source code. So they do not run by themselves but in the terminal, where you see every step.")
        }
        Knopf {
            visible: quelle.offen && quelle.q.id === "aur"
            Layout.alignment: Qt.AlignRight
            Layout.rightMargin: 14
            Layout.topMargin: 6
            Layout.bottomMargin: 12
            enabled: !wurzel.a.laeuft
            symbol: "terminal"
            text: Sprache.t("Im Terminal aktualisieren", "Update in the terminal")
            onGedrueckt: wurzel.a.installiere("aur")
        }
        Item {
            visible: quelle.offen && quelle.q.id !== "aur"
            Layout.preferredHeight: 10
        }
    }
}
