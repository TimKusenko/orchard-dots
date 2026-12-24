import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Eigene Server und Kundenseiten: ansehen, prüfen, warten.
Item {
    id: wurzel

    property string modus: "liste" // liste, blatt, form, lauf
    property int nr: 0
    property int lauf: 0
    property var systeme: []
    property bool geladen: false
    property var d: null
    property var kunden: []
    property int prueft: 0 // System, das gerade geprüft wird
    readonly property var s: d?.system ?? ({})

    function zeige(id) {
        nr = id;
        d = null;
        modus = id > 0 ? "blatt" : "liste";
        lade();
    }
    function zeigeLauf(id) {
        lauf = id;
        Geschaeft.hole("lauf", { id: id }, o => {
            wurzel.nr = o.lauf.system_id;
            wurzel.modus = "lauf";
            Geschaeft.hole("system", { id: wurzel.nr }, x => wurzel.d = x);
        });
    }
    function lade() {
        if (modus === "liste")
            Geschaeft.hole("systeme", {}, o => {
                wurzel.systeme = o.systeme;
                wurzel.geladen = true;
            });
        else if (nr > 0)
            Geschaeft.hole("system", { id: nr }, o => wurzel.d = o);
    }
    function formular() {
        Geschaeft.hole("kunden", {}, o => {
            wurzel.kunden = [{ id: 0, name: Sprache.t("Eigenes System", "Own system") }].concat(o.kunden);
            wurzel.modus = "form";
        });
    }
    function pruefe() {
        prueft = nr;
        pruefer.rufe(Geschaeft.befehl("system-pruefen"), JSON.stringify({ id: nr }));
    }
    function laufzeit(sek) {
        const t = Math.floor(sek / 86400);
        return t > 0 ? (t === 1 ? Sprache.t("1 Tag", "1 day") : Sprache.t("%1 Tage", "%1 days").arg(t)) : Sprache.t("%1 Std.", "%1 hrs").arg(Math.floor(sek / 3600));
    }
    // Die Rückfrage zeigt Ziel und alle Befehle. Genau diese gehen als Bestätigung mit.
    function warte() {
        const s = wurzel.s;
        const zeilen = [Sprache.t("Ziel: ", "Target: ") + s.ssh + " (" + s.name + ")", "", Sprache.t("1. Sicherung", "1. Backup"), s.sicherung, "", Sprache.t("2. Update, nur wenn die Sicherung geklappt hat", "2. Update, only if the backup worked"), s.aktualisierung, "", Sprache.t("3. Prüfung", "3. Check"), [s.pruefung, s.webadresse].filter(t => t !== "").join("\n") || Sprache.t("keine eingetragen", "none set"), "", Sprache.t("Rückweg, nur auf deine Nachfrage", "Rollback, only if you ask for it"), s.rueckweg || Sprache.t("keiner eingetragen", "none set")];
        Geschaeft.frage(Sprache.t("Wartung von %1 starten?", "Start maintenance of %1?").arg(s.name), zeilen.join("\n"), Sprache.t("Starten", "Start"), false, () => Geschaeft.tue("wartung", { system: s.id, bestaetigt: s }, o => wurzel.zeigeLauf(o.lauf)));
    }
    function zurueckrollen(bezug) {
        const s = wurzel.s;
        const zeilen = [Sprache.t("Ziel: ", "Target: ") + s.ssh + " (" + s.name + ")", "", Sprache.t("1. Rückweg", "1. Rollback"), s.rueckweg, "", Sprache.t("2. Prüfung", "2. Check"), [s.pruefung, s.webadresse].filter(t => t !== "").join("\n") || Sprache.t("keine eingetragen", "none set")];
        Geschaeft.frage(Sprache.t("%1 zurücksetzen?", "Roll back %1?").arg(s.name), zeilen.join("\n"), Sprache.t("Rückweg starten", "Start rollback"), true, () => Geschaeft.tue("rueckweg", { system: s.id, bezug: bezug, bestaetigt: s }, o => wurzel.zeigeLauf(o.lauf)));
    }
    onVisibleChanged: if (visible)
        lade()
    Component.onCompleted: lade()
    Connections {
        target: Geschaeft
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }
    Ruf {
        id: pruefer
        onFertig: (code, text) => {
            wurzel.prueft = 0;
            if (code !== 0)
                Geschaeft.melde(text, false);
            Geschaeft.stand++;
        }
    }

    Liste {
        visible: wurzel.modus === "liste"
        titel: Sprache.t("Systeme", "Systems")
        geladen: wurzel.geladen
        leerSymbol: "dns"
        leer: Sprache.t("Server und Seiten, die du für Kunden betreust: prüfen, warten und die Wartung abrechnen. Deine eigenen Geräte behältst du in der Infrastruktur im Blick.", "Servers and sites you look after for customers: check, maintain and bill the maintenance. Keep an eye on your own devices in Infrastructure.")
        // Eine Liste je Zweck: Überwachung eigener Geräte liegt in der Infrastruktur, hier nur die Wartung für Kunden.
        aktionen: [
            Knopf {
                symbol: "hub"
                text: Sprache.t("Infrastruktur", "Infrastructure")
                flach: true
                onGedrueckt: Quickshell.execDetached(["orchard-app", "infrastruktur", "geraete"])
            },
            Knopf {
                symbol: "add"
                text: Sprache.t("Neues System", "New system")
                aktiv: true
                onGedrueckt: {
                    wurzel.nr = 0;
                    wurzel.d = null;
                    wurzel.formular();
                }
            }
        ]
        model: wurzel.systeme
        delegate: Zeile {
            required property var modelData
            readonly property bool laeuft: modelData.offene_laeufe.some(l => l.status === "laeuft")
            width: ListView.view.width
            symbol: modelData.warnungen.length > 0 ? "warning" : "dns"
            ton: modelData.warnungen.length > 0 ? Optik.warnung : Optik.text
            titel: modelData.name
            text: modelData.warnungen.length > 0 ? (Sprache.deutsch ? modelData.warnungen[0].de : modelData.warnungen[0].en) : [modelData.kunde, modelData.art, modelData.webadresse || modelData.ssh].filter(t => t).join(" · ")
            zustand: laeuft ? "laeuft" : ""
            wert: modelData.faellig ? Sprache.t("Wartung fällig", "Maintenance due") : ""
            neben: modelData.faellig || !modelData.faellig_am ? "" : Sprache.t("nächste Wartung ", "next maintenance ") + Geschaeft.tag(modelData.faellig_am)
            onGewaehlt: wurzel.zeige(modelData.id)
        }
    }

    Blatt {
        visible: wurzel.modus === "blatt" && wurzel.d !== null
        titel: wurzel.s.name ?? ""
        zurueck: true
        onZurueckGewaehlt: wurzel.zeige(0)
        aktionen: [
            Knopf {
                visible: !!(wurzel.s.webadresse || wurzel.s.ssh)
                symbol: "network_check"
                text: wurzel.prueft === wurzel.nr ? Sprache.t("Prüft …", "Checking …") : Sprache.t("Prüfen", "Check")
                enabled: wurzel.prueft === 0
                onGedrueckt: wurzel.pruefe()
            },
            Knopf {
                visible: !!wurzel.s.ssh
                symbol: "terminal"
                text: Sprache.t("Verbinden", "Connect")
                onGedrueckt: Quickshell.execDetached(["kitty", "--hold", "ssh", "--", wurzel.s.ssh])
            },
            Knopf {
                visible: wurzel.s.kann_warten ?? false
                symbol: "build"
                text: Sprache.t("Warten", "Maintain")
                aktiv: true
                enabled: !Geschaeft.schreibt && !(wurzel.s.offene_laeufe ?? []).some(l => l.status !== "sicherung_fehler")
                onGedrueckt: wurzel.warte()
            },
            Knopf {
                symbol: "edit"
                text: Sprache.t("Bearbeiten", "Edit")
                onGedrueckt: wurzel.formular()
            },
            Knopf {
                symbol: "delete"
                Accessible.name: Sprache.t("System entfernen", "Remove system")
                onGedrueckt: Geschaeft.frage(Sprache.t("%1 entfernen?", "Remove %1?").arg(wurzel.s.name), Sprache.t("Auf dem System selbst ändert sich nichts. Protokolle bleiben erhalten.", "Nothing changes on the system itself. Logs are kept."), Sprache.t("Entfernen", "Remove"), true, () => Geschaeft.tue("system-loeschen", { id: wurzel.nr }, () => wurzel.zeige(0)))
            }
        ]

        Repeater {
            model: wurzel.s.offene_laeufe ?? []
            Abschnitt {
                id: offen
                required property var modelData
                border.width: 1
                border.color: Geschaeft.farbe(modelData.status)
                RowLayout {
                    spacing: 10
                    Symbol {
                        name: offen.modelData.status === "laeuft" ? "sync" : "warning"
                        color: Geschaeft.farbe(offen.modelData.status)
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: Geschaeft.name(offen.modelData.art) + " " + Geschaeft.tag(offen.modelData.beginn) + ": " + Geschaeft.name(offen.modelData.status) + (offen.modelData.status === "unklar" && offen.modelData.schritt !== "" ? Sprache.t(" (abgebrochen bei: %1)", " (interrupted at: %1)").arg(Geschaeft.name(offen.modelData.schritt)) : "")
                        wrapMode: Text.Wrap
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Knopf {
                        symbol: "article"
                        text: Sprache.t("Ansehen", "View")
                        onGedrueckt: wurzel.zeigeLauf(offen.modelData.id)
                    }
                    Knopf {
                        visible: ["laeuft", "sicherung_fehler"].indexOf(offen.modelData.status) < 0 && (wurzel.s.rueckweg ?? "") !== ""
                        symbol: "undo"
                        text: Sprache.t("Rückweg …", "Roll back …")
                        onGedrueckt: wurzel.zurueckrollen(offen.modelData.id)
                    }
                    Knopf {
                        visible: offen.modelData.status !== "laeuft"
                        symbol: "done"
                        text: Sprache.t("Geprüft, erledigt", "Checked, done")
                        onGedrueckt: Geschaeft.frage(Sprache.t("Als erledigt markieren?", "Mark as done?"), Sprache.t("Nur wenn du selbst nachgesehen hast, dass das System in Ordnung ist. Danach ist eine neue Wartung möglich.", "Only if you have checked yourself that the system is fine. New maintenance is possible afterwards."), Sprache.t("Erledigt", "Done"), false, () => Geschaeft.tue("lauf-erledigt", { id: offen.modelData.id }))
                    }
                }
            }
        }

        Abschnitt {
            Paar {
                links: Sprache.t("Kunde", "Customer")
                wert: wurzel.s.kunde ?? Sprache.t("Eigenes System", "Own system")
            }
            Paar {
                links: Sprache.t("Art", "Type")
                wert: wurzel.s.art ?? ""
            }
            Paar {
                links: Sprache.t("Webadresse", "Web address")
                wert: wurzel.s.webadresse ?? ""
            }
            Paar {
                links: Sprache.t("ssh-Alias", "ssh alias")
                wert: wurzel.s.ssh ?? ""
            }
            Paar {
                links: Sprache.t("Letzte Wartung", "Last maintenance")
                wert: Geschaeft.tag(wurzel.s.letzte_wartung)
            }
            Paar {
                links: Sprache.t("Nächste Wartung", "Next maintenance")
                wert: wurzel.s.faellig ? Sprache.t("jetzt fällig", "due now") : Geschaeft.tag(wurzel.s.faellig_am)
            }
        }
        Abschnitt {
            id: zustand
            readonly property var lage: wurzel.s.zustand ?? ({})
            visible: !!wurzel.s.zustand
            titel: Sprache.t("Zustand am %1", "State on %1").arg(Geschaeft.tag(lage.zeit) + ", " + (lage.zeit ?? "").slice(11, 16))
            Paar {
                links: Sprache.t("Webseite", "Website")
                wert: !zustand.lage.web ? "" : zustand.lage.web.ok ? Sprache.t("erreichbar in %1 ms", "reachable in %1 ms").arg(zustand.lage.web.ms) : zustand.lage.web.code ? Sprache.t("Fehler %1", "error %1").arg(zustand.lage.web.code) : zustand.lage.web.fehler
            }
            Paar {
                links: Sprache.t("Zertifikat", "Certificate")
                wert: !zustand.lage.tls ? "" : zustand.lage.tls.bis ? Sprache.t("gültig bis ", "valid until ") + Geschaeft.tag(zustand.lage.tls.bis) : zustand.lage.tls.fehler
            }
            Paar {
                links: "ssh"
                wert: !zustand.lage.ssh ? "" : zustand.lage.ssh.ok ? Sprache.t("verbunden", "connected") : zustand.lage.ssh.fehler
            }
            Paar {
                links: Sprache.t("Platte", "Disk")
                wert: zustand.lage.ssh?.platte !== undefined ? zustand.lage.ssh.platte + " %" : ""
            }
            Paar {
                links: Sprache.t("Updates", "Updates")
                wert: zustand.lage.ssh?.updates !== undefined ? String(zustand.lage.ssh.updates) + (zustand.lage.ssh.neustart ? Sprache.t(", Neustart nötig", ", restart needed") : "") : ""
            }
            Paar {
                links: Sprache.t("Läuft seit", "Uptime")
                wert: zustand.lage.ssh?.laufzeit !== undefined ? wurzel.laufzeit(zustand.lage.ssh.laufzeit) : ""
            }
        }
        Schrift {
            Layout.fillWidth: true
            visible: wurzel.d !== null && !wurzel.s.kann_warten
            text: Sprache.t("Für die Wartung per Knopf braucht es einen ssh-Alias, einen Befehl für die Sicherung und einen für das Update.", "One-click maintenance needs an ssh alias, a backup command and an update command.")
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
        }
        Abschnitt {
            visible: (wurzel.s.notizen ?? "") !== ""
            titel: Sprache.t("Notizen", "Notes")
            Schrift {
                Layout.fillWidth: true
                text: wurzel.s.notizen ?? ""
                wrapMode: Text.Wrap
            }
        }
        Abschnitt {
            visible: (wurzel.d?.laeufe.length ?? 0) > 0
            titel: Sprache.t("Protokoll", "Log")
            ListView {
                Layout.fillWidth: true
                implicitHeight: Math.min(300, contentHeight)
                clip: true
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds
                model: wurzel.d?.laeufe ?? []
                delegate: Zeile {
                    required property var modelData
                    width: ListView.view.width
                    titel: Geschaeft.name(modelData.art)
                    text: Geschaeft.tag(modelData.beginn) + ", " + modelData.beginn.slice(11, 16) + (modelData.erledigt ? Sprache.t(" · geklärt", " · resolved") : "")
                    zustand: modelData.status
                    onGewaehlt: wurzel.zeigeLauf(modelData.id)
                }
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: wurzel.modus === "lauf" && wurzel.lauf > 0
        sourceComponent: LaufBlatt {
            nr: wurzel.lauf
            system: wurzel.s
            onZurueckGewaehlt: wurzel.zeige(wurzel.nr)
            onRueckweg: bezug => wurzel.zurueckrollen(bezug)
        }
    }

    Loader {
        anchors.fill: parent
        active: wurzel.modus === "form"
        sourceComponent: Blatt {
            id: form
            readonly property var s: wurzel.s
            titel: wurzel.nr > 0 ? Sprache.t("System bearbeiten", "Edit system") : Sprache.t("Neues System", "New system")
            zurueck: true
            onZurueckGewaehlt: wurzel.zeige(wurzel.nr)
            aktionen: Knopf {
                text: Sprache.t("Speichern", "Save")
                aktiv: true
                enabled: !Geschaeft.schreibt && name.text.trim() !== ""
                onGedrueckt: Geschaeft.tue("system-speichern", {
                    system: { id: wurzel.nr || null, name: name.text, kunde_id: wer.wahl, art: art.text, webadresse: web.text, ssh: ssh.text, intervall_tage: tage.text, letzte_wartung: letzte.text, zeitlimit_min: limit.text,
                        sicherung: sicherung.text, aktualisierung: update.text, pruefung: pruefung.text, rueckweg: rueckweg.text, notizen: notizen.text }
                }, o => wurzel.zeige(o.id))
            }
            RowLayout {
                spacing: 12
                Feld {
                    id: name
                    titel: Sprache.t("Name", "Name")
                    text: form.s.name ?? ""
                }
                Feld {
                    id: art
                    titel: Sprache.t("Art", "Type")
                    hinweis: Sprache.t("Server, Webseite, Shop …", "Server, website, shop …")
                    text: form.s.art ?? ""
                }
            }
            Auswahl {
                id: wer
                titel: Sprache.t("Gehört zu", "Belongs to")
                werte: wurzel.kunden
                wahl: form.s.kunde_id ?? 0
            }
            RowLayout {
                spacing: 12
                Feld {
                    id: web
                    titel: Sprache.t("Webadresse", "Web address")
                    hinweis: "https://example.com"
                    text: form.s.webadresse ?? ""
                }
                Feld {
                    id: ssh
                    titel: Sprache.t("ssh-Alias aus ~/.ssh/config", "ssh alias from ~/.ssh/config")
                    text: form.s.ssh ?? ""
                }
            }
            RowLayout {
                spacing: 12
                Feld {
                    id: tage
                    titel: Sprache.t("Wartung alle … Tage (0 = nie)", "Maintenance every … days (0 = never)")
                    text: form.s.intervall_tage ?? "0"
                }
                Datumsfeld {
                    id: letzte
                    titel: Sprache.t("Letzte Wartung", "Last maintenance")
                    text: Geschaeft.tag(form.s.letzte_wartung)
                }
            }
            Abschnitt {
                titel: Sprache.t("Befehle für die Wartung", "Maintenance commands")
                Schrift {
                    Layout.fillWidth: true
                    text: Sprache.t("Sie laufen über ssh auf dem System, genau so wie du sie schreibst. Ohne Sicherung gibt es kein Update. Schreibe hier keine Passwörter hinein. Beende einen Befehl mit einem Fehler (exit 1), wenn etwas nicht stimmt. Ohne Rückfragen: Es kann niemand antworten.", "They run on the system over ssh exactly as you write them. There is no update without a backup. Do not put passwords here. End a command with an error (exit 1) if something is wrong. No prompts: nobody can answer.")
                    leise: true
                    groesse: Optik.klein
                    wrapMode: Text.Wrap
                }
                Feld {
                    id: sicherung
                    titel: Sprache.t("1. Sicherung", "1. Backup")
                    mehrzeilig: true
                    befehl: true
                    text: form.s.sicherung ?? ""
                }
                Feld {
                    id: update
                    titel: Sprache.t("2. Update", "2. Update")
                    mehrzeilig: true
                    befehl: true
                    text: form.s.aktualisierung ?? ""
                }
                Feld {
                    id: pruefung
                    titel: Sprache.t("3. Prüfung (die Webadresse wird zusätzlich geprüft)", "3. Check (the web address is checked as well)")
                    mehrzeilig: true
                    befehl: true
                    text: form.s.pruefung ?? ""
                }
                Feld {
                    id: rueckweg
                    titel: Sprache.t("Rückweg, wenn etwas schiefgeht", "Rollback if something goes wrong")
                    mehrzeilig: true
                    befehl: true
                    text: form.s.rueckweg ?? ""
                }
                Feld {
                    id: limit
                    titel: Sprache.t("Zeitlimit je Schritt in Minuten", "Time limit per step in minutes")
                    text: form.s.zeitlimit_min ?? "60"
                }
            }
            Feld {
                id: notizen
                titel: Sprache.t("Notizen (nur für dich)", "Notes (only for you)")
                mehrzeilig: true
                text: form.s.notizen ?? ""
            }
        }
    }
}
