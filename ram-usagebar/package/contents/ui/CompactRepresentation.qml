// Panel cell laid out like ai-usagebar's: dimmed label, value, thin bar.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    required property var applet

    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    hoverEnabled: true

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    Layout.minimumWidth: compact.vertical ? 0 : content.implicitWidth
    Layout.preferredWidth: compact.vertical ? 0 : content.implicitWidth
    Layout.minimumHeight: compact.vertical ? content.implicitHeight : 0
    Layout.preferredHeight: compact.vertical ? content.implicitHeight : 0

    // Captured on press: clicking outside an open popup closes it before the
    // click lands, so without this a click-to-close would reopen it.
    property bool wasExpanded: false
    onPressed: compact.wasExpanded = compact.applet.expanded
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) {
            compact.applet.openSystemMonitor();
            return;
        }
        compact.applet.expanded = !compact.wasExpanded;
    }

    GridLayout {
        id: content
        anchors.centerIn: parent
        flow: compact.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        columnSpacing: Kirigami.Units.smallSpacing
        rowSpacing: Kirigami.Units.smallSpacing

        // Memory-stick glyph instead of the word "RAM": narrower, same dimmed tone.
        Kirigami.Icon {
            source: Qt.resolvedUrl("../icons/ram.svg")
            isMask: true
            color: Kirigami.Theme.textColor
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
            opacity: 0.7
        }

        PlasmaComponents.Label {
            text: compact.applet.sensorsReady ? compact.applet.percent + "%" : "…"
            textFormat: Text.PlainText
            color: compact.applet.valueColor(compact.applet.percent)
        }

        UsageBar {
            visible: Plasmoid.configuration.barWidth > 0   // 0 = minimal: no bar
            pct: compact.applet.percent
            fillColor: compact.applet.severityColor(compact.applet.percent)
            implicitWidth: Kirigami.Units.gridUnit * Plasmoid.configuration.barWidth / 4
        }
    }
}
