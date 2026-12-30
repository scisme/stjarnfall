// What is playing, in the open notch
import QtQuick
import QtQuick.Effects
import Quickshell.Services.Mpris
import Quickshell.Widgets

ClippingRectangle {
    id: card
    // The one that plays, or else the one that played last
    readonly property var players: Mpris.players.values
    readonly property var playing: players.find(p => p.isPlaying) ?? null
    property var last: null
    onPlayingChanged: if (playing) last = playing
    readonly property var player: playing ?? (players.includes(last) ? last : players.find(p => p.trackTitle) ?? null)
    // Pictures on this computer, and Spotify's own. Nothing else can make us fetch something
    readonly property string picture: /^(file:\/\/\/|https:\/\/i\.scdn\.co\/)/.test(player?.trackArtUrl ?? "") ? player.trackArtUrl : ""
    visible: player !== null
    height: 100
    radius: 20
    color: "#14ffffff"

    component Button: Rectangle {
        id: button
        property string icon
        property bool main: false
        signal pressed
        anchors.verticalCenter: parent.verticalCenter
        width: main ? 40 : 32
        height: width
        radius: width / 2
        color: main ? (over.containsMouse ? "#ffffff" : "#e6ffffff") : over.containsMouse ? "#33ffffff" : "transparent"
        opacity: enabled ? 1 : 0.35
        Text {
            anchors.centerIn: parent
            text: button.icon
            color: button.main ? "#08080c" : "#ffffff"
            font.family: "Symbols Nerd Font"
            font.pixelSize: button.main ? 22 : 20
        }
        MouseArea {
            id: over
            anchors.fill: parent
            hoverEnabled: true
            onClicked: button.pressed()
        }
    }

    Image { // the picture again, blurred, behind everything
        anchors.fill: parent
        visible: cover.status === Image.Ready
        source: card.picture
        sourceSize: Qt.size(64, 64)
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        opacity: 0.3
        layer.enabled: visible
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: 1
            blurMax: 48
            autoPaddingEnabled: false
        }
    }
    ClippingRectangle {
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        width: 72
        height: 72
        radius: 14
        color: "#1fffffff"
        Text {
            anchors.centerIn: parent
            visible: cover.status !== Image.Ready
            text: "\u{f075a}"
            color: "#80ffffff"
            font.family: "Symbols Nerd Font"
            font.pixelSize: 28
        }
        Image {
            id: cover
            anchors.fill: parent
            source: card.picture
            sourceSize: Qt.size(144, 144)
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
        }
    }
    Column {
        x: 100
        width: buttons.x - x - 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Repeater {
            model: [card.player?.identity ?? "", card.player?.trackTitle || "Nothing playing", card.player?.trackArtist ?? ""]
            Text {
                required property string modelData
                required property int index
                visible: text !== ""
                width: parent.width
                elide: Text.ElideRight
                maximumLineCount: 1
                text: modelData
                textFormat: Text.PlainText
                color: index === 1 ? "#ffffff" : "#99ffffff"
                font.family: "Noto Sans"
                font.pixelSize: index === 1 ? 14 : 12
                font.bold: index === 1
            }
        }
    }
    Row {
        id: buttons
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        height: 40
        spacing: 4
        Button {
            icon: "\u{f04ae}"
            enabled: card.player?.canGoPrevious ?? false
            onPressed: card.player.previous()
        }
        Button {
            main: true
            icon: card.player?.isPlaying ? "\u{f03e4}" : "\u{f040a}"
            enabled: card.player?.canTogglePlaying ?? false
            onPressed: card.player.togglePlaying()
        }
        Button {
            icon: "\u{f04ad}"
            enabled: card.player?.canGoNext ?? false
            onPressed: card.player.next()
        }
    }
}
