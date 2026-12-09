// One totals line, composed like ai-usagebar's UsageRow: label and value on
// top, the bar under them, detail below.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

ColumnLayout {
    id: row

    required property var applet
    required property string label
    required property double usedBytes
    required property double totalBytes
    required property int pct
    property string detail: ""

    spacing: 0

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents.Label {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: row.label
            textFormat: Text.PlainText
        }

        PlasmaComponents.Label {
            font.bold: true
            color: row.applet.valueColor(row.pct)
            text: i18n("%1 / %2", row.applet.formatBytes(row.usedBytes),
                       row.applet.formatBytes(row.totalBytes))
            textFormat: Text.PlainText
        }

        PlasmaComponents.Label {
            opacity: 0.7
            text: row.pct + "%"
            textFormat: Text.PlainText
        }
    }

    UsageBar {
        Layout.fillWidth: true
        Layout.topMargin: Math.round(Kirigami.Units.smallSpacing / 2)
        pct: row.pct
        fillColor: row.applet.severityColor(row.pct)
    }

    PlasmaComponents.Label {
        Layout.fillWidth: true
        visible: text !== ""
        font: Kirigami.Theme.smallFont
        opacity: 0.6
        text: row.detail
        textFormat: Text.PlainText
    }
}
