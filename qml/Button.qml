// SPDX-License-Identifier: MIT
// A button as the unit's own: a dark plate with fine lines. It takes the place of the kit's.
import QtQuick 2.0

Item {
    id: button
    property string label
    property int pixels: 28                 // the size of the label; smaller for a long one in a narrow button
    property string picture: ""             // instead of the label
    property bool danger: false             // what cannot be undone: red
    property bool live: true
    signal tapped()

    width: 160
    height: 72                              // as high as its picture, whose lines must not be stretched
    opacity: live ? 1 : 0.4

    Image { anchors.fill: parent; smooth: false; source: area.pressed && button.live ? "pics/plate_down.png" : "pics/plate.png" }
    Rectangle { visible: button.danger; x: 8; y: 14; width: 4; height: parent.height - 28; color: "#e04848" }
    Text {
        anchors.centerIn: parent
        visible: button.picture === ""
        text: button.label
        textFormat: Text.PlainText
        color: button.danger ? "#ff9a92" : "#ffffff"
        font.pixelSize: button.pixels
    }
    Image { anchors.centerIn: parent; visible: button.picture !== ""; source: button.picture }
    MouseArea { id: area; anchors.fill: parent; onClicked: if (button.live) button.tapped() }
}
