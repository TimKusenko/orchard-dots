//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
// Prüfstand für den Notizen-Editor mit echtem Qt (nur in der Test-VM, siehe notizen_editor_vm.sh):
// spielt Tippen, Enter, Löschen, Formatieren, Rückgängig und Einfügen durch und prüft nach jedem
// Schritt, dass der reine Text des TextEdit genau das Markdown ist. Ausgabe: „OK …“ / „FEHLER …“.
import QtQuick
import Quickshell
import qs.apps.notizen
import "apps/notizen/Editor.js" as E

ShellRoot {
    FloatingWindow {
        implicitWidth: 820
        implicitHeight: 700
        color: "white"
        Flickable {
            id: blatt
            anchors.fill: parent
            contentHeight: ed.height
            Editor {
                id: ed
                x: 20
                width: 760
                height: implicitHeight
                notizPfad: Quickshell.env("NOTIZ_PROBE") || "/tmp/x.md"
                sichtOben: blatt.contentY - 100
                sichtUnten: blatt.contentY + blatt.height + 100
            }
        }
        Timer {
            interval: 600
            running: true
            onTriggered: pruefe.los()
        }
        QtObject {
            id: pruefe
            property int fehler: 0
            function gleich(name, ist, soll) {
                if (JSON.stringify(ist) === JSON.stringify(soll))
                    console.log("OK " + name);
                else {
                    fehler++;
                    console.log("FEHLER " + name + ": " + JSON.stringify(ist) + " statt " + JSON.stringify(soll));
                }
            }
            function stimmt(name) { // Dokument = Markdown?
                gleich(name + " (Dokument = Markdown)", ed._plain(), ed.md);
            }
            // „Tippen“ wie das TextEdit: Zeichen an der Cursorstelle einfügen, dann abgleichen
            function tippe(t) {
                for (const c of t) {
                    const p = ed.flaeche.cursorPosition;
                    if (c === "\n")
                        ed.flaeche.insert(p, "\u2029");
                    else
                        ed.flaeche.insert(p, '<span style="white-space:pre-wrap">' + c.replace(/&/g, "&amp;").replace(/</g, "&lt;") + "</span>");
                    ed.abgleich();
                }
            }
            function loesche(n) { // Rücktaste
                for (let i = 0; i < n; i++) {
                    const p = ed.flaeche.cursorPosition;
                    ed.flaeche.remove(p - 1, p);
                    ed.abgleich();
                }
            }
            function los() {
                const probe = "# Plan\n\nText mit **fett** und [Link](https://a.b).\n- [ ] Aufgabe\n  - Punkt\n1. eins\n> Zitat\n```\ncode **x**\n```\n| A | B |\n| - | - |\n| 1 | 2 |\n---\n\u00a0nbsp\tTab  \n\nEnde";
                ed.setze(probe);
                stimmt("Laden");
                gleich("Laden md", ed.md, probe);
                // Cursor an verschiedene Stellen: Aufdecken darf nichts ändern
                ed.flaeche.forceActiveFocus();
                for (const p of [0, 3, 20, 25, 45, 60, 80, 100, probe.length]) {
                    ed.flaeche.cursorPosition = p + 1;
                    ed._aktiv();
                    stimmt("Cursor bei " + p);
                }
                gleich("nichts geändert durch Cursor", ed.md, probe);
                // Tippen am Ende
                ed.flaeche.cursorPosition = ed.md.length + 1;
                tippe(" und mehr");
                gleich("Tippen", ed.md, probe + " und mehr");
                stimmt("Tippen");
                // Rückgängig fasst Tippen zusammen
                ed.rueckgaengig();
                ed.rueckgaengig();
                gleich("Rückgängig", ed.md, probe);
                stimmt("Rückgängig");
                ed.wiederholen();
                ed.wiederholen();
                gleich("Wiederholen", ed.md, probe + " und mehr");
                // Zeilenumbruch nach Überschrift: neue Zeile ist normaler Text (Absatzformat neu)
                ed.flaeche.cursorPosition = 7;
                tippe("\nNeu");
                gleich("Enter nach Titel", ed.md.split("\n").slice(0, 2), ["# Plan", "Neu"]);
                stimmt("Enter nach Titel");
                gleich("Absatzformat der neuen Zeile", ed._gesetzt[1].indexOf("margin-top:18px") < 0, true);
                // Fett per Befehl, dann zurück
                const vorher = ed.md;
                const i = ed.md.indexOf("Text");
                ed.flaeche.select(i + 1, i + 5);
                ed.format("**");
                gleich("Fett", ed.md.slice(i, i + 8), "**Text**");
                stimmt("Fett");
                gleich("Auswahl bleibt auf dem Wort", ed.md.slice(ed.auswahlVon, ed.auswahlBis), "Text");
                ed.rueckgaengig();
                gleich("Fett rückgängig", ed.md, vorher);
                // Liste per Befehl auf zwei Zeilen
                ed.setze("a\nb");
                ed.flaeche.select(1, 4);
                ed.art("punkt");
                gleich("Liste", ed.md, "- a\n- b");
                stimmt("Liste");
                // Enter in der Liste setzt den Punkt fort (über ersetze), leerer Punkt beendet sie
                ed.flaeche.cursorPosition = ed.md.length + 1;
                ed.ersetze(ed.cursor, ed.cursor, "\n- ");
                gleich("Liste fortgesetzt", ed.md, "- a\n- b\n- ");
                stimmt("Liste fortgesetzt");
                // Rücktaste hinter dem Punkt entfernt den Punkt
                ed.ersetze(ed.anf[2], ed.anf[2] + 2, "");
                gleich("Punkt entfernt", ed.md, "- a\n- b\n");
                stimmt("Punkt entfernt");
                // Codezaun öffnen färbt die folgenden Zeilen um, schließen wieder zurück
                ed.setze("x\n**a**\n**b**");
                ed.flaeche.cursorPosition = ed.anf[1] + 1;
                tippe("```\n");
                stimmt("Zaun auf");
                gleich("Zeilen danach sind Code", ed.info.slice(2).map(x => x.art), ["code", "code"]);
                ed.rueckgaengig();
                ed.rueckgaengig();
                gleich("Zaun rückgängig", ed.md, "x\n**a**\n**b**");
                stimmt("Zaun rückgängig");
                // Löschen über Zeilengrenzen
                ed.setze("# A\n- b\nc");
                ed.flaeche.cursorPosition = ed.anf[1] + 1;
                loesche(1);
                gleich("Zeilen verbunden", ed.md, "# A- b\nc");
                stimmt("Zeilen verbunden");
                // Alles ersetzen und große Einfügung
                ed.setze("eins zwei eins");
                ed.ersetzeAlleTreffer("eins", "drei");
                gleich("Ersetzen", ed.md, "drei zwei drei");
                stimmt("Ersetzen");
                let gross = [];
                for (let k = 0; k < 3000; k++)
                    gross.push(k % 7 === 0 ? "## Abschnitt " + k : k % 3 === 0 ? "- [ ] Aufgabe **" + k + "**" : "Zeile " + k + " mit *etwas* Text und [[Verweis]]");
                const t0 = Date.now();
                ed.setze(gross.join("\n"));
                const t1 = Date.now();
                stimmt("3000 Zeilen");
                ed.flaeche.cursorPosition = ed.anf[1500] + 3;
                const t2 = Date.now();
                tippe("x");
                const t3 = Date.now();
                stimmt("Tippen in großer Notiz");
                console.log("ZEIT laden 3000 Zeilen: " + (t1 - t0) + " ms, ein Zeichen: " + (t3 - t2) + " ms");
                const mess = (name, f) => {
                    const a = Date.now();
                    for (let k = 0; k < 5; k++)
                        f();
                    console.log("ZEIT " + name + ": " + ((Date.now() - a) / 5) + " ms");
                };
                mess("getText", () => ed._plain());
                mess("analysiere", () => E.analysiere(ed.md));
                mess("anfaenge", () => E.anfaenge(ed.md));
                mess("unterschied", () => E.unterschied(ed.md, ed.md + "x"));
                mess("split", () => ed.md.split("\n"));
                mess("Zeile setzen", () => ed._behutsam(() => ed._setzeZeilen(1500, 1500, true)));
                mess("Zeile setzen D", () => ed._behutsam(() => ed._setzeZeilen(1500, 1500, false)));
                mess("deko", () => E.deko(ed.info));
                mess("woerter", () => E.woerter(ed.md));
                mess("aktiv", () => ed._aktiv());
                mess("rect", () => ed.flaeche.positionToRectangle(ed.anf[2900]));
                // --- Welle 7b: Aufklapp-Blöcke, Kürzel, Unterstreichen, Farbe, Blöcke ziehen ---
                const k = "Vor\n<details>\n<summary>Titel</summary>\n\n- a\n- b\n</details>\nNach";
                ed.setze(k);
                stimmt("Aufklapp zu");
                const yz = i => ed.flaeche.positionToRectangle(ed.anf[i] + 1).y;
                gleich("zugeklappt: Inhalt nimmt kaum Platz", yz(7) - yz(2) < 45, true);
                ed.flaeche.forceActiveFocus();
                ed.klappe(2);
                gleich("Aufklappen schreibt open", ed.md.split("\n")[1], "<details open>");
                stimmt("Aufklapp auf");
                gleich("aufgeklappt: Inhalt sichtbar", yz(7) - yz(2) > 60, true);
                ed.klappe(2);
                gleich("Zuklappen", ed.md, k);
                stimmt("Aufklapp wieder zu");
                ed.setze("x");
                ed.flaeche.cursorPosition = 2;
                ed.befehl("aufklapp");
                gleich("neuer Aufklapp-Block", ed.md, "x\n\n<details open>\n<summary></summary>\n\n</details>");
                gleich("Cursor im Titel", ed.cursor, ed.md.indexOf("</summary>"));
                tippe("Mehr");
                gleich("Titel tippen", ed.md.split("\n")[3], "<summary>Mehr</summary>");
                stimmt("Titel tippen");
                gleich("Enter im Titel springt in den Inhalt", ed._sonderEnter(), true);
                tippe("innen");
                gleich("Inhalt getippt", ed.md.split("\n").slice(3, 6), ["<summary>Mehr</summary>", "innen", ""]);
                stimmt("Inhalt getippt");
                ed.setze("");
                ed.flaeche.cursorPosition = 1;
                tippe("[] ");
                gleich("Kürzel [] wird Aufgabe", ed.md, "- [ ] ");
                stimmt("Kürzel");
                ed.setze("```py");
                ed.flaeche.cursorPosition = ed.md.length + 1;
                gleich("Enter auf Codezaun", ed._sonderEnter(), true);
                gleich("Codezaun geschlossen", ed.md, "```py\n\n```");
                stimmt("Codezaun");
                ed.setze("ein Wort");
                ed.flaeche.select(5, 9);
                ed.unterstreiche();
                gleich("Unterstreichen", ed.md, "ein <u>Wort</u>");
                stimmt("Unterstreichen");
                ed.flaeche.select(ed.md.indexOf("Wort") + 1, ed.md.indexOf("Wort") + 5);
                ed.faerbe("farbe", "#e5484d");
                gleich("Färben", ed.md, "ein <u><span style=\"color:#e5484d\">Wort</span></u>");
                stimmt("Färben");
                ed._alt = 4;
                ed.flaeche.cursorPosition = 6; // Stelle 5 im Markdown: mitten in „<u>“
                ed._aktiv();
                gleich("Cursor springt über das Tag", ed.cursor, 7);
                ed.rueckgaengig();
                ed.rueckgaengig();
                gleich("Farbe und Unterstrich rückgängig", ed.md, "ein Wort");
                ed.setze("# T\n- a\n  - a1\n- b");
                ed._ziehe(1, 2, 4);
                gleich("Block ziehen", ed.md, "# T\n- b\n- a\n  - a1");
                stimmt("Block ziehen");
                ed.rueckgaengig();
                gleich("Ziehen rückgängig", ed.md, "# T\n- a\n  - a1\n- b");
                ed.setze("[Rechnung.pdf](Anh%C3%A4nge/Rechnung.pdf)\nText");
                stimmt("Anhang-Zeile");
                gleich("Anhang Art", ed.info[0].art, "datei");
                // Bild: Lage der Bildzeile
                ed.setze("Text\n\n![x](" + (Quickshell.env("BILD_PROBE") || "a.png") + ")\n\nNach dem Bild");
                bildPruefung.start();
            }
        }
        Timer {
            id: bildPruefung
            interval: 1200
            onTriggered: {
                const y = i => ed.flaeche.positionToRectangle(ed.anf[i] + 1).y;
                console.log("BILD y je Zeile: " + [0, 1, 2, 3, 4].map(y).join(", ") + " reserviert=" + JSON.stringify(ed._bildH));
                pruefe.stimmt("Bild");
                // Die leere Zeile vor dem Bild bleibt eine normale Zeile (bekommt nicht den Bildplatz)
                pruefe.gleich("Leerzeile vor dem Bild normal hoch", y(2) - y(1) < 45, true);
                pruefe.gleich("Bildplatz unter der Bildzeile", Math.abs(y(3) - y(2) - (ed._bildH["probe.png"] + 12)) < 8, true);
                console.log(pruefe.fehler === 0 ? "ALLES GUT" : "FEHLER GESAMT " + pruefe.fehler);
                Qt.quit();
            }
        }
    }
}
