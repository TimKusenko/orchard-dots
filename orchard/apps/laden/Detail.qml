import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "katalog.js" as K

// Ein Programm im Einzelnen: Symbol, Name, Kurzbeschreibung, großer Laden-Knopf mit Fortschritt,
// Abzeichen (Quelle, Sterne bzw. AUR-Stimmen, Größe, Version), „Läuft bei dir?“ mit Ampel und Begründung,
// Bildschirmfotos zum Durchblättern und ein Steckbrief.
// Entfernen fragt erst hier nach und läuft dann sichtbar im Terminal; dort fragt pacman noch einmal (nie --noconfirm).
Item {
    id: wurzel

    property var e: null // Eintrag aus Liste oder Karten
    property var d: null // Antwort von „details"
    required property var laden // Laden.qml
    signal zurueck

    readonly property bool da: d ? d.da : e ? e.da === true : false
    readonly property bool aurOhneHelfer: e !== null && e.quelle === "aur" && laden.aur === ""
    readonly property bool flatpakFehlt: e !== null && e.quelle === "flatpak" && d !== null && d.flatpakFehlt === true
    readonly property var lb: d?.laeuft ?? null // „Läuft bei dir?“ aus den Details
    readonly property color ampelFarbe: Optik[K.ampelFarbe(lb?.ampel ?? 0)]
    readonly property var zeige: e ? Object.assign({}, e, { da: da }) : null
    readonly property var bilder: (d?.bilder ?? []).filter(b => /^https:\/\//.test(b))
    property int bildNr: 0
    onDChanged: bildNr = 0
    function sterne(n) {
        const voll = Math.round(n);
        return "★".repeat(voll) + "☆".repeat(5 - voll);
    }

    Knopf {
        id: zurueckKnopf
        x: Rahmen.rand - 8
        y: 4
        flach: true
        symbol: "arrow_back"
        text: Sprache.t("Zurück", "Back")
        onGedrueckt: wurzel.zurueck()
    }
    Flickable {
        anchors {
            top: zurueckKnopf.bottom
            topMargin: 10
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        clip: true
        contentHeight: inhalt.height + 30
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: inhalt
            x: Math.max(Rahmen.rand, (parent.width - 760) / 2)
            width: Math.min(760, parent.width - 2 * Rahmen.rand)
            spacing: 18

            // Kopf
            Item {
                width: parent.width
                height: 96
                Symbolbild {
                    anchors.verticalCenter: parent.verticalCenter
                    e: wurzel.e && wurzel.d?.bilddatei ? Object.assign({}, wurzel.e, { bilddatei: wurzel.d.bilddatei }) : wurzel.e
                    mass: 88
                }
                Column {
                    x: 108
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - knopf.width - 16
                    spacing: 4
                    Schrift {
                        width: parent.width
                        text: wurzel.d && wurzel.d.name && wurzel.d.name !== wurzel.d.paket ? wurzel.d.name : wurzel.e ? wurzel.e.name : ""
                        groesse: Optik.gross + 10
                        font.weight: Font.Bold
                    }
                    Schrift {
                        width: parent.width
                        text: !wurzel.e ? "" : wurzel.laden.beschreibung(wurzel.e) || (!wurzel.d ? Sprache.t("Wird nachgesehen …", "Looking it up …") : wurzel.d.text)
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        maximumLineCount: 3
                        leise: true
                    }
                }
                Holknopf {
                    id: knopf
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    gross: true
                    da: wurzel.da
                    prozent: wurzel.e && wurzel.laden.holt === wurzel.e.paket ? wurzel.laden.prozent : -1
                    wartet: wurzel.e !== null && wurzel.laden.wartet === wurzel.e.paket
                    gesperrt: wurzel.laden.beschaeftigt || wurzel.d === null || !wurzel.d.gibt || wurzel.aurOhneHelfer || wurzel.flatpakFehlt
                    oeffnenGeht: wurzel.da && wurzel.e !== null && wurzel.laden.kannOeffnen(wurzel.e)
                    onLaden: wurzel.laden.hole(wurzel.e)
                    onOeffnen: wurzel.laden.programmOeffnen(wurzel.e)
                }
            }

            // Abzeichen wie im Laden: Quelle, Größe, Version
            Row {
                visible: wurzel.d !== null
                spacing: 8
                Repeater {
                    model: !wurzel.d || !wurzel.e ? [] : [
                        [wurzel.e.quelle === "aur" ? "group" : wurzel.e.quelle === "flatpak" ? "deployed_code" : "verified", wurzel.d.abzeichen ?? ""],
                        ["star", wurzel.d.bewertung ? wurzel.d.bewertung.schnitt.toLocaleString(Sprache.gebiet, "f", 1) + "  ·  " + (wurzel.d.bewertung.anzahl === 1 ? Sprache.t("1 Bewertung", "1 rating") : Sprache.t("%1 Bewertungen", "%1 ratings").arg(wurzel.d.bewertung.anzahl)) : ""],
                        ["circle", wurzel.lb ? wurzel.lb.satz : ""],
                        ["thumb_up", wurzel.d.stimmen !== undefined && wurzel.d.stimmen !== null ? (wurzel.d.stimmen === 1 ? Sprache.t("1 Stimme", "1 vote") : Sprache.t("%1 Stimmen", "%1 votes").arg(wurzel.d.stimmen)) : ""],
                        ["schedule", wurzel.d.veraltet === true ? Sprache.t("Als veraltet gemeldet", "Flagged out of date") : ""],
                        ["hard_drive", wurzel.d.groesse ?? ""],
                        ["tag", wurzel.d.version ?? ""]
                    ].filter(z => z[1] !== "")
                    Rectangle {
                        required property var modelData
                        width: reihe.implicitWidth + 22
                        height: 30
                        radius: 15
                        color: Optik.beruehrt
                        Row {
                            id: reihe
                            anchors.centerIn: parent
                            spacing: 6
                            Symbol {
                                anchors.verticalCenter: parent.verticalCenter
                                name: modelData[0]
                                groesse: modelData[0] === "circle" ? 11 : 15
                                voll: modelData[0] === "circle"
                                color: modelData[0] === "circle" ? wurzel.ampelFarbe : Optik.leise
                            }
                            Schrift {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData[1]
                                groesse: Optik.klein + 1
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }

            // Läuft bei dir? Ampel, ein Satz und die Gründe – geschätzt aus Arbeitsspeicher, Grafik, Kernen, Platz und Wayland
            Rectangle {
                visible: wurzel.lb !== null
                width: parent.width
                height: lbInhalt.implicitHeight + 32
                radius: Optik.kartenRundung + 4
                color: Qt.alpha(wurzel.ampelFarbe, Optik.dunkel ? 0.10 : 0.07)
                border.width: 1
                border.color: Qt.alpha(wurzel.ampelFarbe, 0.35)
                Row {
                    id: lbInhalt
                    x: 18
                    y: 16
                    width: parent.width - 36
                    spacing: 16
                    // Ampel: drei Lichter, das passende leuchtet
                    Rectangle {
                        width: 30
                        height: 78
                        radius: 15
                        color: Optik.dunkel ? Qt.rgba(0, 0, 0, 0.35) : Qt.rgba(0, 0, 0, 0.07)
                        Column {
                            anchors.centerIn: parent
                            spacing: 5
                            Repeater {
                                model: [2, 1, 0]
                                Rectangle {
                                    required property int modelData
                                    readonly property bool an: (wurzel.lb?.ampel ?? -1) === modelData
                                    width: 18
                                    height: 18
                                    radius: 9
                                    color: an ? Optik[K.ampelFarbe(modelData)] : Qt.alpha(Optik[K.ampelFarbe(modelData)], 0.18)
                                }
                            }
                        }
                    }
                    Column {
                        width: parent.width - 46
                        spacing: 8
                        Schrift {
                            width: parent.width
                            text: Sprache.t("Läuft bei dir?", "Runs on your laptop?")
                            leise: true
                            groesse: Optik.klein
                            font.weight: Font.DemiBold
                        }
                        Schrift {
                            width: parent.width
                            text: wurzel.lb?.satz ?? ""
                            groesse: Optik.gross + 3
                            font.weight: Font.Bold
                            color: wurzel.ampelFarbe
                        }
                        Repeater {
                            model: wurzel.lb?.punkte ?? []
                            Row {
                                required property var modelData
                                width: parent.width
                                spacing: 8
                                Symbol {
                                    name: ["check_circle", "error", "cancel", "info"][parent.modelData.stufe] ?? "info"
                                    groesse: 17
                                    voll: parent.modelData.stufe < 3
                                    color: parent.modelData.stufe === 3 ? Optik.leise : Optik[K.ampelFarbe(parent.modelData.stufe)]
                                }
                                Schrift {
                                    width: parent.width - 25
                                    text: parent.modelData.text
                                    wrapMode: Text.Wrap
                                    elide: Text.ElideNone
                                    leise: parent.modelData.stufe === 3
                                }
                            }
                        }
                        Schrift {
                            width: parent.width
                            topPadding: 2
                            text: (wurzel.laden.geraet !== "" ? Sprache.t("Dein Laptop: ", "Your laptop: ") + wurzel.laden.geraet + ". " : "") + Sprache.t("Eine Schätzung aus den Angaben des Programms und deinem Rechner – kein Versprechen.", "An estimate from the program's details and your computer – not a promise.")
                            leise: true
                            groesse: Optik.klein - 1
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                    }
                }
            }
            // Flathub-Programm, aber Flatpak fehlt: erst Flatpak holen (Arch-Paket, eine Passwortfrage)
            Rectangle {
                visible: wurzel.flatpakFehlt
                width: parent.width
                height: 64
                radius: Optik.kartenRundung
                color: Optik.erhoben
                border.width: 1
                border.color: Optik.kartenLinie
                Symbol {
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    name: "deployed_code"
                    groesse: 24
                    color: Optik.akzent
                }
                Schrift {
                    x: 54
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - fpKnopf.width - 30
                    text: Sprache.t("Dieses Programm kommt von Flathub. Dafür braucht es einmal Flatpak.", "This program comes from Flathub. It needs Flatpak once.")
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Knopf {
                    id: fpKnopf
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    symbol: "download"
                    text: Sprache.t("Flatpak holen", "Get Flatpak")
                    enabled: !wurzel.laden.beschaeftigt
                    onGedrueckt: wurzel.laden.hole({ quelle: "repo", paket: "flatpak", name: "Flatpak", id: "flatpak" })
                }
            }

            // Bildschirmfotos aus den AppStream-Daten: erst beim Öffnen der Seite geladen, weich eingeblendet,
            // mehrere zum Durchblättern (Pfeile oder Punkte darunter)
            Rectangle {
                visible: wurzel.bilder.length > 0 && foto.status !== Image.Error
                width: parent.width
                height: Math.min(360, width * 0.56)
                radius: Optik.kartenRundung + 4
                color: Optik.beruehrt
                clip: true
                Image {
                    id: foto
                    anchors.fill: parent
                    anchors.margins: 1
                    source: wurzel.bilder[Math.min(wurzel.bildNr, wurzel.bilder.length - 1)] ?? ""
                    sourceSize.width: 1000
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: true
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                }
                Symbol {
                    anchors.centerIn: parent
                    visible: foto.status === Image.Loading
                    name: "image"
                    groesse: 32
                    color: Optik.leise
                }
                Repeater {
                    model: wurzel.bilder.length > 1 ? [[-1, "chevron_left"], [1, "chevron_right"]] : []
                    Knopf {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        x: modelData[0] < 0 ? 10 : parent.width - width - 10
                        width: 36
                        height: 36
                        radius: 18
                        symbol: modelData[1]
                        Accessible.name: modelData[0] < 0 ? Sprache.t("Voriges Bild", "Previous picture") : Sprache.t("Nächstes Bild", "Next picture")
                        onGedrueckt: wurzel.bildNr = (wurzel.bildNr + modelData[0] + wurzel.bilder.length) % wurzel.bilder.length
                    }
                }
            }
            Row {
                visible: wurzel.bilder.length > 1
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                Repeater {
                    model: wurzel.bilder.length
                    Rectangle {
                        required property int index
                        width: index === wurzel.bildNr ? 18 : 8
                        height: 8
                        radius: 4
                        color: index === wurzel.bildNr ? Optik.akzent : Optik.linie
                        Behavior on width {
                            enabled: Bewegung.an
                            NumberAnimation {
                                duration: Bewegung.effekt
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wurzel.bildNr = parent.index
                        }
                    }
                }
            }
            // Sterne im Einzelnen: wie viele Leute wie viele Sterne gaben
            Row {
                visible: (wurzel.d?.bewertung?.anzahl ?? 0) > 0
                spacing: 18
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Schrift {
                        text: wurzel.d?.bewertung ? wurzel.d.bewertung.schnitt.toLocaleString(Sprache.gebiet, "f", 1) : ""
                        groesse: Optik.gross + 14
                        font.weight: Font.Bold
                    }
                    Schrift {
                        text: wurzel.sterne(wurzel.d?.bewertung?.schnitt ?? 0)
                        color: Optik.vorsicht
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Repeater {
                        model: 5
                        Row {
                            required property int index
                            readonly property int zahl: wurzel.d?.bewertung?.verteilung?.[4 - index] ?? 0
                            spacing: 8
                            Schrift {
                                width: 12
                                text: 5 - parent.index
                                leise: true
                                groesse: Optik.klein
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 180
                                height: 6
                                radius: 3
                                color: Optik.beruehrt
                                Rectangle {
                                    width: parent.width * (parent.parent.zahl / Math.max(1, wurzel.d?.bewertung?.anzahl ?? 1))
                                    height: parent.height
                                    radius: 3
                                    color: Optik.vorsicht
                                }
                            }
                        }
                    }
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 220
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    text: Sprache.t("Bewertungen aus der offenen Bewertungs-Datenbank (odrs.gnome.org).", "Ratings from the open ratings database (odrs.gnome.org).")
                    leise: true
                    groesse: Optik.klein
                }
            }
            // Längere Beschreibung
            Schrift {
                visible: (wurzel.d?.lang ?? "") !== ""
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                lineHeight: 1.25
                text: wurzel.d?.lang ?? ""
            }

            // Hinweise
            Rectangle {
                visible: wurzel.e !== null && wurzel.e.quelle === "aur"
                width: parent.width
                height: aurText.implicitHeight + 28
                radius: Optik.kartenRundung
                color: Qt.alpha(Optik.warnung, 0.1)
                border.width: 1
                border.color: Qt.alpha(Optik.warnung, 0.35)
                Row {
                    x: 14
                    y: 14
                    spacing: 10
                    Symbol {
                        name: "warning"
                        color: Optik.warnung
                        groesse: 20
                    }
                    Schrift {
                        id: aurText
                        width: inhalt.width - 60
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        text: wurzel.laden.aur === "" ? Sprache.t("Dieses Programm kommt aus dem AUR. Dafür braucht es yay oder paru – beides ist nicht installiert.", "This program comes from the AUR. That needs yay or paru – neither is installed.") : Sprache.t("Aus dem AUR: Pakete von Freiwilligen, ungeprüft. Installiert wird im Terminal; %1 zeigt dort das Bauskript – erst lesen, dann zustimmen.", "From the AUR: packages by volunteers, unreviewed. It installs in the terminal; %1 shows the build script there – read it before agreeing.").arg(wurzel.laden.aur)
                    }
                }
            }
            Schrift {
                visible: wurzel.d !== null && wurzel.d.schutz === true && wurzel.da
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: wurzel.d && wurzel.d.ohneListe ? Sprache.t("Die Paketliste von Orchard ist nicht zu finden – solange wird hier nichts entfernt.", "Orchard's package list cannot be found – until then nothing is removed here.") : Sprache.t("Orchard braucht dieses Paket selbst, deshalb lässt es sich hier nicht entfernen.", "Orchard needs this package itself, so it cannot be removed here.")
                leise: true
            }
            Schrift {
                visible: wurzel.d !== null && !wurzel.d.gibt && !wurzel.da && !wurzel.aurOhneHelfer && !wurzel.flatpakFehlt
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: Sprache.t("Dieses Paket ist in den eingerichteten Quellen nicht zu finden.", "This package cannot be found in the configured sources.")
                leise: true
            }

            // Steckbrief
            Karte {
                width: parent.width
                height: tabelle.height + 24
                visible: wurzel.d !== null
                Column {
                    id: tabelle
                    x: 18
                    y: 12
                    width: parent.width - 36
                    Repeater {
                        model: !wurzel.d ? [] : [
                            [Sprache.t("Paket", "Package"), wurzel.d.paket],
                            [Sprache.t("Quelle", "Source"), wurzel.d.herkunft === "local" ? Sprache.t("Nur lokal installiert", "Installed locally only") : (wurzel.d.abzeichen ?? "") + (wurzel.d.herkunft && wurzel.d.herkunft !== wurzel.d.abzeichen ? " · " + wurzel.d.herkunft : "")],
                            [Sprache.t("Version", "Version"), wurzel.d.version],
                            [Sprache.t("Größe installiert", "Installed size"), wurzel.d.groesse],
                            [Sprache.t("Download", "Download"), wurzel.d.laden ?? ""],
                            [Sprache.t("Webseite", "Website"), wurzel.d.url],
                            [Sprache.t("Lizenz", "License"), wurzel.d.lizenz ?? ""],
                            [Sprache.t("Betreut von", "Maintained by"), wurzel.d.betreuer ?? ""],
                            [Sprache.t("Auch erhältlich", "Also available"), wurzel.e && wurzel.e.fp ? "Flathub · " + wurzel.e.fp : ""],
                            [Sprache.t("Status", "Status"), wurzel.da ? Sprache.t("Installiert", "Installed") : Sprache.t("Nicht installiert", "Not installed")]
                        ].filter(z => z[1])
                        Item {
                            required property var modelData
                            required property int index
                            width: tabelle.width
                            height: 40
                            Rectangle {
                                visible: parent.index > 0
                                width: parent.width
                                height: 1
                                color: Optik.linie
                            }
                            Schrift {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 170
                                text: parent.modelData[0]
                                leise: true
                            }
                            Schrift {
                                x: 180
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 180
                                text: parent.modelData[1]
                                color: /^https?:\/\//.test(text) ? Optik.akzent : Optik.text
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: /^https?:\/\//.test(parent.text)
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Qt.openUrlExternally(parent.text)
                                }
                            }
                        }
                    }
                }
            }

            // Entfernen: bewusst unten, leise, und immer mit Rückfrage im Terminal
            Knopf {
                visible: wurzel.da && wurzel.d !== null && !wurzel.d.schutz
                enabled: !wurzel.laden.beschaeftigt
                flach: true
                farbe: "transparent"
                symbol: "delete"
                text: Sprache.t("Entfernen …", "Remove …")
                onGedrueckt: wurzel.laden.entferne(wurzel.e)
            }
        }
    }
}
