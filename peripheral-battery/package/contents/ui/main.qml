pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // --- state -------------------------------------------------------------
    // mouseState: "unknown" | "ok" | "asleep" | "absent" | "noaccess" | "error"
    property string mouseState: "unknown"
    property int percent: Plasmoid.configuration.lastPercent  // smoothed (median of recent readings)
    property int rawPercent: -1
    property int millivolts: 0
    property bool wired: false
    property var history: []            // last few raw percents
    readonly property int historySize: 5
    property date lastSeen: new Date(0)

    // controllerState: "connected" (X-input link up) | "idle" | "absent"
    property string controllerState: "absent"
    property string failure: ""

    readonly property bool hasValue: root.percent >= 0
    readonly property bool stale: root.mouseState !== "ok"

    function median(values) {
        const s = values.slice().sort((a, b) => a - b);
        const m = Math.floor(s.length / 2);
        return s.length % 2 ? s[m] : Math.round((s[m - 1] + s[m]) / 2);
    }

    function severityColor(pct) {
        if (pct <= 10)
            return Kirigami.Theme.negativeTextColor;
        if (pct <= 25)
            return Kirigami.Theme.neutralTextColor;
        return Kirigami.Theme.highlightColor;
    }

    function valueColor(pct) {
        return pct >= 0 && pct <= 25 ? root.severityColor(pct) : Kirigami.Theme.textColor;
    }

    function mouseStatusText() {
        switch (root.mouseState) {
        case "ok": return root.wired ? i18n("Charging over cable") : i18n("2.4G receiver");
        case "asleep": return i18n("Asleep or off — last known value");
        case "absent": return i18n("Receiver not plugged in");
        case "noaccess": return i18n("No permission on the receiver (udev rule missing)");
        case "error": return root.failure;
        default: return i18n("Reading…");
        }
    }

    function controllerStatusText() {
        switch (root.controllerState) {
        case "connected": return i18n("Connected (X-input) · battery not exposed");
        case "idle": return i18n("Off — dongle idle");
        default: return i18n("Dongle not plugged in");
        }
    }

    // --- applet plumbing ---------------------------------------------------
    Plasmoid.icon: "input-mouse"
    switchWidth: Kirigami.Units.gridUnit * 12
    switchHeight: Kirigami.Units.gridUnit * 6

    compactRepresentation: CompactRepresentation { applet: root }
    fullRepresentation: FullRepresentation { applet: root }

    toolTipMainText: root.hasValue ? i18n("Mouse %1%", root.percent) : i18n("Mouse")
    toolTipSubText: root.mouseStatusText() + "\n" + i18n("8BitDo: %1", root.controllerStatusText())

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Refresh now")
            icon.name: "view-refresh"
            onTriggered: root.refresh()
        }
    ]

    // --- data --------------------------------------------------------------
    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../bin/peripheral-battery-helper").toString().replace(/^file:\/\//, ""))

    function shellQuote(s) {
        return "'" + s.replace(/'/g, "'\\''") + "'";
    }

    Plasma5Support.DataSource {
        id: reader
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            // One-shot: the source name is the command and would otherwise
            // keep re-running on the engine's own interval.
            disconnectSource(sourceName);
            root.consume(data);
        }
    }

    function refresh() {
        const cmd = root.shellQuote(root.helperPath);
        if (reader.connectedSources.indexOf(cmd) === -1)
            reader.connectSource(cmd);
    }

    function consume(data) {
        let parsed = null;
        try {
            parsed = JSON.parse(data["stdout"] || "");
        } catch (e) {
            parsed = null;
        }
        if (!parsed || !parsed.mouse) {
            const err = (data["stderr"] || "").trim();
            root.mouseState = "error";
            root.failure = i18n("Helper failed") + (err ? ": " + err.substring(0, 200) : "");
            return;
        }
        root.failure = "";
        root.controllerState = parsed.controller ? parsed.controller.state : "absent";

        const m = parsed.mouse;
        root.mouseState = m.state;
        if (m.state !== "ok")
            return;  // keep the last value, shown dimmed

        // A cable swap makes the gauge jump; start the median over.
        if (m.wired !== root.wired)
            root.history = [];
        root.wired = m.wired;
        root.rawPercent = m.percent;
        root.millivolts = m.millivolts;
        root.lastSeen = new Date();
        const h = root.history.concat([m.percent]);
        root.history = h.slice(Math.max(0, h.length - root.historySize));
        root.percent = root.median(root.history);
        Plasmoid.configuration.lastPercent = root.percent;
    }

    Timer {
        interval: Math.max(10, Plasmoid.configuration.interval) * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // While there is no fresh reading (startup, mouse asleep) ask again every
    // few seconds instead of waiting for the next minute; the query is tiny.
    Timer {
        interval: 5000
        running: root.mouseState !== "ok" && root.mouseState !== "absent"
                 && root.mouseState !== "noaccess"
        repeat: true
        onTriggered: root.refresh()
    }

    onExpandedChanged: if (root.expanded) root.refresh()
}
