import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

Rectangle {
    id: root

    readonly property var backend: logos.module("glassworks_ui")
    property bool ready: false
    property string status: ""
    property string network: ""
    property string server: ""
    property string complaint: ""
    property bool filled: false

    function show(value) {
        const state = JSON.parse(value);
        root.status = state.game.startsWith("running on ") ? `Open in its own window, drawn by ${state.game.slice(11)}` : state.game;
        if (!root.filled) {
            address.text = state.address;
            root.filled = true;
        }
        if (!state.hunt || state.address === "")
            root.server = "";
        else if (state.hunt.trouble !== "")
            root.server = `Game server: ${state.hunt.trouble}`;
        else if (state.hunt.served)
            root.server = "Game server: connected";
        else
            root.server = state.game === "closed" ? "" : "Game server: no answer yet";
        root.network = state.hunt ? `Network: ${state.hunt.link}. Other players: ${state.hunt.peers}. Things worked: ${state.hunt.worked}.` : "";
    }

    function dial(next) {
        if (!root.filled)
            return next();
        logos.watch(root.backend.dial(address.text), complaint => {
            root.complaint = complaint;
            if (complaint === "")
                next();
        }, error => root.complaint = error);
    }

    color: Theme.palette.background

    Connections {
        target: logos
        function onViewModuleReadyChanged(name, isReady) {
            if (name === "glassworks_ui")
                root.ready = isReady && root.backend !== null;
        }
    }
    Component.onCompleted: root.ready = root.backend !== null && logos.isViewModuleReady("glassworks_ui")

    Timer {
        interval: 1000
        repeat: true
        running: root.ready
        onTriggered: logos.watch(root.backend.refresh(), root.show, error => root.status = error)
    }

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("cover.jpg")
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "#e60b0f0c" }
            GradientStop { position: 0.45; color: "#990b0f0c" }
            GradientStop { position: 1.0; color: "#000b0f0c" }
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.leftMargin: Math.max(32, parent.width * 0.07)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(440, parent.width - 64)
        spacing: Theme.spacing.large

        LogosText {
            text: "Glassworks"
            color: "#f2e6c8"
            font.pixelSize: 52
        }
        LogosText {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            color: "#d8d2bf"
            font.pixelSize: 16
            text: "One thing in this abandoned glass factory hides a treasure. A few of the notes on its walls describe it. Search alone or with everyone else who is inside right now."
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.spacing.small

            LogosText {
                color: "#d8d2bf"
                text: "Game server"
            }
            LogosTextField {
                id: address
                objectName: "address"
                Layout.fillWidth: true
                enabled: root.filled
                placeholderText: "name or address, with :port if needed"
                Connections {
                    target: address.textInput
                    function onEditingFinished() { root.dial(() => {}); }
                }
            }
            LogosText {
                objectName: "complaint"
                Layout.fillWidth: true
                visible: text !== ""
                wrapMode: Text.WordWrap
                color: Theme.palette.error
                text: root.complaint
            }
        }
        LogosButton {
            objectName: "play"
            Layout.preferredWidth: 180
            text: "Play"
            variant: LogosButton.Variant.Primary
            enabled: root.ready
            onClicked: root.dial(() => logos.watch(root.backend.play(), value => root.status = value, error => root.status = error))
        }
        LogosText {
            objectName: "status"
            color: "#d8d2bf"
            text: root.status
        }
        LogosText {
            objectName: "server"
            Layout.fillWidth: true
            visible: text !== ""
            wrapMode: Text.WordWrap
            color: "#d8d2bf"
            text: root.server
        }
        LogosText {
            objectName: "network"
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            color: "#d8d2bf"
            text: root.network
        }
    }
}
