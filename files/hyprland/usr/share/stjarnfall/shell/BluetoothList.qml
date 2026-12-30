// The page with Bluetooth devices in the open notch. New ones are added in Blueman
import QtQuick
import Quickshell.Bluetooth

NotchPage {
    id: page
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var devices: [...(adapter?.devices.values ?? [])].filter(d => d.paired || d.connected)
        .sort((a, b) => b.connected - a.connected || a.name.localeCompare(b.name))
    signal add
    width: 320
    height: list.height

    component Label: Text {
        color: "#ffffff"
        textFormat: Text.PlainText
        font.family: "Noto Sans"
        font.pixelSize: 14
        verticalAlignment: Text.AlignVCenter
    }

    Column {
        id: list
        width: parent.width
        spacing: 4
        Label {
            x: 10
            height: 32
            text: "Bluetooth"
            font.bold: true
            font.pixelSize: 16
        }
        Label {
            visible: text !== ""
            x: 10
            bottomPadding: 4
            color: "#99ffffff"
            font.pixelSize: 13
            text: !page.adapter ? "No Bluetooth adapter found" : !page.adapter.enabled ? "Bluetooth is off" : page.devices.length === 0 ? "No devices added yet" : ""
        }
        Repeater {
            model: page.adapter?.enabled ? page.devices : []
            Rectangle {
                id: line
                required property var modelData
                width: list.width
                height: 36
                radius: 11
                color: over.containsMouse ? "#29ffffff" : modelData.connected ? "#1affffff" : "transparent"
                Label {
                    x: 12
                    width: parent.width - state.width - 36
                    height: parent.height
                    elide: Text.ElideRight
                    text: line.modelData.name
                    font.bold: line.modelData.connected
                }
                Label {
                    id: state
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    height: parent.height
                    color: "#80ffffff"
                    font.pixelSize: 12
                    text: line.modelData.state === BluetoothDeviceState.Connecting ? "Connecting…" : line.modelData.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                        : !line.modelData.connected ? "" : line.modelData.batteryAvailable ? `${Math.round(line.modelData.battery * 100)}%` : "Connected"
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: line.modelData.connected ? line.modelData.disconnect() : line.modelData.connect()
                }
            }
        }
        Rectangle {
            visible: page.adapter?.enabled ?? false
            width: parent.width
            height: 36
            radius: 11
            color: more.containsMouse ? "#29ffffff" : "transparent"
            Label {
                x: 12
                height: parent.height
                text: "Add a device"
                color: "#b3ffffff"
            }
            MouseArea {
                id: more
                anchors.fill: parent
                hoverEnabled: true
                onClicked: page.add()
            }
        }
    }
}
