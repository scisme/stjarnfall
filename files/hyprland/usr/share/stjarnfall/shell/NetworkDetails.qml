// The advanced settings of a connection, in the Wi-Fi page: a fixed address, other DNS servers, and for Wi-Fi the band and
// the access point. Nothing changes until "Apply". wifi-helper carries it out, and goes back when it doesn't connect
import QtQuick

Column {
    id: details
    required property var wifi // the page, which talks to the helper
    readonly property var links: wifi.state.links ?? []
    property string uuid: ""
    readonly property var link: links.find(l => l.uuid === uuid) ?? null
    signal back
    spacing: 10

    // What is chosen here
    property bool fixed: false
    property string band: ""
    property string point: ""
    readonly property var wish: ({ fixed: fixed, address: address.text.trim(), gateway: gateway.text.trim(), dns: dns.text.trim(), band: band, point: point })
    property string before: "" // the same, as it was when the page opened
    readonly property bool changed: link !== null && JSON.stringify(wish) !== before

    function load(id) {
        uuid = id;
        fixed = link?.fixed ?? false;
        address.text = link?.address ?? "";
        gateway.text = link?.gateway ?? "";
        dns.text = link?.dns ?? "";
        band = link?.band ?? "";
        point = link?.point ?? "";
        before = JSON.stringify(wish);
    }
    function start() {
        load(links[0]?.uuid ?? "");
    }
    function apply() {
        if (changed && !wifi.state.busy)
            wifi.send(Object.assign({ do: "change", uuid: uuid }, wish));
    }
    onLinkChanged: if (!link && links.length > 0) start() // it was replaced by another connection
    Connections {
        target: details.wifi
        function onChanged() { // the settings are in use now
            details.load(details.uuid);
        }
    }

    component Label: Text {
        color: "#ffffff"
        textFormat: Text.PlainText
        font.family: "Noto Sans"
        font.pixelSize: 13
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    component Card: Rectangle {
        default property alias content: inside.data
        width: details.width
        height: inside.height + 20
        radius: 16
        color: "#14ffffff"
        Column {
            id: inside
            x: 12
            y: 10
            width: parent.width - 24
            spacing: 8
        }
    }
    component Choice: Row { // a few options next to each other
        id: choice
        property var options: [] // { text, value }
        property var value
        signal chosen(var value)
        width: parent.width
        height: 32
        spacing: 4
        Repeater {
            model: choice.options
            Rectangle {
                id: option
                required property var modelData
                readonly property bool on: modelData.value === choice.value
                width: (choice.width - choice.spacing * (choice.options.length - 1)) / choice.options.length
                height: 32
                radius: 11
                color: on ? "#ffffff" : over.containsMouse ? "#33ffffff" : "#1affffff"
                Label {
                    anchors.centerIn: parent
                    text: option.modelData.text
                    color: option.on ? "#08080c" : "#ffffff"
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: choice.chosen(option.modelData.value)
                }
            }
        }
    }
    component Field: Item {
        id: field
        property string name
        property string hint: ""
        property alias text: input.text
        property alias input: input
        width: parent.width
        height: 32
        Label {
            height: parent.height
            text: field.name
            color: "#99ffffff"
        }
        Rectangle {
            x: 78
            width: parent.width - x
            height: parent.height
            radius: 11
            color: field.enabled ? "#1affffff" : "transparent"
            border.width: input.activeFocus ? 1 : 0
            border.color: "#66ffffff"
            Label {
                x: 10
                height: parent.height
                visible: input.text === ""
                text: field.hint
                color: "#66ffffff"
            }
            TextInput {
                id: input
                x: 10
                width: parent.width - 20
                height: parent.height
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                maximumLength: 200
                color: field.enabled ? "#ffffff" : "#b3ffffff"
                selectionColor: "#66ffffff"
                font.family: "Noto Sans"
                font.pixelSize: 13
                activeFocusOnTab: true
                onAccepted: details.apply()
            }
        }
    }

    Item {
        width: parent.width
        height: 32
        Label {
            x: 10
            width: parent.width - 20
            height: parent.height
            text: details.link?.name ?? "Not connected"
            font.bold: true
            font.pixelSize: 16
        }
    }
    Choice {
        visible: details.links.length > 1
        options: details.links.map(l => ({ text: l.kind === "wired" ? "Wired" : "Wi-Fi", value: l.uuid }))
        value: details.uuid
        onChosen: value => details.load(value)
    }
    Label {
        x: 10
        width: parent.width - 20
        visible: text !== ""
        text: details.link?.facts ?? ""
        color: "#99ffffff"
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }

    Card {
        visible: details.link !== null
        Label {
            text: "IP address"
            font.bold: true
        }
        Choice {
            options: [{ text: "Automatic", value: false }, { text: "Fixed", value: true }]
            value: details.fixed
            onChosen: value => {
                details.fixed = value;
                if (value)
                    address.input.forceActiveFocus();
            }
        }
        Field {
            id: address
            enabled: details.fixed
            name: "Address"
            hint: "192.168.1.50/24"
        }
        Field {
            id: gateway
            enabled: details.fixed
            name: "Gateway"
            hint: "192.168.1.1"
        }
        Field {
            id: dns
            name: "DNS"
            hint: details.fixed ? "1.1.1.1, 9.9.9.9" : "Automatic"
        }
    }
    Card {
        visible: details.link?.kind === "wifi"
        Label {
            text: "Band"
            font.bold: true
        }
        Choice {
            options: [{ text: "Any", value: "" }, ...(details.link?.bands ?? []).map(b => ({ text: `${b} GHz`, value: b }))]
            value: details.band
            onChosen: value => {
                details.band = value;
                details.point = "";
            }
        }
        Label {
            text: "Access point"
            font.bold: true
        }
        Column {
            width: parent.width
            Repeater {
                model: [{ id: "", channel: 0 }, ...(details.link?.points ?? []).filter(p => !details.band || p.band === details.band)].slice(0, 7)
                Rectangle {
                    id: row
                    required property var modelData
                    width: parent.width
                    height: 32
                    radius: 11
                    color: overRow.containsMouse ? "#29ffffff" : details.point === modelData.id ? "#1affffff" : "transparent"
                    Label {
                        x: 10
                        height: parent.height
                        text: row.modelData.id ? `Channel ${row.modelData.channel}  ·  ${row.modelData.band} GHz` : "The best one"
                    }
                    Label {
                        anchors.right: parent.right
                        anchors.rightMargin: details.point === row.modelData.id ? 34 : 10
                        height: parent.height
                        text: row.modelData.id ? (row.modelData.here ? "In use  ·  " : "") + `${row.modelData.strength}%` : ""
                        color: "#99ffffff"
                        font.pixelSize: 12
                    }
                    Text {
                        visible: details.point === row.modelData.id
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{f012c}"
                        color: "#ffffff"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 16
                    }
                    MouseArea {
                        id: overRow
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: details.point = row.modelData.id
                    }
                }
            }
        }
        Label {
            width: parent.width
            text: "Your router decides which channels it uses"
            color: "#80ffffff"
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }
    }
    Label {
        visible: text !== ""
        x: 10
        width: parent.width - 20
        wrapMode: Text.Wrap
        maximumLineCount: 3
        text: details.wifi.state.message
        color: details.wifi.state.error ? "#ff8fa3" : "#99ffffff"
    }
    Item {
        width: parent.width
        height: 34
        AssistantButton {
            text: "More settings"
            onClicked: details.wifi.send({ do: "editor", uuid: details.uuid })
        }
        AssistantButton {
            anchors.right: parent.right
            visible: details.changed
            enabled: !details.wifi.state.busy
            opacity: enabled ? 1 : 0.4
            strong: true
            text: "Apply"
            onClicked: details.apply()
        }
    }
}
