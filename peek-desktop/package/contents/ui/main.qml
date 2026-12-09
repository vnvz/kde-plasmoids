// A thin strip in the panel corner: a faint divider line, a soft fill on
// hover, and a click toggles KWin's own "Show Desktop" (same as the stock
// applet), so minimised state and restore are handled by KWin.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    // Whole strip width; the divider sits in its middle (Win11-like). With the
    // panel's own end margin this leaves ~equal space clock->line and line->edge.
    readonly property int thickness: 2 * Kirigami.Units.largeSpacing  // 16px at scale 1

    // Shown inline in the panel (like the spacer/separator applets): no popup.
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    toolTipMainText: i18n("Show Desktop")
    toolTipSubText: ""

    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: sourceName => disconnectSource(sourceName)
    }

    function toggle() {
        runner.connectSource("qdbus6 org.kde.kglobalaccel /component/kwin invokeShortcut 'Show Desktop'");
    }

    fullRepresentation: MouseArea {
        id: area
        hoverEnabled: true
        onClicked: root.toggle()

        Layout.minimumWidth: root.vertical ? -1 : root.thickness
        Layout.preferredWidth: root.vertical ? -1 : root.thickness
        Layout.maximumWidth: root.vertical ? -1 : root.thickness
        Layout.minimumHeight: root.vertical ? root.thickness : -1
        Layout.preferredHeight: root.vertical ? root.thickness : -1
        Layout.maximumHeight: root.vertical ? root.thickness : -1

        Rectangle {   // hover/press fill
            anchors.fill: parent
            color: Kirigami.Theme.textColor
            opacity: area.pressed ? 0.16 : (area.containsMouse ? 0.08 : 0)
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }
        Rectangle {   // hairline divider at the inner edge
            color: Kirigami.Theme.textColor
            opacity: area.containsMouse ? 0.45 : 0.22
            width: root.vertical ? parent.width * 0.4 : 1
            height: root.vertical ? 1 : parent.height * 0.4
            // whole pixels, so the 1px line never straddles two columns
            x: root.vertical ? Math.round((parent.width - width) / 2) : Math.floor(parent.width / 2)
            y: root.vertical ? Math.floor(parent.height / 2) : Math.round((parent.height - height) / 2)
        }
    }
}
