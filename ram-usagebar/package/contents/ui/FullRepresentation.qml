// Popup, structured like ai-usagebar's: header, the main usage rows under a
// small caps heading, then the heaviest applications.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

Item {
    id: full

    required property var applet

    // The column drives the height so the popup grows and shrinks with the list.
    readonly property int contentHeight: column.implicitHeight + Kirigami.Units.largeSpacing * 2
    implicitWidth: Kirigami.Units.gridUnit * 20
    implicitHeight: full.contentHeight
    Layout.minimumWidth: Kirigami.Units.gridUnit * 16
    Layout.minimumHeight: full.contentHeight
    Layout.preferredHeight: full.contentHeight
    Layout.maximumHeight: full.contentHeight

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        // --- header --------------------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: "media-flash-memory-stick-symbolic"
                isMask: true
                color: full.applet.failure !== ""
                    ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 3
                    elide: Text.ElideRight
                    text: i18n("Memory")
                    textFormat: Text.PlainText
                }

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    text: i18n("%1 total", full.applet.formatBytes(full.applet.total))
                    textFormat: Text.PlainText
                }
            }

            PlasmaComponents.ToolButton {
                icon.name: "utilities-system-monitor-symbolic"
                display: PlasmaComponents.AbstractButton.IconOnly
                text: i18n("Open System Monitor")
                PlasmaComponents.ToolTip.text: text
                PlasmaComponents.ToolTip.visible: hovered
                PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
                onClicked: {
                    full.applet.openSystemMonitor();
                    full.applet.expanded = false;
                }
            }
        }

        // --- failure -------------------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            visible: full.applet.failure !== ""
            implicitHeight: visible ? failureLabel.implicitHeight + Kirigami.Units.largeSpacing : 0
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.09)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.35)

            PlasmaComponents.Label {
                id: failureLabel
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                wrapMode: Text.WordWrap
                font: Kirigami.Theme.smallFont
                text: full.applet.failure
                textFormat: Text.PlainText
            }
        }

        // --- totals --------------------------------------------------------
        Kirigami.Separator {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
        }

        PlasmaComponents.Label {
            Layout.fillWidth: true
            font: Kirigami.Theme.smallFont
            opacity: 0.6
            text: i18n("USAGE")
            textFormat: Text.PlainText
        }

        TotalRow {
            Layout.fillWidth: true
            applet: full.applet
            label: i18n("RAM")
            usedBytes: full.applet.used
            totalBytes: full.applet.total
            pct: full.applet.percent
            detail: i18n("%1 used · %2 available",
                         full.applet.formatBytes(full.applet.used),
                         full.applet.formatBytes(full.applet.available))
        }

        TotalRow {
            Layout.fillWidth: true
            visible: full.applet.swapTotal > 0
            applet: full.applet
            label: i18n("Swap")
            usedBytes: full.applet.swapUsed
            totalBytes: full.applet.swapTotal
            pct: full.applet.swapPercent
            detail: i18n("%1 used of %2",
                         full.applet.formatBytes(full.applet.swapUsed),
                         full.applet.formatBytes(full.applet.swapTotal))
        }

        // --- top apps ------------------------------------------------------
        Kirigami.Separator {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
        }

        PlasmaComponents.Label {
            Layout.fillWidth: true
            font: Kirigami.Theme.smallFont
            opacity: 0.6
            text: i18n("TOP APPS")
            textFormat: Text.PlainText
        }

        PlasmaComponents.Label {
            Layout.fillWidth: true
            visible: full.applet.apps.length === 0
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.6
            text: i18n("Loading…")
            textFormat: Text.PlainText
        }

        Repeater {
            model: full.applet.apps

            RowLayout {
                id: appRow
                required property var modelData

                Layout.fillWidth: true
                Layout.topMargin: Math.round(Kirigami.Units.smallSpacing / 2)
                spacing: Kirigami.Units.smallSpacing * 2

                Kirigami.Icon {
                    source: appRow.modelData.icon || "application-x-executable"
                    fallback: "application-x-executable"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(Kirigami.Units.smallSpacing / 2)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaComponents.Label {
                            text: appRow.modelData.name
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        PlasmaComponents.Label {
                            visible: appRow.modelData.processes > 1
                            font: Kirigami.Theme.smallFont
                            opacity: 0.5
                            text: "×" + appRow.modelData.processes
                            textFormat: Text.PlainText
                        }

                        PlasmaComponents.Label {
                            font.bold: true
                            text: full.applet.formatBytes(appRow.modelData.bytes)
                            textFormat: Text.PlainText
                        }
                    }

                    // Share of physical RAM, so rows compare at a glance.
                    UsageBar {
                        Layout.fillWidth: true
                        implicitHeight: Math.max(2, Math.round(Kirigami.Units.gridUnit * 0.15))
                        pct: full.applet.total > 0
                            ? Math.max(1, Math.round(100 * appRow.modelData.bytes / full.applet.total)) : 0
                    }
                }
            }
        }
    }
}
