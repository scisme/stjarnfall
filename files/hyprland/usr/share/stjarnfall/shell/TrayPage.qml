// The menu of an app that runs in the background, in the open notch
import QtQuick
import Quickshell

NotchPage {
    id: page
    required property var item // from the system tray
    signal done
    property var inside: [] // the submenus that were opened, the last one is showing
    onItemChanged: inside = []
    width: 300
    height: list.height

    // Every menu on the way stays open, because a submenu disappears with the menu it is in
    QsMenuOpener {
        id: opener
        menu: page.visible ? page.item?.menu ?? null : null
    }
    Instantiator {
        id: openers
        model: ScriptModel {
            values: page.inside
        }
        delegate: QsMenuOpener {
            required property var modelData
            menu: modelData
        }
    }
    Column {
        id: list
        width: parent.width
        spacing: 2
        Text {
            x: 10
            width: parent.width - 20
            height: 32
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText // apps choose their own names
            text: page.inside[page.inside.length - 1]?.text || page.item?.tooltipTitle || page.item?.title || page.item?.id || ""
            color: "#ffffff"
            font.family: "Noto Sans"
            font.pixelSize: 16
            font.bold: true
        }
        SettingRow {
            visible: page.inside.length > 0
            icon: "\u{f0141}"
            name: "Back"
            onClicked: page.inside = page.inside.slice(0, -1)
        }
        Repeater {
            model: page.inside.length > 0 && openers.count === page.inside.length ? openers.objectAt(openers.count - 1)?.children ?? null : opener.children
            Item {
                id: entry
                required property var modelData
                width: list.width
                height: modelData.isSeparator ? 9 : 36
                Rectangle {
                    visible: entry.modelData.isSeparator
                    x: 10
                    y: 4
                    width: parent.width - 20
                    height: 1
                    color: "#26ffffff"
                }
                SettingRow {
                    visible: !entry.modelData.isSeparator
                    enabled: entry.modelData.enabled
                    opacity: enabled ? 1 : 0.4
                    name: entry.modelData.text
                    more: entry.modelData.hasChildren
                    on: entry.modelData.buttonType === QsMenuButtonType.None ? null : entry.modelData.checkState === Qt.Checked
                    onClicked: {
                        if (entry.modelData.hasChildren) {
                            page.inside = [...page.inside, entry.modelData];
                        } else {
                            entry.modelData.triggered();
                            page.done();
                        }
                    }
                }
            }
        }
    }
}
