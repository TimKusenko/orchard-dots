pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Nimmt Mitteilungen an. neu = gerade als Banner zu sehen, verlauf = alles, was noch nicht weggeräumt ist.
Singleton {
    id: wurzel

    readonly property bool ruhe: Einstellungen.wert("mitteilungen.ruhe", false)
    readonly property bool gruppieren: Einstellungen.wert("mitteilungen.gruppieren", true)
    readonly property bool zentraleOffen: Flaechen.offen === "mitteilungen"
    readonly property var verlauf: server.trackedNotifications.values.slice().reverse()
    property var neu: []
    // Wie viele ältere Banner derselben App in einem Banner zusammengefasst sind (nach id).
    property var dazu: ({})
    // Für „jetzt“, „vor 5 Min.“: tickt nur, solange jemand hinsieht.
    property real jetzt: Date.now()
    readonly property int hoechstensNeu: 6

    // Ankunftszeiten überleben ein Neuladen der Oberfläche (die Mitteilungen selbst auch).
    PersistentProperties {
        id: merk
        reloadableId: "orchard-mitteilungen"
        property var zeiten: ({})
    }
    Timer {
        interval: 30000
        repeat: true
        triggeredOnStart: true
        running: wurzel.neu.length > 0 || Flaechen.offen !== ""
        onTriggered: wurzel.jetzt = Date.now()
    }
    // Die Zentrale zeigt alles: was dort gesehen wurde, kommt nicht noch einmal als Banner.
    onZentraleOffenChanged: if (zentraleOffen)
        allesGesehen()

    function zeit(m) {
        return m ? (merk.zeiten[m.id] ?? 0) : 0;
    }
    function wann(m) {
        const t = zeit(m);
        if (!t)
            return "";
        const min = Math.floor((jetzt - t) / 60000);
        if (min < 1)
            return Sprache.t("jetzt", "now");
        if (min < 60)
            return Sprache.t("vor " + min + " Min.", min + " min ago");
        const d = new Date(t);
        if (heute(m))
            return d.toLocaleTimeString(Qt.locale(Sprache.t("de_DE", "en_GB")), "HH:mm");
        return d.toLocaleDateString(Qt.locale(Sprache.t("de_DE", "en_GB")), Sprache.t("d. MMM", "d MMM"));
    }
    // Ohne bekannte Zeit (z. B. von vor dem Neustart des Rechners) zählt es zu heute.
    function heute(m) {
        const t = zeit(m);
        if (!t)
            return true;
        const mitternacht = new Date(jetzt);
        mitternacht.setHours(0, 0, 0, 0);
        return t >= mitternacht.getTime();
    }
    function appName(m) {
        return m?.appName || Sprache.t("System", "System");
    }
    // Wonach zusammengefasst wird: die App.
    function schluessel(m) {
        return (m?.desktopEntry || m?.appName || "system").toLowerCase();
    }
    function verbirg(m) {
        neu = neu.filter(n => n !== m);
        // Flüchtige gehören nicht in den Verlauf.
        if (m && m.transient)
            m.expire();
    }
    function allesGesehen() {
        for (const m of neu.filter(n => n.transient))
            m.expire();
        neu = [];
    }
    function raeumeAuf() {
        for (const m of server.trackedNotifications.values.slice())
            m.dismiss();
    }
    function raeumeGruppeAuf(k) {
        for (const m of server.trackedNotifications.values.slice())
            if (schluessel(m) === k)
                m.dismiss();
    }
    function antworte(m, text) {
        if (!m || text.trim() === "")
            return;
        m.sendInlineReply(text);
        verbirg(m);
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        actionsSupported: true
        imageSupported: true
        inlineReplySupported: true
        persistenceSupported: true
        onNotification: m => {
            m.tracked = true;
            const z = Object.assign({}, merk.zeiten);
            z[m.id] = Date.now();
            merk.zeiten = z;
            wurzel.jetzt = Date.now();
            m.closed.connect(() => {
                wurzel.neu = wurzel.neu.filter(n => n !== m);
            });
            const dringend = m.urgency === NotificationUrgency.Critical;
            // Dringendes kommt immer: leerer Akku oder jemand, der den Bildschirm sieht.
            const zeigen = dringend || Einstellungen.wert("mitteilungen.an", true) && !wurzel.ruhe;
            if (zeigen && !wurzel.zentraleOffen) {
                // Ältere Banner derselben App gehen im neuen auf (bleiben aber in der Zentrale).
                const k = wurzel.schluessel(m);
                const gleich = wurzel.neu.filter(n => wurzel.schluessel(n) === k && !(n.urgency === NotificationUrgency.Critical && !dringend));
                const d = Object.assign({}, wurzel.dazu);
                d[m.id] = gleich.reduce((s, n) => s + 1 + (d[n.id] ?? 0), 0);
                for (const n of gleich)
                    delete d[n.id];
                wurzel.dazu = d;
                const alle = [m].concat(wurzel.neu.filter(n => gleich.indexOf(n) < 0));
                wurzel.neu = alle.slice(0, wurzel.hoechstensNeu);
                alle.slice(wurzel.hoechstensNeu).concat(gleich).filter(n => n.transient).forEach(n => n.expire());
            } else if (m.transient) {
                m.expire();
                return;
            }
            if (zeigen && m.hints["suppress-sound"] !== true)
                Klang.spiele(dringend ? "fehler" : "mitteilung");
            const alle = server.trackedNotifications.values;
            const grenze = Math.max(5, Einstellungen.wert("mitteilungen.verlauf", 50));
            for (let i = 0; i < alle.length - grenze; i++)
                alle[i].expire();
            // Zeiten weggeräumter Mitteilungen vergessen.
            const da = {};
            da[m.id] = merk.zeiten[m.id];
            for (const n of alle)
                if (merk.zeiten[n.id])
                    da[n.id] = merk.zeiten[n.id];
            merk.zeiten = da;
        }
    }
}
