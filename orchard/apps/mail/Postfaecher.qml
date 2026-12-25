import QtQuick
import qs.dienste
import qs.bausteine

// Seitenleiste: oben die gemeinsamen Postfächer (alle Eingänge, markiert, Entwürfe, gesendet),
// darunter je Konto seine Ordner (aufklappbar). Rechtsklick auf ein Konto: abrufen, Angaben, entfernen.
Item {
    id: wurzel

    property var mail
    property var zu: ({}) // zugeklappte Konten

    function zahl(n) {
        return n > 0 ? String(n) : "";
    }
    function an(art, konto, ordner) {
        const a = mail.ansicht;
        return mail.suche === "" && a.art === art && a.konto === (konto ?? "") && a.ordner === (ordner ?? "");
    }

    Schrift {
        id: kopf
        x: 20
        y: 14
        width: parent.width - 40
        text: Sprache.t("Mail", "Mail")
        groesse: Optik.gross + 7
        font.weight: Font.Bold
    }
    Flickable {
        id: rolle
        anchors {
            top: kopf.bottom
            topMargin: 10
            left: parent.left
            right: parent.right
            bottom: fuss.top
            leftMargin: 10
            rightMargin: 10
        }
        clip: true
        contentHeight: spalte.height
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            width: rolle.width
            spacing: 2
            LeistenZeile {
                width: parent.width
                symbol: "inbox"
                text: wurzel.mail.konten.length > 1 ? Sprache.t("Alle Eingänge", "All Inboxes") : Sprache.t("Eingang", "Inbox")
                zusatz: wurzel.zahl(wurzel.mail.zahlen.eingang ?? 0)
                an: wurzel.an("eingang")
                onGewaehlt: wurzel.mail.zeige("eingang")
            }
            LeistenZeile {
                width: parent.width
                symbol: "flag"
                text: Sprache.t("Markiert", "Flagged")
                zusatz: wurzel.zahl(wurzel.mail.zahlen.markiert ?? 0)
                an: wurzel.an("markiert")
                onGewaehlt: wurzel.mail.zeige("markiert")
            }
            LeistenZeile {
                width: parent.width
                symbol: "draft"
                text: Sprache.t("Entwürfe", "Drafts")
                zusatz: wurzel.zahl(wurzel.mail.zahlen.entwuerfe ?? 0)
                an: wurzel.an("entwuerfe_lokal")
                onGewaehlt: wurzel.mail.zeige("entwuerfe_lokal")
            }
            LeistenZeile {
                width: parent.width
                symbol: "send"
                text: Sprache.t("Gesendet", "Sent")
                an: wurzel.an("gesendet")
                onGewaehlt: wurzel.mail.zeige("gesendet")
            }

            Repeater {
                model: wurzel.mail.konten
                Column {
                    id: kb
                    required property var modelData
                    readonly property bool offen: wurzel.zu[modelData.id] !== true
                    readonly property var st: wurzel.mail.status[modelData.id] ?? null
                    width: spalte.width
                    spacing: 2
                    Item {
                        width: 1
                        height: 12
                    }
                    Item {
                        width: parent.width
                        height: 26
                        Rectangle {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 8
                            height: 8
                            radius: 4
                            color: kb.modelData.farbe
                        }
                        Schrift {
                            x: 26
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - x - 30
                            text: kb.modelData.name
                            leise: true
                            groesse: Optik.klein
                            font.weight: Font.DemiBold
                        }
                        Symbol {
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            groesse: 16
                            name: kb.st && kb.st.fehler !== "" ? "error" : kb.offen ? "expand_more" : "chevron_right"
                            color: kb.st && kb.st.fehler !== "" ? Optik.warnung : Optik.leise
                        }
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: e => {
                                if (e.button === Qt.RightButton) {
                                    const p = mapToItem(null, e.x, e.y);
                                    wurzel.mail.kontoMenue(kb.modelData, p.x, p.y);
                                    return;
                                }
                                const z = Object.assign({}, wurzel.zu);
                                z[kb.modelData.id] = kb.offen;
                                wurzel.zu = z;
                            }
                        }
                    }
                    Repeater {
                        model: kb.offen ? kb.modelData.ordner.filter(o => o.waehlbar || o.tiefe >= 0) : []
                        LeistenZeile {
                            required property var modelData
                            width: spalte.width - modelData.tiefe * 14
                            x: modelData.tiefe * 14
                            enabled: modelData.waehlbar
                            opacity: enabled ? 1 : 0.55
                            symbol: wurzel.mail.rollenSymbol(modelData.rolle)
                            text: modelData.rolle !== "" ? wurzel.mail.rollenName(modelData.rolle) : modelData.kurz
                            zusatz: modelData.rolle === "papierkorb" || modelData.rolle === "gesendet" || modelData.rolle === "archiv" ? "" : wurzel.zahl(wurzel.mail.zahlen[kb.modelData.id + "\n" + modelData.name] ?? modelData.ungelesen)
                            an: wurzel.an("ordner", kb.modelData.id, modelData.name)
                            onGewaehlt: wurzel.mail.zeige("ordner", kb.modelData.id, modelData.name)
                            onRechts: (x, y) => wurzel.mail.kontoMenue(kb.modelData, mapToItem(null, x, y).x, mapToItem(null, x, y).y)
                        }
                    }
                }
            }
        }
    }
    Item {
        id: fuss
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 10
        height: 36
        LeistenZeile {
            anchors.fill: parent
            symbol: "add"
            text: Sprache.t("Konto hinzufügen", "Add Account")
            onGewaehlt: {
                wurzel.mail.bearbeite = null;
                wurzel.mail.einrichten = true;
            }
        }
    }
}
