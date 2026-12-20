import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Alle eingetragenen Geräte auf einen Blick.
Item {
    id: wurzel

    readonly property int schlecht: Infra.geraete.filter(g => g.bereit === false || (g.warnungen ?? []).length > 0).length
    function zeige(id) {
        if (Infra.geraete.some(g => g.id === id))
            einzelheiten.oeffne(id);
    }

    Kopf {
        id: kopf
        x: 24
        y: 18
        width: parent.width - 48
        titel: Sprache.t("Geräte", "Devices")
        zusatz: Infra.prueft ? Sprache.t("Wird geprüft …", "Checking …") : Infra.eingerichtet.length === 0 ? "" : (wurzel.schlecht === 0 ? Sprache.t("Alles in Ordnung", "All good") : wurzel.schlecht + Sprache.t(wurzel.schlecht === 1 ? " Gerät braucht Aufmerksamkeit" : " Geräte brauchen Aufmerksamkeit", wurzel.schlecht === 1 ? " device needs attention" : " devices need attention")) + Sprache.t(" · geprüft ", " · checked ") + Infra.vor(Infra.zeit)
        Knopf {
            visible: Infra.eingerichtet.length > 0
            enabled: !Infra.prueft
            symbol: "refresh"
            text: Sprache.t("Jetzt prüfen", "Check now")
            onGedrueckt: Infra.pruefe()
        }
        Knopf {
            symbol: "add"
            text: Sprache.t("Gerät", "Device")
            aktiv: true
            onGedrueckt: form.oeffne(null)
        }
    }
    GridView {
        id: gitter
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 16
            leftMargin: 24
            rightMargin: 12
        }
        readonly property int spalten: Math.max(1, Math.floor(width / 250))
        cellWidth: Math.floor(width / spalten)
        cellHeight: 182 + Math.max(0, Optik.gross - 13) * 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        // Nur die Kennungen als Modell: Neue Werte ändern die Karten, ohne sie neu zu bauen.
        model: Infra.bereit ? Infra.eingerichtet.length : 0
        delegate: GeraetKarte {
            required property int index
            width: gitter.cellWidth
            height: gitter.cellHeight
            g: Infra.geraete[index] ?? ({})
            onGewaehlt: einzelheiten.oeffne(g.id)
        }
    }
    Column {
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 48)
        spacing: 12
        visible: Infra.bereit && Infra.eingerichtet.length === 0
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "dns"
            groesse: 44
            color: Optik.leise
        }
        Schrift {
            width: parent.width
            text: Sprache.t("Noch keine Geräte eingetragen. Fang mit deinem Router an: Art „Ping“ und seine Adresse genügen.", "No devices yet. Start with your router: the type “Ping” and its address are enough.")
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            leise: true
        }
        Knopf {
            anchors.horizontalCenter: parent.horizontalCenter
            symbol: "add"
            text: Sprache.t("Gerät hinzufügen", "Add device")
            onGedrueckt: form.oeffne(null)
        }
    }
    Einzelheiten {
        id: einzelheiten
        onAendern: g => form.oeffne(g)
    }
    GeraetForm {
        id: form
    }
}
