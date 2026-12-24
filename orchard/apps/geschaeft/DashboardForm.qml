import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Dashboard anbinden oder ändern. Der Schlüssel geht nur über stdin an den Helfer und kommt nie zurück.
Blatt {
    id: wurzel

    property var d: ({})
    property var arten: []
    property var dienst: null
    property string art: d.art ?? "web"
    property string quelle: d.quelle ?? "invoiceninja"
    property string kennzahl: d.kennzahl ?? ""
    property string uid: d.uid ?? ""
    property bool ueberblick: d.ueberblick ?? (art === "finanz" || art === "uptime")
    property bool dock: d.dock ?? (art === "web")
    property bool schluesselWeg: false
    property var grafanaListe: []
    property var probe: null // Ergebnis von „Prüfen“
    property string probeFehler: ""
    property bool prueft: false
    readonly property bool neu: !d.id
    readonly property bool mitSchluessel: art === "grafana" || art === "finanz"
    signal fertig

    function daten() {
        return { id: d.id ?? "", art: art, name: name.text, adresse: adresse.text.trim(), uid: uid, seite: seite.text.trim(), quelle: quelle, kennzahl: kennzahl, feld: feld.text.trim(), kopf: kopf.text.trim(), einheit: einheit.text.trim(), ueberblick: ueberblick, dock: dock };
    }
    // Neuer Schlüssel nur, wenn etwas eingetragen oder er ausdrücklich entfernt wurde.
    function mitGeheim(o) {
        if (schluessel.text !== "")
            o.schluessel = schluessel.text;
        else if (schluesselWeg)
            o.schluessel = "";
        return o;
    }
    function pruefe() {
        prueft = true;
        probe = null;
        probeFehler = "";
        Dashboards.tue("abfragen", mitGeheim({ dashboard: daten() }), o => {
            wurzel.prueft = false;
            wurzel.probe = o;
            if (o.dashboards)
                wurzel.grafanaListe = o.dashboards;
        }, t => {
            wurzel.prueft = false;
            wurzel.probeFehler = t;
        });
    }
    function ladeGrafana() {
        Dashboards.tue("grafana-dashboards", mitGeheim({ dashboard: daten() }), o => wurzel.grafanaListe = o.dashboards, t => wurzel.probeFehler = t);
    }
    function speichere() {
        Dashboards.tue("speichern", mitGeheim({ dashboard: daten() }), () => wurzel.fertig(), t => wurzel.dienst.melde(t, false));
    }

    titel: neu ? Sprache.t("Dashboard anbinden", "Connect dashboard") : Sprache.t("Dashboard bearbeiten", "Edit dashboard")
    zurueck: true
    onZurueckGewaehlt: fertig()
    aktionen: [
        Knopf {
            visible: wurzel.art !== "web"
            symbol: "network_check"
            text: wurzel.prueft ? Sprache.t("Prüft …", "Checking …") : Sprache.t("Verbindung prüfen", "Test connection")
            enabled: !wurzel.prueft && adresse.text.trim() !== ""
            onGedrueckt: wurzel.pruefe()
        },
        Knopf {
            visible: !wurzel.neu
            symbol: "delete"
            Accessible.name: Sprache.t("Dashboard entfernen", "Remove dashboard")
            onGedrueckt: wurzel.dienst.rueckfrage.frage(Sprache.t("%1 entfernen?", "Remove %1?").arg(wurzel.d.name), Sprache.t("Schlüssel, Symbol und die Anmeldung im eigenen Fenster werden gelöscht. Am Dienst selbst ändert sich nichts.", "Key, icon and the sign-in of its own window are deleted. Nothing changes on the service itself."), Sprache.t("Entfernen", "Remove"), true, () => Dashboards.tue("loeschen", { id: wurzel.d.id }, () => wurzel.fertig(), t => wurzel.dienst.melde(t, false)))
        },
        Knopf {
            text: Sprache.t("Speichern", "Save")
            aktiv: true
            enabled: adresse.text.trim() !== ""
            onGedrueckt: wurzel.speichere()
        }
    ]

    // Art
    Flow {
        Layout.fillWidth: true
        visible: wurzel.neu && wurzel.arten.length > 1
        spacing: 8
        Repeater {
            model: Dashboards.arten.filter(a => wurzel.arten.indexOf(a[0]) >= 0)
            Knopf {
                required property var modelData
                symbol: Dashboards.symbol(modelData[0])
                text: Sprache.t(modelData[1], modelData[2])
                aktiv: wurzel.art === modelData[0]
                onGedrueckt: {
                    wurzel.art = modelData[0];
                    wurzel.ueberblick = wurzel.art === "finanz" || wurzel.art === "uptime";
                    wurzel.dock = wurzel.art === "web";
                    wurzel.probe = null;
                    wurzel.probeFehler = "";
                }
            }
        }
    }
    Schrift {
        Layout.fillWidth: true
        text: ({
                web: Sprache.t("Jede Web-Adresse, zum Beispiel ein eigenes Dashboard, Home Assistant oder ein Kundenportal. Sie öffnet als eigenes Fenster ohne Browser-Leisten, mit eigener Anmeldung.", "Any web address, for example your own dashboard, Home Assistant or a customer portal. It opens as its own window without browser bars, with its own sign-in."),
                grafana: Sprache.t("Zeigt die Kennzahlen eines Grafana-Dashboards als Karten. Lege in Grafana ein Dienstkonto mit der Rolle „Viewer“ an und nimm dessen Token.", "Shows the figures of a Grafana dashboard as cards. Create a service account with the “Viewer” role in Grafana and use its token."),
                uptime: Sprache.t("Zeigt den Zustand der Dienste einer öffentlichen Statusseite von Uptime Kuma. Kein Schlüssel nötig.", "Shows the state of the services on a public Uptime Kuma status page. No key needed."),
                finanz: Sprache.t("Holt eine Kennzahl aus deinem Rechnungs- oder Finanzprogramm, etwa offene Rechnungen oder den Kontostand. Nur lesend.", "Fetches one figure from your invoicing or finance app, such as unpaid invoices or the balance. Read-only.")
            })[wurzel.art] ?? ""
        leise: true
        groesse: Optik.klein
        wrapMode: Text.Wrap
    }

    RowLayout {
        spacing: 12
        Feld {
            id: name
            Layout.horizontalStretchFactor: 1
            titel: Sprache.t("Name", "Name")
            hinweis: Sprache.t("wie es im Dock heißen soll", "as it should be called in the dock")
            text: wurzel.d.name ?? ""
        }
        Feld {
            id: adresse
            Layout.horizontalStretchFactor: 2
            titel: wurzel.art === "finanz" && wurzel.quelle === "json" ? Sprache.t("JSON-Adresse", "JSON address") : Sprache.t("Adresse", "Address")
            hinweis: ({ web: "https://dashboard.example.com", grafana: "https://grafana.example.com", uptime: "https://status.example.com", finanz: wurzel.quelle === "json" ? "https://example.com/api/umsatz" : "https://rechnung.example.com" })[wurzel.art] ?? ""
            text: wurzel.d.adresse ?? ""
        }
    }

    // Uptime Kuma
    Feld {
        id: seite
        visible: wurzel.art === "uptime"
        titel: Sprache.t("Name der Statusseite (der Teil nach /status/)", "Status page name (the part after /status/)")
        hinweis: "haus"
        text: wurzel.d.seite ?? ""
    }

    // Finanzen: Programm und Kennzahl
    ColumnLayout {
        Layout.fillWidth: true
        visible: wurzel.art === "finanz"
        spacing: 8
        Schrift {
            text: Sprache.t("Programm", "App")
            leise: true
            groesse: Optik.klein
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [["invoiceninja", "Invoice Ninja", "Invoice Ninja"], ["firefly", "Firefly III", "Firefly III"], ["json", "Eigene JSON-Adresse", "Own JSON address"]]
                Knopf {
                    required property var modelData
                    text: Sprache.t(modelData[1], modelData[2])
                    aktiv: wurzel.quelle === modelData[0]
                    onGedrueckt: {
                        wurzel.quelle = modelData[0];
                        wurzel.kennzahl = (Dashboards.kennzahlen[wurzel.quelle] ?? [[""]])[0][0];
                    }
                }
            }
        }
        Schrift {
            visible: wurzel.quelle !== "json"
            text: Sprache.t("Kennzahl", "Figure")
            leise: true
            groesse: Optik.klein
        }
        Flow {
            Layout.fillWidth: true
            visible: wurzel.quelle !== "json"
            spacing: 8
            Repeater {
                model: Dashboards.kennzahlen[wurzel.quelle] ?? []
                Knopf {
                    required property var modelData
                    text: Sprache.t(modelData[1], modelData[2])
                    aktiv: (wurzel.kennzahl || Dashboards.kennzahlen[wurzel.quelle][0][0]) === modelData[0]
                    onGedrueckt: wurzel.kennzahl = modelData[0]
                }
            }
        }
        RowLayout {
            visible: wurzel.quelle === "json"
            spacing: 12
            Feld {
                id: feld
                Layout.horizontalStretchFactor: 2
                titel: Sprache.t("Feldpfad", "Field path")
                hinweis: "data.summe · rechnungen[].betrag"
                text: wurzel.d.feld ?? ""
                befehl: true
            }
            Feld {
                id: kopf
                titel: Sprache.t("Kopffeld für den Schlüssel", "Header for the key")
                hinweis: "Authorization"
                text: wurzel.d.kopf ?? ""
                befehl: true
            }
        }
        Schrift {
            Layout.fillWidth: true
            visible: wurzel.quelle === "json"
            text: Sprache.t("Punkte gehen ins JSON hinein, Zahlen wählen ein Element einer Liste. „liste[].betrag“ addiert alle Beträge, „liste[]“ zählt die Einträge. Bei „Authorization“ wird „Bearer“ vorangestellt.", "Dots go into the JSON, numbers pick a list element. “list[].amount” adds up all amounts, “list[]” counts the entries. With “Authorization”, “Bearer” is put in front.")
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
        }
        Feld {
            id: einheit
            Layout.maximumWidth: 200
            titel: Sprache.t("Einheit (leer = automatisch)", "Unit (empty = automatic)")
            hinweis: "€"
            text: wurzel.d.einheit ?? ""
        }
    }

    // Schlüssel
    ColumnLayout {
        Layout.fillWidth: true
        visible: wurzel.mitSchluessel
        spacing: 5
        Schrift {
            text: wurzel.art === "grafana" ? Sprache.t("Token des Dienstkontos", "Service account token") : wurzel.quelle === "json" ? Sprache.t("Schlüssel (falls nötig)", "Key (if needed)") : Sprache.t("API-Token", "API token")
            leise: true
            groesse: Optik.klein
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: Math.min(12, Optik.rundung * 0.7)
                color: Optik.erhoben
                border.width: schluessel.activeFocus ? 2 : 1
                border.color: schluessel.activeFocus ? Optik.akzent : Optik.linie
                TextInput {
                    id: schluessel
                    anchors.fill: parent
                    anchors.leftMargin: 11
                    anchors.rightMargin: 11
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    echoMode: TextInput.Password
                    passwordCharacter: "●"
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    color: Optik.text
                    selectionColor: Optik.akzent
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross
                    activeFocusOnTab: true
                    Accessible.name: Sprache.t("Schlüssel", "Key")
                    onTextEdited: wurzel.schluesselWeg = false
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: schluessel.text === ""
                        text: wurzel.d.hat_schluessel && !wurzel.schluesselWeg ? Sprache.t("gespeichert – leer lassen, um ihn zu behalten", "saved – leave empty to keep it") : Sprache.t("einfügen", "paste")
                        leise: true
                    }
                }
            }
            Knopf {
                visible: (wurzel.d.hat_schluessel ?? false) && !wurzel.schluesselWeg && schluessel.text === ""
                flach: true
                symbol: "key_off"
                text: Sprache.t("Entfernen", "Remove")
                onGedrueckt: wurzel.schluesselWeg = true
            }
        }
        Schrift {
            Layout.fillWidth: true
            text: Sprache.t("Liegt nur auf diesem Gerät in einer Datei, die nur du lesen kannst. Nimm einen Schlüssel, der nur lesen darf.", "Stored only on this device in a file only you can read. Use a key that may only read.")
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
        }
    }

    // Grafana: welches Dashboard
    Abschnitt {
        visible: wurzel.art === "grafana"
        titel: Sprache.t("Dashboard in Grafana", "Dashboard in Grafana")
        Schrift {
            Layout.fillWidth: true
            visible: wurzel.grafanaListe.length === 0
            text: wurzel.uid !== "" ? Sprache.t("Gewählt: %1", "Chosen: %1").arg(wurzel.uid) : Sprache.t("Trage Adresse und Token ein und lade dann die Liste.", "Enter address and token, then load the list.")
            leise: true
            wrapMode: Text.Wrap
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: wurzel.grafanaListe
                Knopf {
                    required property var modelData
                    text: modelData.titel + (modelData.ordner ? " · " + modelData.ordner : "")
                    aktiv: wurzel.uid === modelData.uid
                    onGedrueckt: wurzel.uid = modelData.uid
                }
            }
        }
        Knopf {
            symbol: "list"
            text: Sprache.t("Dashboards laden", "Load dashboards")
            enabled: adresse.text.trim() !== ""
            onGedrueckt: wurzel.ladeGrafana()
        }
    }

    // Wo es erscheint
    Abschnitt {
        RowLayout {
            Layout.fillWidth: true
            visible: wurzel.art !== "web"
            Schrift {
                Layout.fillWidth: true
                text: Sprache.t("Im Überblick zeigen", "Show in the overview")
            }
            Schalter {
                an: wurzel.ueberblick
                name: Sprache.t("Im Überblick zeigen", "Show in the overview")
                onUmgeschaltet: neu => wurzel.ueberblick = neu
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Schrift {
                Layout.fillWidth: true
                text: Sprache.t("Im Dock und in der Programmliste", "In the dock and the app list")
            }
            Schalter {
                an: wurzel.dock
                name: Sprache.t("Im Dock und in der Programmliste", "In the dock and the app list")
                onUmgeschaltet: neu => wurzel.dock = neu
            }
        }
        Schrift {
            Layout.fillWidth: true
            visible: wurzel.dock
            text: Sprache.t("Mit eigenem Symbol. Öffnet als Fenster ohne Browser-Leisten, mit eigener Anmeldung getrennt vom normalen Browser.", "With its own icon. Opens as a window without browser bars, with its own sign-in separate from your normal browser.")
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
        }
    }

    // Ergebnis der Prüfung
    Abschnitt {
        visible: wurzel.probe !== null || wurzel.probeFehler !== ""
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Symbol {
                name: wurzel.probeFehler !== "" ? "error" : "check_circle"
                voll: true
                color: wurzel.probeFehler !== "" ? Optik.warnung : Optik.gut
            }
            Schrift {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: wurzel.probeFehler !== "" ? Optik.warnung : Optik.text
                text: {
                    if (wurzel.probeFehler !== "")
                        return wurzel.probeFehler;
                    const o = wurzel.probe;
                    if (!o)
                        return "";
                    if (o.art === "finanz")
                        return Sprache.t("Verbunden: ", "Connected: ") + Dashboards.zahl(o.wert, o.einheit);
                    if (o.art === "uptime")
                        return Sprache.t("Verbunden: %1 Dienste, %2 erreichbar", "Connected: %1 services, %2 up").arg(o.monitore.length).arg(o.hoch);
                    if (o.dashboards)
                        return Sprache.t("Verbunden: %1 Dashboards gefunden. Wähle eins aus.", "Connected: %1 dashboards found. Choose one.").arg(o.dashboards.length);
                    return Sprache.t("Verbunden: %1 Kennzahlen", "Connected: %1 figures").arg(o.panels?.length ?? 0);
                }
            }
        }
    }
}
