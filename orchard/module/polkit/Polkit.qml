import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import qs.dienste
import qs.bausteine

// Fragt nach dem Passwort, wenn ein Programm Admin-Rechte braucht.
Scope {
    PolkitAgent {
        id: agent
        path: "/org/orchard/PolkitAgent"
    }
    LazyLoader {
        active: agent.isActive && agent.flow !== null
        PanelWindow {
            id: fenster
            readonly property var ablauf: agent.flow
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "orchard-polkit"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: Qt.rgba(0, 0, 0, 0.45)

            function sende() {
                if (!ablauf?.isResponseRequired)
                    return;
                ablauf.submit(passwort.text);
                passwort.text = "";
            }
            Item {
                id: karte
                anchors.centerIn: parent
                width: 420
                height: spalte.implicitHeight + 52
                property real auf: 0
                Component.onCompleted: auf = 1
                opacity: auf
                scale: 0.94 + 0.06 * auf
                Behavior on auf {
                    NumberAnimation {
                        duration: Bewegung.oeffnen
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Bewegung.federnd
                    }
                }
                Keys.onEscapePressed: fenster.ablauf?.cancelAuthenticationRequest()
                Flaeche {
                    anchors.fill: parent
                    deckung: Math.max(0.6, Optik.deckung)
                    ortX: karte.x
                    ortY: karte.y
                    schirmB: fenster.width
                    schirmH: fenster.height
                }
                ColumnLayout {
                    id: spalte
                    anchors.centerIn: parent
                    width: parent.width - 52
                    spacing: 14
                    RowLayout {
                        spacing: 14
                        Rectangle {
                            implicitWidth: 52
                            implicitHeight: 52
                            radius: 26
                            color: Qt.alpha(Optik.akzent, 0.22)
                            Symbol {
                                anchors.centerIn: parent
                                name: "admin_panel_settings"
                                groesse: 28
                                voll: true
                                color: Optik.akzent
                            }
                        }
                        Schrift {
                            Layout.fillWidth: true
                            text: Sprache.t("Admin-Rechte nötig", "Administrator access needed")
                            groesse: Optik.gross + 4
                            font.weight: Font.DemiBold
                        }
                    }
                    Schrift {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 5
                        text: fenster.ablauf?.message ?? ""
                    }
                    // Genau zeigen, wofür das Passwort gilt.
                    Schrift {
                        Layout.fillWidth: true
                        leise: true
                        groesse: Optik.klein
                        text: fenster.ablauf?.actionId ?? ""
                    }
                    Suchfeld {
                        id: passwort
                        Layout.fillWidth: true
                        implicitHeight: 42
                        symbol: "key"
                        geheim: !(fenster.ablauf?.responseVisible ?? false)
                        hinweis: (fenster.ablauf?.selectedIdentity?.displayName ?? "") + " – " + Sprache.t("Passwort", "Password")
                        onAngenommen: fenster.sende()
                        Component.onCompleted: passwort.feld.forceActiveFocus()
                    }
                    Schrift {
                        visible: text !== ""
                        Layout.fillWidth: true
                        color: Optik.warnung
                        // Was das System sagt, geht vor: Nach drei falschen Versuchen ist das Konto kurz gesperrt.
                        text: fenster.ablauf?.supplementaryMessage || (fenster.ablauf?.failed ? Sprache.t("Falsches Passwort", "Wrong password") : "")
                        wrapMode: Text.Wrap
                    }
                    RowLayout {
                        spacing: 10
                        Knopf {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            text: Sprache.t("Abbrechen", "Cancel")
                            onGedrueckt: fenster.ablauf?.cancelAuthenticationRequest()
                        }
                        Knopf {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            text: Sprache.t("Erlauben", "Allow")
                            aktiv: true
                            enabled: passwort.text !== ""
                            onGedrueckt: fenster.sende()
                        }
                    }
                }
            }
        }
    }
}
