// SPDX-License-Identifier: MIT
// The circle that chooses a line.
import QtQuick 2.0

Rectangle {
    property bool chosen
    width: 36; height: 36; radius: 18
    color: chosen ? "#5f8cad" : "transparent"
    border.width: 2; border.color: chosen ? "#739fbf" : "#959595"
    Image { anchors.centerIn: parent; visible: parent.chosen; source: "pics/check.png" }
}
