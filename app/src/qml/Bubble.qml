import QtQuick

Item {
    id: root

    property string words: ""
    property string face: ""
    property color tint: "black"
    property color ink: "white"
    property real tall: 18
    property real scaling: 1

    readonly property int dot: Math.max(1, Math.round(2 * scaling))
    readonly property color line: "#d9fffaeb"

    Repeater {
        model: [
            [1, 2, 1, 2, false], [2, 1, 2, -1, false], [2, -2, 2, -1, false],
            [2, 0, 2, -1, true], [2, -1, 2, -1, true], [0, 2, -1, 2, true], [-1, 2, -1, 2, true],
            [1, 1, -1, -1, true], [-2, 1, -1, -1, true], [1, -2, -1, -1, true], [-2, -2, -1, -1, true]
        ]
        Rectangle {
            required property var modelData
            readonly property int d: root.dot

            x: modelData[0] < 0 ? root.width + modelData[0] * d : modelData[0] * d
            y: modelData[1] < 0 ? root.height + modelData[1] * d : modelData[1] * d
            width: modelData[2] < 0 ? d : root.width - 2 * modelData[2] * d
            height: modelData[3] < 0 ? d : root.height - 2 * modelData[3] * d
            color: modelData[4] ? root.line : Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.88)
        }
    }
    Text {
        x: Math.round(11 * root.scaling)
        y: Math.round(5 * root.scaling)
        text: root.words
        textFormat: Text.PlainText
        color: root.ink
        font.family: root.face
        font.pixelSize: 11
        lineHeight: root.tall
        lineHeightMode: Text.FixedHeight
        renderType: Text.NativeRendering
    }
}
