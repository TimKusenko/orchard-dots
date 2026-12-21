import QtQuick
import qs.dienste
import qs.apps.assistent

// Einrichten in der Fläche: derselbe geführte Ablauf wie in der App.
Einrichtung {
    id: wurzel

    property bool wartet: false // im Feld steht schon eine Frage

    breite: 460
    hinweis: wartet && !Ki.bereit ? Sprache.t("Deine Frage bleibt unten stehen und geht erst weg, wenn du hier fertig bist und sendest.", "Your question stays below and only leaves once you are done here and press send.") : ""
}
