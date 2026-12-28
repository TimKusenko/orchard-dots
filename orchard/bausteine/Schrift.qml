import QtQuick
import Quickshell
import qs.dienste

// Text in allen Programmen. Typo-Skala über `stufe` (aus der Grundgröße in Einstellungen → Schrift abgeleitet):
//   grosstitel  Grundgröße + 13, fett       – große Zahl/Begrüßung oben auf einer Seite
//   titel       Grundgröße + 7,  fett       – Seitentitel, Kopf der Seitenleiste
//   ueberschrift Grundgröße + 4, halbfett   – Werkzeugleiste, Kartenkopf, Leerzustand
//   abschnitt   klein, halbfett, leise      – Gruppen in Listen und Seitenleisten („Favoriten“)
//   text        Grundgröße                  – Fließtext (Vorgabe)
//   klein       klein, leise                – Nebenangaben
// Eine eigene `groesse` oder `font.weight` geht immer vor. Große Schrift rückt etwas enger zusammen,
// wie in gutem Satz üblich – sie wirkt sonst locker und breit.
Text {
    // Ohne Objekt je Text (es gibt Tausende davon): schlichte Vergleiche, „text“ zuerst.
    property string stufe: "text"
    property bool leise: stufe === "abschnitt" || stufe === "klein"
    property int groesse: stufe === "text" ? Optik.gross : stufe === "titel" ? Optik.gross + 7 : stufe === "ueberschrift" ? Optik.gross + 4 : stufe === "grosstitel" ? Optik.gross + 13 : Optik.klein
    color: leise ? Optik.leise : Optik.text
    // Große Titel in der Überschriften-Schrift (Einstellungen → Schrift).
    font.family: groesse >= Math.max(18, Optik.gross + 5) ? Optik.schriftKopf : Optik.schrift
    font.pixelSize: groesse
    font.weight: stufe === "text" || stufe === "klein" ? Font.Normal : stufe === "titel" || stufe === "grosstitel" ? Font.Bold : Font.DemiBold
    font.letterSpacing: groesse >= 20 ? -Math.min(1, Math.round(groesse * 0.2) / 10) : stufe === "abschnitt" ? 0.2 : 0
    elide: Text.ElideRight
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
    // Vergrößerte Fenster brauchen Umrisse, sonst wird die Schrift unscharf.
    renderType: QsWindow.window?.skaliert ? Text.CurveRendering : Text.NativeRendering
}
