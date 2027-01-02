// The pages with settings in the open notch: a list, and one page for each line in it
import QtQuick
import Quickshell.Services.Pipewire

NotchPage {
    id: view
    required property var settings
    required property string page
    signal opened(string page)
    signal run(string command)
    readonly property var pages: ["settings", "wallpaper", "screen", "input", "sound", "idle"]
    width: 380
    height: content.item?.height ?? 0
    current: pages.includes(page)
    readonly property var now: settings.now
    readonly property int tallest: 640

    function minutes(list) {
        return list.map(m => ({ text: m === 0 ? "Never" : m < 60 ? `${m} min` : m === 60 ? "1 hour" : `${m / 60} hours`, value: m }));
    }

    component Title: Text {
        x: 10
        height: 32
        verticalAlignment: Text.AlignVCenter
        color: "#ffffff"
        font.family: "Noto Sans"
        font.pixelSize: 16
        font.bold: true
    }
    component Note: Text {
        x: 10
        width: parent.width - 20
        visible: text !== ""
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
        textFormat: Text.PlainText
        color: "#99ffffff"
        font.family: "Noto Sans"
        font.pixelSize: 12
    }
    component Page: Column {
        width: view.width
        spacing: 10
    }

    Loader {
        id: content
        width: parent.width
        active: view.visible
        property string last: "settings" // keeps showing it while the notch closes
        readonly property string wanted: view.page
        onWantedChanged: if (view.pages.includes(wanted)) last = wanted
        Component.onCompleted: if (view.pages.includes(wanted)) last = wanted
        sourceComponent: ({ settings: list, wallpaper: wallpaper, screen: screen, input: input, sound: sound, idle: idle })[last]
    }

    Component {
        id: list
        Page {
            spacing: 2
            Title { text: "Settings" }
            Repeater {
                model: [
                    { page: "wallpaper", icon: "\u{f02e9}", name: "Wallpaper" },
                    { page: "screen", icon: "\u{f0379}", name: "Screen and night light" },
                    { page: "input", icon: "\u{f030c}", name: "Mouse and keyboard" },
                    { page: "sound", icon: "\u{f057e}", name: "Sound" },
                    { page: "wifi", icon: "\u{f0928}", name: "Network" },
                    { page: "idle", icon: "\u{f033e}", name: "Lock and sleep" }
                ]
                SettingRow {
                    required property var modelData
                    height: 40
                    icon: modelData.icon
                    name: modelData.name
                    more: true
                    onClicked: view.opened(modelData.page)
                }
            }
        }
    }

    Component {
        id: wallpaper
        Page {
            Title { text: "Wallpaper" }
            GridView {
                id: pictures
                width: parent.width
                height: Math.min(Math.ceil(count / 2), 4) * cellHeight
                cellWidth: Math.floor(width / 2)
                cellHeight: 112
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: view.settings.state.wallpapers
                delegate: Item {
                    id: picture
                    required property string modelData
                    readonly property bool chosen: modelData === view.now.wallpaper
                    width: pictures.cellWidth
                    height: pictures.cellHeight
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: 14
                        color: "#14ffffff"
                        border.width: picture.chosen ? 2 : overPicture.containsMouse ? 1 : 0
                        border.color: picture.chosen ? "#ffffff" : "#80ffffff"
                        Image {
                            anchors.fill: parent
                            anchors.margins: 5
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(360, 0)
                            source: "file://" + (picture.modelData || "/usr/share/backgrounds/stjarnfall.jpg").split("/").map(encodeURIComponent).join("/")
                        }
                        MouseArea {
                            id: overPicture
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: view.settings.send({ do: "wallpaper", path: picture.modelData })
                        }
                    }
                }
            }
            AssistantButton {
                icon: "\u{f0415}"
                text: "Add a picture"
                onClicked: view.settings.send({ do: "add" })
            }
            Note { text: "Also on the lock screen. Pictures are kept in Pictures/Wallpapers" }
            Note {
                text: view.settings.state.message
                color: "#ff8fa3"
            }
        }
    }

    Component {
        id: screen
        Page {
            id: screenPage
            property int shown: 0
            readonly property var it: view.settings.state.screens[shown] ?? null
            readonly property var size: it?.sizes.find(s => s.name === it.size) ?? null
            readonly property bool trying: view.settings.state.trial !== ""
            readonly property int vrr: view.now.screens[it?.id]?.vrr ?? 0
            function change(size, rate, scale, vrr) {
                const near = (list, value, of) => list.reduce((best, x) => Math.abs(of(x) - value) < Math.abs(of(best) - value) ? x : best, list[0]);
                view.settings.send({ do: "screen", id: it.id, mode: near(size.rates, rate, r => r.rate).mode, scale: near(size.scales, scale, s => s), vrr: vrr });
            }
            Title { text: "Screen" }
            Card { // after a change, until it's confirmed
                width: parent.width
                visible: screenPage.trying
                color: "#33ffffff"
                title: "Does it look right?"
                Text {
                    text: `It goes back by itself in ${view.settings.state.left} seconds`
                    color: "#ccffffff"
                    font.family: "Noto Sans"
                    font.pixelSize: 13
                }
                Row {
                    spacing: 8
                    AssistantButton {
                        text: "Go back"
                        onClicked: view.settings.send({ do: "revert" })
                    }
                    AssistantButton {
                        strong: true
                        text: "Keep it"
                        onClicked: view.settings.send({ do: "keep" })
                    }
                }
            }
            Choice {
                visible: view.settings.state.screens.length > 1 && !screenPage.trying
                options: view.settings.state.screens.map((s, i) => ({ text: s.name, value: i }))
                value: screenPage.shown
                onChosen: value => screenPage.shown = value
            }
            Card {
                width: parent.width
                visible: screenPage.it !== null && !screenPage.trying
                title: screenPage.it?.name ?? ""
                SettingRow {
                    name: "Resolution"
                    steps: [...(screenPage.it?.sizes ?? [])].reverse().map(s => ({ text: s.name.replace(" x ", " × "), value: s.name }))
                    value: screenPage.it?.size
                    onStepped: value => screenPage.change(screenPage.it.sizes.find(s => s.name === value), screenPage.it.rate, screenPage.it.scale, screenPage.vrr)
                }
                SettingRow {
                    name: "Refresh rate"
                    steps: [...(screenPage.size?.rates ?? [])].reverse().map(r => ({ text: `${r.rate} Hz`, value: r.rate }))
                    value: screenPage.it?.rate
                    onStepped: value => screenPage.change(screenPage.size, value, screenPage.it.scale, screenPage.vrr)
                }
                SettingRow {
                    name: "Size of everything"
                    steps: (screenPage.size?.scales ?? []).map(s => ({ text: `${Math.round(s * 100)}%`, value: s }))
                    value: screenPage.it?.scale
                    onStepped: value => screenPage.change(screenPage.size, screenPage.it.rate, value, screenPage.vrr)
                }
                SettingRow {
                    name: "Variable refresh rate"
                    steps: [{ text: "Off", value: 0 }, { text: "In games", value: 2 }, { text: "Always", value: 1 }]
                    value: screenPage.vrr
                    onStepped: value => screenPage.change(screenPage.size, screenPage.it.rate, screenPage.it.scale, value)
                }
            }
            Note {
                text: view.settings.state.message
                color: "#ff8fa3"
            }
            Card {
                width: parent.width
                title: "Night light"
                Choice {
                    options: [{ text: "Off", value: "off" }, { text: "Evenings", value: "evening" }, { text: "Always", value: "always" }]
                    value: view.now.night.mode
                    onChosen: value => view.settings.set("night", { mode: value })
                }
                Slide {
                    visible: view.now.night.mode !== "off"
                    icon: "\u{f0238}"
                    value: view.now.night.warmth
                    onMoved: value => view.settings.set("night", { warmth: Math.round(value * 20) / 20 }, { preview: true })
                    onReleased: view.settings.set("night", {})
                }
                Repeater {
                    model: view.now.night.mode === "evening" ? [{ name: "From", key: "start", hours: [17, 18, 19, 20, 21, 22, 23] }, { name: "Until", key: "end", hours: [4, 5, 6, 7, 8, 9, 10] }] : []
                    SettingRow {
                        required property var modelData
                        name: modelData.name
                        steps: modelData.hours.map(h => ({ text: `${String(h).padStart(2, "0")}:00`, value: h }))
                        value: view.now.night[modelData.key]
                        onStepped: value => view.settings.set("night", { [modelData.key]: value })
                    }
                }
            }
        }
    }

    Component {
        id: input
        Page {
            Title { text: "Mouse and keyboard" }
            Card {
                width: parent.width
                title: "Pointer speed"
                Slide {
                    icon: "\u{f037d}"
                    value: (view.now.input.speed + 1) / 2
                    onMoved: value => view.settings.set("input", { speed: Math.round((value * 2 - 1) * 20) / 20 })
                }
                SettingRow {
                    name: "Faster when you move faster"
                    on: !view.now.input.flat
                    onClicked: view.settings.set("input", { flat: !view.now.input.flat })
                }
                SettingRow {
                    name: "Scroll the other way"
                    on: view.now.input.natural
                    onClicked: view.settings.set("input", { natural: !view.now.input.natural })
                }
                SettingRow {
                    name: "Left-handed"
                    on: view.now.input.left
                    onClicked: view.settings.set("input", { left: !view.now.input.left })
                }
            }
            Card {
                width: parent.width
                title: "Keyboard layout"
                ListView {
                    id: keys
                    width: parent.width
                    height: 216
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    readonly property string chosen: view.now.input.layout
                    model: view.settings.state.layouts.length ? [{ id: "", name: "Same as the system" }, ...view.settings.state.layouts] : []
                    onCountChanged: positionViewAtIndex(Math.max(0, model.findIndex(l => l.id === chosen)), ListView.Center)
                    delegate: SettingRow {
                        required property var modelData
                        width: keys.width
                        name: modelData.name
                        chosen: modelData.id === keys.chosen
                        onClicked: view.settings.set("input", { layout: modelData.id })
                    }
                }
            }
            Note {
                text: view.settings.state.message
                color: "#ff8fa3"
            }
        }
    }

    Component {
        id: sound
        Page {
            id: soundPage
            readonly property var all: Pipewire.nodes.values.filter(n => n.audio)
            readonly property var mics: all.filter(n => !n.isSink && !n.isStream)
            readonly property var apps: all.filter(n => n.isStream && n.isSink && n.audio.volumes.length > 0) // it has none before it plays
            readonly property var mic: Pipewire.defaultAudioSource ?? mics[0] ?? null
            function level(node, value) {
                node.audio.muted = false;
                node.audio.volume = value;
            }
            PwObjectTracker {
                objects: [...soundPage.all]
            }
            Title { text: "Sound" }
            Card {
                width: parent.width
                title: "Microphone"
                Note {
                    visible: soundPage.mics.length === 0
                    text: "No microphone found"
                }
                Slide {
                    visible: soundPage.mics.length > 0 && !!soundPage.mic?.audio
                    icon: soundPage.mic?.audio?.muted ? "\u{f036d}" : "\u{f036c}"
                    faded: soundPage.mic?.audio?.muted ?? false
                    value: soundPage.mic?.audio?.volume ?? 0
                    onMoved: value => soundPage.level(soundPage.mic, value)
                    onPressedIcon: soundPage.mic.audio.muted = !soundPage.mic.audio.muted
                }
                Repeater {
                    model: soundPage.mics.length > 1 ? soundPage.mics : []
                    SettingRow {
                        required property var modelData
                        name: modelData.description || modelData.nickname || modelData.name
                        chosen: modelData === soundPage.mic
                        onClicked: Pipewire.preferredDefaultAudioSource = modelData
                    }
                }
            }
            Card {
                width: parent.width
                title: "Apps"
                Note {
                    visible: soundPage.apps.length === 0
                    text: "Apps show up here while they play something"
                }
                Repeater {
                    model: soundPage.apps.slice(0, 6)
                    Column {
                        id: app
                        required property var modelData
                        width: parent.width
                        spacing: 4
                        Note {
                            x: 2
                            maximumLineCount: 1
                            text: app.modelData.properties["application.name"] || app.modelData.description || app.modelData.name
                        }
                        Slide {
                            icon: app.modelData.audio?.muted ? "\u{f0581}" : "\u{f057e}"
                            faded: app.modelData.audio?.muted ?? false
                            value: app.modelData.audio?.volume ?? 0
                            onMoved: value => soundPage.level(app.modelData, value)
                            onPressedIcon: app.modelData.audio.muted = !app.modelData.audio.muted
                        }
                    }
                }
            }
            AssistantButton {
                text: "More settings"
                onClicked: view.run("pavucontrol")
            }
        }
    }

    Component {
        id: idle
        Page {
            Title { text: "Lock and sleep" }
            Card {
                width: parent.width
                title: "When you're away"
                SettingRow {
                    name: "Lock after"
                    steps: view.minutes([1, 2, 3, 5, 10, 15, 20, 30, 45, 60, 0])
                    value: view.now.idle.lock
                    onStepped: value => view.settings.set("idle", { lock: value })
                }
                SettingRow {
                    name: "Turn the screen off after"
                    steps: view.minutes([1, 2, 3, 5, 10, 15, 20, 30, 45, 60, 0])
                    value: view.now.idle.off
                    onStepped: value => view.settings.set("idle", { off: value })
                }
                SettingRow {
                    name: "Sleep after"
                    steps: view.minutes([10, 15, 20, 30, 45, 60, 90, 120, 180, 0])
                    value: view.now.idle.sleep
                    onStepped: value => view.settings.set("idle", { sleep: value })
                }
            }
            Note { text: "Not while a game or a video is in full screen, or while Keep awake is on" }
            Note {
                text: view.settings.state.message
                color: "#ff8fa3"
            }
        }
    }
}
