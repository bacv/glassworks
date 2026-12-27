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
    property var chain: null
    property string refusal: ""
    property var feats: null
    readonly property bool wide: width > 900

    function amount(value) {
        return value === null || value === undefined ? "?" : Number(value).toLocaleString(Qt.locale("en_US"), "f", 0);
    }

    function since(seconds) {
        if (seconds === null || seconds === undefined)
            return "";
        if (seconds < 90)
            return "just now";
        if (seconds < 5400)
            return `${Math.round(seconds / 60)} min ago`;
        return seconds < 129600 ? `${Math.round(seconds / 3600)} h ago` : `${Math.round(seconds / 86400)} days ago`;
    }

    function nodeText(chain) {
        if (!chain || chain.node === "asking")
            return "Asking your blockchain node.";
        if (chain.node === "missing")
            return "Your blockchain node is not running. The game works without it, but you need it to see the claims and to make your own.";
        if (chain.node === "starting")
            return "Starting your blockchain node. This can take some minutes.";
        if (chain.node === "syncing")
            return `Your node is catching up: block ${root.amount(chain.height)}.`;
        const wallet = chain.wallet ? `Your wallet has ${root.amount(chain.balance)}.` : "Your node has no wallet yet.";
        return `Block ${root.amount(chain.height)}. ${wallet}`;
    }

    function claimsText(chain) {
        if (!chain || chain.claims === undefined)
            return "";
        const reading = chain.read === false ? " Still reading older blocks." : "";
        if (chain.claims === 0)
            return "Nobody has claimed anything in this hunt yet." + reading;
        const claims = chain.claims === 1 ? "1 claim" : `${chain.claims} claims`;
        const players = chain.players === 1 ? "1 player" : `${chain.players} players`;
        return `${claims} by ${players} in this hunt, ${chain.mine} of them yours.${reading}`;
    }

    function show(value) {
        const state = JSON.parse(value);
        root.chain = state.chain ?? null;
        const feats = JSON.stringify(state.feats ?? null);
        if (feats !== JSON.stringify(root.feats))
            root.feats = JSON.parse(feats);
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

    component Card: Rectangle {
        default property alias content: inside.data
        property string heading: ""

        Layout.fillWidth: true
        implicitHeight: inside.implicitHeight + 32
        radius: 8
        color: "#cc121712"
        border.color: "#33f2e6c8"

        ColumnLayout {
            id: inside
            anchors.fill: parent
            anchors.margins: 16
            spacing: 8

            LogosText {
                text: heading
                color: "#f2e6c8"
                font.pixelSize: 20
            }
        }
    }

    component Line: LogosText {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: "#d8d2bf"
        font.pixelSize: 14
        visible: text !== ""
    }

    Flickable {
        id: page
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, columns.implicitHeight + 64)
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        GridLayout {
            id: columns
            x: Math.max(32, page.width * 0.05)
            y: Math.max(32, (page.contentHeight - implicitHeight) / 2)
            width: page.width - 2 * x
            columns: root.wide ? 2 : 1
            columnSpacing: 48
            rowSpacing: 32

            ColumnLayout {
                Layout.preferredWidth: 440
                Layout.maximumWidth: 440
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: root.wide ? Math.max(0, (page.height - implicitHeight) / 2 - columns.y) : 0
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

            ColumnLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: 560
                Layout.alignment: root.wide ? Qt.AlignVCenter | Qt.AlignRight : Qt.AlignLeft
                spacing: 16

                Card {
                    heading: "On the Logos blockchain"

                    Line {
                        objectName: "node"
                        text: root.nodeText(root.chain)
                    }
                    LogosButton {
                        objectName: "wake"
                        Layout.preferredWidth: 240
                        text: "Start blockchain node"
                        visible: root.chain?.node === "missing"
                        enabled: root.ready
                        onClicked: logos.watch(root.backend.wake(), value => root.refusal = value, error => root.refusal = error)
                    }
                    Line {
                        objectName: "refusal"
                        visible: text !== "" && root.chain?.node === "missing"
                        color: "#f2b01e"
                        text: root.refusal || (root.chain?.trouble ?? "")
                    }
                    Line {
                        objectName: "claims"
                        text: root.claimsText(root.chain)
                    }
                    Repeater {
                        model: root.chain?.fresh ?? []
                        Line {
                            required property var modelData
                            color: modelData.mine ? "#f2b01e" : "#a9a492"
                            font.pixelSize: 13
                            text: `${modelData.mine ? "You" : "Player " + modelData.player.slice(0, 8)}, ${root.since(modelData.ago)}, channel ${modelData.channel.slice(0, 8)}`
                        }
                    }
                }

                Card {
                    heading: "Your record"
                    visible: root.feats !== null

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: 12
                        rowSpacing: 8

                        Repeater {
                            model: root.feats?.stats ?? []
                            ColumnLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                spacing: 0
                                LogosText {
                                    objectName: `stat_${modelData.id}`
                                    text: root.amount(modelData.value)
                                    color: modelData.value > 0 ? "#f2e6c8" : "#77f2e6c8"
                                    font.pixelSize: 22
                                }
                                Line {
                                    font.pixelSize: 12
                                    color: "#a9a492"
                                    text: modelData.label
                                }
                            }
                        }
                    }
                }

                Card {
                    readonly property var list: root.feats?.list ?? []
                    heading: `Achievements, ${list.filter(one => one.earned).length} of ${list.length}`
                    visible: root.feats !== null

                    Flow {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: [...(root.feats?.list ?? [])].sort((a, b) => (b.earned ? 1 : 0) - (a.earned ? 1 : 0))
                            Rectangle {
                                required property var modelData
                                readonly property bool earned: !!modelData.earned
                                width: (parent.width - 8) / 2
                                height: words.implicitHeight + 16
                                radius: 6
                                color: earned ? "#55cc6b29" : "#22f2e6c8"

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    height: 3
                                    radius: 1.5
                                    width: parent.width * modelData.value / modelData.goal
                                    visible: !parent.earned && modelData.value > 0
                                    color: "#cc6b29"
                                }
                                ColumnLayout {
                                    id: words
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    spacing: 2
                                    Line {
                                        font.pixelSize: 13
                                        color: parent.parent.earned ? "#f2e6c8" : "#a9a492"
                                        text: modelData.name
                                    }
                                    Line {
                                        font.pixelSize: 11
                                        color: "#a9a492"
                                        text: parent.parent.earned || modelData.goal === 1 ? modelData.text : `${modelData.text} (${root.amount(modelData.value)})`
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
