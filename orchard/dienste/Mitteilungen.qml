pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Nimmt Mitteilungen an. neu = gerade eingeblendet, verlauf = alles, was noch nicht weggeräumt ist.
Singleton {
    id: wurzel

    readonly property bool ruhe: Einstellungen.wert("mitteilungen.ruhe", false)
    readonly property var verlauf: server.trackedNotifications.values.slice().reverse()
    property var neu: []

    function verbirg(m) {
        neu = neu.filter(n => n !== m);
        // Flüchtige gehören nicht in den Verlauf.
        if (m && m.transient)
            m.expire();
    }
    function raeumeAuf() {
        for (const m of server.trackedNotifications.values.slice())
            m.dismiss();
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: m => {
            m.tracked = true;
            m.closed.connect(() => wurzel.neu = wurzel.neu.filter(n => n !== m));
            const dringend = m.urgency === NotificationUrgency.Critical;
            // Dringendes kommt immer: leerer Akku oder jemand, der den Bildschirm sieht.
            if (dringend || Einstellungen.wert("mitteilungen.an", true) && !wurzel.ruhe) {
                const alle = [m].concat(wurzel.neu);
                wurzel.neu = alle.slice(0, 4);
                if (m.hints["suppress-sound"] !== true)
                    Klang.spiele(dringend ? "fehler" : "mitteilung");
                alle.slice(4).filter(n => n.transient).forEach(n => n.expire());
            } else if (m.transient) {
                m.expire();
                return;
            }
            const alle = server.trackedNotifications.values;
            const grenze = Math.max(5, Einstellungen.wert("mitteilungen.verlauf", 50));
            for (let i = 0; i < alle.length - grenze; i++)
                alle[i].expire();
        }
    }
}
