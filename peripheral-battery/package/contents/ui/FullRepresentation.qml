import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    required property var applet

    Layout.minimumWidth: Kirigami.Units.gridUnit * 16
    Layout.preferredWidth: Kirigami.Units.gridUnit * 18
    Layout.preferredHeight: layout.implicitHeight + Kirigami.Units.largeSpacing * 2

    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing

        // --- mouse ---
        RowLayout {
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Icon {
                source: "input-mouse"
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                RowLayout {
                    PlasmaComponents.Label {
                        text: "Metapanda M1"
                        font.bold: true
                        Layout.fillWidth: true
                    }
                    PlasmaComponents.Label {
                        text: full.applet.hasValue ? full.applet.percent + "%" : "—"
                        color: full.applet.valueColor(full.applet.percent)
                        opacity: full.applet.stale ? 0.5 : 1
                    }
                }
                UsageBar {
                    Layout.fillWidth: true
                    pct: Math.max(0, full.applet.percent)
                    fillColor: full.applet.severityColor(full.applet.percent)
                    opacity: full.applet.stale ? 0.5 : 1
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: 0.7
                    font: Kirigami.Theme.smallFont
                    text: full.applet.mouseStatusText()
                          + (full.applet.millivolts > 0
                             ? " · " + (full.applet.millivolts / 1000).toFixed(2) + " V" : "")
                          + (full.applet.rawPercent >= 0 && full.applet.rawPercent !== full.applet.percent
                             ? " · " + i18n("last reading %1%", full.applet.rawPercent) : "")
                }
            }
        }

        Kirigami.Separator { Layout.fillWidth: true }

        // --- controller ---
        RowLayout {
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Icon {
                source: "input-gamepad"
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
                opacity: full.applet.controllerState === "connected" ? 1 : 0.5
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                PlasmaComponents.Label {
                    text: "8BitDo Ultimate 2"
                    font.bold: true
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: 0.7
                    font: Kirigami.Theme.smallFont
                    text: full.applet.controllerStatusText()
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
