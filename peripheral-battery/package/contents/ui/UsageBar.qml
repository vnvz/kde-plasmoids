// Same thin rounded bar as ai-usagebar's UsageBar.qml, so the two panel items
// read as one set.
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: bar

    required property int pct
    property color fillColor: Kirigami.Theme.highlightColor

    readonly property int clampedPct: Math.max(0, Math.min(100, bar.pct))

    implicitHeight: Math.max(Kirigami.Units.smallSpacing,
                             Math.round(Kirigami.Units.gridUnit * 0.22))
    implicitWidth: Kirigami.Units.gridUnit * 4

    // The fill sits inside the faded track on purpose: ai-usagebar does the
    // same, so both bars end up with exactly the same tone.
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Kirigami.Theme.disabledTextColor
        opacity: 0.35

        Rectangle {
            width: Math.round(parent.width * bar.clampedPct / 100)
            height: parent.height
            radius: parent.radius
            color: bar.fillColor

            Behavior on width {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
        }
    }
}
