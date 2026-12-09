// Panel cell matching RAM Usage Bar: dimmed label, value, thin bar, plus a
// small gamepad glyph while the 8BitDo is linked.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    required property var applet

    hoverEnabled: true
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    Layout.minimumWidth: compact.vertical ? 0 : content.implicitWidth
    Layout.preferredWidth: compact.vertical ? 0 : content.implicitWidth
    Layout.minimumHeight: compact.vertical ? content.implicitHeight : 0
    Layout.preferredHeight: compact.vertical ? content.implicitHeight : 0

    property bool wasExpanded: false
    onPressed: compact.wasExpanded = compact.applet.expanded
    onClicked: compact.applet.expanded = !compact.wasExpanded

    GridLayout {
        id: content
        anchors.centerIn: parent
        flow: compact.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        columnSpacing: Kirigami.Units.smallSpacing
        rowSpacing: Kirigami.Units.smallSpacing

        // A small glyph instead of the word "Mouse" keeps the cell narrow.
        Kirigami.Icon {
            // Hand-drawn filled glyph matching RAM Usage Bar / AI Usage Bar icons.
            source: Qt.resolvedUrl("../icons/mouse.svg")
            isMask: true
            color: Kirigami.Theme.textColor
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
            opacity: 0.7
        }

        PlasmaComponents.Label {
            text: (compact.applet.hasValue ? compact.applet.percent + "%" : "—")
                  + (compact.applet.wired && !compact.applet.stale ? "⚡" : "")
            textFormat: Text.PlainText
            color: compact.applet.valueColor(compact.applet.percent)
            opacity: compact.applet.stale ? 0.5 : 1
        }

        UsageBar {
            visible: Plasmoid.configuration.barWidth > 0
            pct: Math.max(0, compact.applet.percent)
            fillColor: compact.applet.severityColor(compact.applet.percent)
            opacity: compact.applet.stale ? 0.5 : 1
            implicitWidth: Kirigami.Units.gridUnit * Plasmoid.configuration.barWidth / 4
        }

        Kirigami.Icon {
            visible: compact.applet.controllerState === "connected"
            source: "input-gamepad-symbolic"
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
            opacity: 0.8
        }
    }
}
