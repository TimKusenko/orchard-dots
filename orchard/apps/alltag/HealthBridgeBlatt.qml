import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Einrichtung von „A Health Bridge“ auf dem iPhone in drei Schritten: App laden, Zertifikat vertrauen, QR-Code scannen.
// Die QR-Bilder liegen nur im Laufzeitordner und werden beim Schließen gelöscht. Solange das Blatt offen ist, wird alle
// 3 Sekunden nachgesehen, ob die erste Lieferung angekommen ist.
Blatt {
    id: wurzel

    property var qr: null
    property var stand: ({})
    property bool zeigeToken: false
    property int startZuletzt: 0
    readonly property bool angekommen: (stand.zuletzt ?? 0) > startZuletzt && startZuletzt >= 0
    breite: 640
    titel: Sprache.t("Health Bridge einrichten", "Set up Health Bridge")

    function zeige() {
        qr = null;
        zeigeToken = false;
        startZuletzt = -1;
        auf();
        Alltag.tue("alltag", "hb_schalte", { an: true }, () => {
            Alltag.hole("alltag", "hb_qr", { mitToken: true }, o => wurzel.qr = o);
            Alltag.hole("alltag", "hb_status", {}, o => {
                wurzel.stand = o;
                wurzel.startZuletzt = o.zuletzt ?? 0;
            });
        });
    }
    // eigene Verbindung, damit ein onGeschlossen beim Einbau diese Aufräumarbeit nicht ersetzt
    Connections {
        target: wurzel
        function onGeschlossen() {
            Alltag.hole("alltag", "hb_qr", { weg: true }, () => {});
            wurzel.qr = null;
        }
    }
    Timer {
        interval: 3000
        repeat: true
        running: wurzel.offen && wurzel.startZuletzt >= 0 && !wurzel.angekommen
        onTriggered: Alltag.hole("alltag", "hb_status", {}, o => wurzel.stand = o)
    }

    component HbSchritt: RowLayout {
        id: schritt
        property int nr: 1
        property string kopf: ""
        property string text: ""
        default property alias inhalt: rechts.data
        width: parent ? parent.width : 0
        spacing: 14
        Rectangle {
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: 14
            color: Qt.alpha(Optik.akzent, 0.16)
            Schrift {
                anchors.centerIn: parent
                text: String(schritt.nr)
                color: Optik.akzent
                font.weight: Font.Bold
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: 4
            spacing: 4
            Schrift {
                Layout.fillWidth: true
                text: schritt.kopf
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
            }
            Schrift {
                Layout.fillWidth: true
                text: schritt.text
                leise: true
                groesse: Optik.klein + 1
                wrapMode: Text.Wrap
                visible: text !== ""
            }
        }
        ColumnLayout {
            id: rechts
            Layout.alignment: Qt.AlignTop
            spacing: 4
        }
    }
    component QrBild: Rectangle {
        property string pfad: ""
        property string ersatz: ""
        implicitWidth: 156
        implicitHeight: 156
        radius: 14
        color: "white"
        border.width: 1
        border.color: Optik.kartenLinie
        Image {
            anchors.fill: parent
            anchors.margins: 8
            visible: parent.pfad !== ""
            source: parent.pfad !== "" ? "file://" + parent.pfad : ""
            sourceSize: Qt.size(280, 280)
            cache: false
            smooth: false
            fillMode: Image.PreserveAspectFit
        }
        Schrift {
            anchors.fill: parent
            anchors.margins: 12
            visible: parent.pfad === ""
            text: parent.ersatz
            color: "#3a3a3c" // fest: steht immer auf der weißen QR-Fläche
            groesse: Optik.klein
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    Schrift {
        width: parent.width
        wrapMode: Text.Wrap
        text: Sprache.t("Rechner und iPhone müssen im selben WLAN sein. Die Daten gehen direkt vom iPhone hierher – verschlüsselt, mit Schlüssel, ohne fremde Server.", "Computer and iPhone must be on the same Wi-Fi. Data goes straight from the iPhone to here – encrypted, with a key, without third-party servers.")
        leise: true
        groesse: Optik.klein + 1
    }
    HbSchritt {
        nr: 1
        kopf: Sprache.t("„A Health Bridge“ aus dem App Store laden", "Get “A Health Bridge” from the App Store")
        text: Sprache.t("Kostenlos, von Yanjue Yan. In der App den Zugriff auf Health erlauben.", "Free, by Yanjue Yan. Allow access to Health in the app.")
    }
    HbSchritt {
        nr: 2
        kopf: Sprache.t("Dem Rechner vertrauen (einmalig)", "Trust this computer (once)")
        text: Sprache.t("Code mit der Kamera scannen und in Safari öffnen. Den Hinweis „Verbindung nicht privat“ mit „Details → Website besuchen“ bestätigen, dann „Zertifikat laden“. Danach: Einstellungen → Profil geladen → Installieren, und Einstellungen → Allgemein → Info → Zertifikatsvertrauenseinstellungen → „Orchard Alltag …“ einschalten.", "Scan the code with the camera and open it in Safari. Confirm “Connection not private” with “Details → visit website”, then “Download certificate”. Then: Settings → Profile Downloaded → Install, and Settings → General → About → Certificate Trust Settings → turn on “Orchard Alltag …”.") + (wurzel.qr ? "\n" + Sprache.t("Fingerabdruck: ", "Fingerprint: ") + wurzel.qr.fingerabdruck.slice(0, 23) + " …" : "")
        QrBild {
            pfad: wurzel.qr ? wurzel.qr.zertBild : ""
            ersatz: wurzel.qr ? wurzel.qr.zertAdresse : Sprache.t("Wird vorbereitet …", "Preparing …")
        }
    }
    HbSchritt {
        nr: 3
        kopf: Sprache.t("Health Bridge verbinden", "Connect Health Bridge")
        text: Sprache.t("In „A Health Bridge“: Zahnrad → „Scan QR Code“. Ohne Kamera: Collector Host und Auth Token von Hand eintragen.", "In “A Health Bridge”: gear icon → “Scan QR Code”. Without camera: enter Collector Host and Auth Token by hand.")
        QrBild {
            pfad: wurzel.qr ? wurzel.qr.appBild : ""
            ersatz: Sprache.t("Für den QR-Code fehlt das Paket qrencode – Werte unten von Hand eintragen.", "The qrencode package is missing for the QR code – enter the values below by hand.")
        }
    }
    GridLayout {
        visible: wurzel.qr !== null
        width: parent.width
        columns: 3
        columnSpacing: 10
        rowSpacing: 4
        Schrift {
            text: Sprache.t("Collector Host", "Collector Host") // so heißt das Feld in der App
            leise: true
            groesse: Optik.klein
        }
        Schrift {
            Layout.fillWidth: true
            text: wurzel.qr ? wurzel.qr.host : ""
            font.family: "monospace"
        }
        Item {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 1
        }
        Schrift {
            text: Sprache.t("Auth Token", "Auth Token")
            leise: true
            groesse: Optik.klein
        }
        Schrift {
            Layout.fillWidth: true
            text: wurzel.qr ? (wurzel.zeigeToken ? wurzel.qr.token : "••••••••••••") : ""
            font.family: "monospace"
            elide: Text.ElideMiddle
        }
        Knopf {
            flach: true
            symbol: wurzel.zeigeToken ? "visibility_off" : "visibility"
            onGedrueckt: wurzel.zeigeToken = !wurzel.zeigeToken
            Accessible.name: Sprache.t("Schlüssel zeigen", "Show key")
        }
    }
    Rectangle {
        width: parent.width
        height: 44
        radius: 12
        color: wurzel.angekommen ? Qt.alpha(Optik.gut, 0.14) : Optik.erhoben
        Row {
            anchors.centerIn: parent
            spacing: 8
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: wurzel.angekommen ? "check_circle" : "hourglass_top"
                groesse: 18
                color: wurzel.angekommen ? Optik.gut : Optik.leise
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: wurzel.angekommen ? Sprache.t("Daten sind angekommen – fertig!", "Data has arrived – done!") : Sprache.t("Warte auf die erste Lieferung … (in der App „Sync“ tippen)", "Waiting for the first delivery … (tap “Sync” in the app)")
                color: wurzel.angekommen ? Optik.gut : Optik.leise
            }
        }
    }
    knoepfe: [
        Knopf {
            text: wurzel.angekommen ? Sprache.t("Fertig", "Done") : Sprache.t("Schließen", "Close")
            aktiv: true
            onGedrueckt: wurzel.zu()
        }
    ]
}
