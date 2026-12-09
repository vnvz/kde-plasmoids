pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors

PlasmoidItem {
    id: root

    // --- state -------------------------------------------------------------
    // Totals come from ksystemstats, the daemon Plasma's own monitors read:
    // no process is spawned for the panel at all. "free" there is
    // MemAvailable, and used = total - available.
    readonly property int sensorRate: Math.max(1, Plasmoid.configuration.interval) * 1000

    Sensors.Sensor { id: totalSensor; sensorId: "memory/physical/total"; updateRateLimit: root.sensorRate }
    Sensors.Sensor { id: usedSensor; sensorId: "memory/physical/used"; updateRateLimit: root.sensorRate }
    Sensors.Sensor { id: freeSensor; sensorId: "memory/physical/free"; updateRateLimit: root.sensorRate }
    Sensors.Sensor { id: swapTotalSensor; sensorId: "memory/swap/total"; updateRateLimit: root.sensorRate }
    Sensors.Sensor { id: swapUsedSensor; sensorId: "memory/swap/used"; updateRateLimit: root.sensorRate }

    readonly property double total: Number(totalSensor.value) || 0
    readonly property double used: Number(usedSensor.value) || 0
    readonly property double available: Number(freeSensor.value) || 0
    readonly property double swapTotal: Number(swapTotalSensor.value) || 0
    readonly property double swapUsed: Number(swapUsedSensor.value) || 0
    readonly property bool sensorsReady: totalSensor.status === Sensors.Sensor.Ready

    // The app list is the only thing that needs the helper, and only while
    // the popup is open.
    property var apps: []
    property string failure: ""

    readonly property int percent: root.total > 0 ? Math.round(100 * root.used / root.total) : 0
    readonly property int swapPercent: root.swapTotal > 0
        ? Math.round(100 * root.swapUsed / root.swapTotal) : 0

    // Same idea as ai-usagebar's theme mode: accent while healthy, colour only
    // once memory gets tight.
    function severityColor(pct) {
        if (pct >= 90)
            return Kirigami.Theme.negativeTextColor;
        if (pct >= 80)
            return Kirigami.Theme.neutralTextColor;
        return Kirigami.Theme.highlightColor;
    }

    function valueColor(pct) {
        return pct >= 80 ? root.severityColor(pct) : Kirigami.Theme.textColor;
    }

    function formatBytes(bytes) {
        const gib = bytes / 1073741824;
        if (gib >= 10)
            return i18n("%1 GiB", gib.toFixed(0));
        if (gib >= 1)
            return i18n("%1 GiB", gib.toFixed(1));
        return i18n("%1 MiB", Math.round(bytes / 1048576));
    }

    // --- applet plumbing ---------------------------------------------------
    Plasmoid.icon: "memory"

    switchWidth: Kirigami.Units.gridUnit * 12
    switchHeight: Kirigami.Units.gridUnit * 10

    compactRepresentation: CompactRepresentation { applet: root }
    fullRepresentation: FullRepresentation { applet: root }

    toolTipMainText: i18n("RAM %1%", root.percent)
    toolTipSubText: root.failure !== "" ? root.failure
        : i18n("%1 used of %2 · %3 available",
               root.formatBytes(root.used), root.formatBytes(root.total),
               root.formatBytes(root.available))

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Open System Monitor")
            icon.name: "utilities-system-monitor"
            onTriggered: root.openSystemMonitor()
        }
    ]

    // --- data --------------------------------------------------------------
    // Rust binary reading /proc; source in helper/ at the repo root, built by
    // ./install.sh into ../bin.
    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../bin/ram-usagebar-helper").toString().replace(/^file:\/\//, ""))

    function shellQuote(s) {
        return "'" + s.replace(/'/g, "'\\''") + "'";
    }

    readonly property string command: root.shellQuote(root.helperPath)
        + " " + Plasmoid.configuration.appCount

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

        function exec(cmd) {
            if (connectedSources.indexOf(cmd) === -1)
                connectSource(cmd);
        }
    }

    Plasma5Support.DataSource {
        id: launcher
        engine: "executable"
        connectedSources: []
        onNewData: sourceName => disconnectSource(sourceName)
    }

    function refresh() {
        reader.exec(root.command);
    }

    function openSystemMonitor() {
        launcher.connectSource("plasma-systemmonitor");
    }

    function consume(data) {
        let parsed = null;
        try {
            parsed = JSON.parse(data["stdout"] || "");
        } catch (e) {
            parsed = null;
        }
        if (!parsed || !Array.isArray(parsed.apps)) {
            const err = (data["stderr"] || "").trim();
            root.failure = i18n("RAM helper failed") + (err ? "\n" + err.substring(0, 300) : "");
            return;
        }
        root.failure = "";
        root.apps = parsed.apps;
    }

    // Opening the popup should show the list right away, not one tick later.
    onExpandedChanged: if (root.expanded) root.refresh()

    Timer {
        interval: Math.max(1, Plasmoid.configuration.interval) * 1000
        running: root.expanded
        repeat: true
        onTriggered: root.refresh()
    }
}
