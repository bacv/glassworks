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
    property string tab: "overview"
    readonly property bool exploring: tab === "explorer"
    readonly property bool mapping: tab === "map"
    property string opened: ""
    property var log: []
    property var people: []
    property string person: ""
    property string badge: ""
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

    function entryTitle(one) {
        if (one.kind === "hunt")
            return "The organiser opened the hunt";
        if (one.kind === "album") {
            const names = [...new Set(one.detail.list.map(line => line.who || line.player.slice(0, 8)))];
            return `${root.count(one.detail.list.length, "achievement")} of ${names.join(", ")}`;
        }
        const who = one.mine ? "You" : `Player ${(one.kind === "claim" ? one.by : one.detail.player).slice(0, 8)}`;
        if (one.kind === "claim")
            return `${who} claimed a thing`;
        return one.detail.found ? `${who} found ${(one.detail.treasure || 13) === 13 ? "the treasure of the five locks" : `treasure no. ${one.detail.treasure}`}, place ${one.detail.place}` : `The organiser judged a claim: ${who}, not a treasure`;
    }

    function entryProof(one) {
        if (one.kind === "claim")
            return "Checked by your node and this app: signed by the player, and with the key of the thing claimed. Only the organiser can tell whether that thing holds a treasure.";
        if (one.kind === "album")
            return "Checked by your node and this app: each achievement is signed by the player and by the game server, and the page by the organiser.";
        return "Checked by your node and this app: signed by the organiser of this hunt.";
    }

    function channelText(chain) {
        if (!chain || chain.log === undefined)
            return "The channel can be read as soon as your blockchain node runs and has caught up.";
        if (!chain.channel)
            return chain.read === false ? "Looking for the channel of the organiser in older blocks." : "The organiser has not written to a channel on this chain yet. The hunt itself came with the game, signed by the organiser. Claims stand in channels of their own, one for each.";
        const keys = chain.channel.keys ? ` ${chain.channel.keys} ${chain.channel.keys === 1 ? "key" : "keys"} may write to it.` : "";
        return `${chain.channel.entries} entries of this hunt.${keys}`;
    }

    function personName(one) {
        const name = one.name !== "" ? one.name : `Player ${one.id.slice(0, 8)}`;
        return one.mine ? `${name} (you)` : name;
    }

    function played(seconds) {
        if (seconds < 5400)
            return `${Math.max(1, Math.round(seconds / 60))} min`;
        return `${(seconds / 3600).toFixed(1)} h`;
    }

    function count(n, word) {
        return `${root.amount(n)} ${word}${n === 1 ? "" : "s"}`;
    }

    function show(value) {
        const state = JSON.parse(value);
        root.chain = state.chain ?? null;
        const log = JSON.stringify(root.chain?.log ?? []);
        if (log !== JSON.stringify(root.log))
            root.log = JSON.parse(log);
        const people = JSON.stringify(root.chain?.people ?? []);
        if (people !== JSON.stringify(root.people))
            root.people = JSON.parse(people);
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

    component Id: TextEdit {
        Layout.fillWidth: true
        readOnly: true
        selectByMouse: true
        wrapMode: TextEdit.WrapAnywhere
        color: "#f2e6c8"
        selectionColor: "#cc6b29"
        font.family: "monospace"
        font.pixelSize: 12
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        visible: root.mapping

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 12
            spacing: 16

            Item {
                id: tabsAbove
                implicitWidth: tabs.implicitWidth
                implicitHeight: tabs.implicitHeight
            }
            LogosText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignRight
                color: "#d8d2bf"
                text: root.complaint || root.status
            }
            Item {
                id: playAbove
                implicitWidth: 180
                implicitHeight: play.implicitHeight
            }
        }
        LiveMap {
            objectName: "map"
            Layout.fillWidth: true
            Layout.fillHeight: true
            face: Theme.typography.publicSans
            ask: root.ready ? (since, done, fail) => logos.watch(root.backend.live(since), done, fail) : null
        }
    }

    Flickable {
        id: page
        anchors.fill: parent
        visible: !root.mapping
        contentWidth: width
        contentHeight: Math.max(height, columns.implicitHeight + 64)
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        GridLayout {
            id: columns
            x: Math.max(32, page.width * 0.05)
            y: 32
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

                Image {
                    objectName: "logo"
                    Layout.fillWidth: true
                    Layout.preferredHeight: width * implicitHeight / implicitWidth
                    source: Qt.resolvedUrl("logo.png")
                    fillMode: Image.PreserveAspectFit
                    mipmap: true
                    Accessible.role: Accessible.StaticText
                    Accessible.name: "Glassworks"
                }
                LogosText {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    color: "#d8d2bf"
                    font.pixelSize: 16
                    text: "Thirteen things in this abandoned glass factory hide a treasure. Puzzles, locks and notes give you the clues. Search alone or with everyone else who is inside right now."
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
                Item {
                    id: playBeside
                    implicitWidth: 180
                    implicitHeight: play.implicitHeight

                    LogosButton {
                        id: play
                        objectName: "play"
                        parent: root.mapping ? playAbove : playBeside
                        anchors.fill: parent
                        text: "Play"
                        variant: LogosButton.Variant.Primary
                        enabled: root.ready
                        onClicked: root.dial(() => logos.watch(root.backend.play(), value => root.status = value, error => root.status = error))
                    }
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
                Layout.alignment: Qt.AlignTop | (root.wide ? Qt.AlignRight : Qt.AlignLeft)
                spacing: 16

                Item {
                    id: tabsBeside
                    implicitWidth: tabs.implicitWidth
                    implicitHeight: tabs.implicitHeight

                    RowLayout {
                        id: tabs
                        parent: root.mapping ? tabsAbove : tabsBeside
                        spacing: 8

                        Repeater {
                            model: [["overview", "Overview"], ["explorer", "Explorer"], ["map", "Map"]]
                            LogosButton {
                                required property var modelData
                                objectName: `${modelData[0]}Tab`
                                Layout.preferredWidth: 130
                                text: modelData[1]
                                variant: root.tab === modelData[0] ? LogosButton.Variant.Primary : LogosButton.Variant.Secondary
                                onClicked: root.tab = modelData[0]
                            }
                        }
                    }
                }

                Card {
                    heading: "Channel of the organiser"
                    visible: root.exploring

                    Line {
                        objectName: "channel"
                        text: root.channelText(root.chain)
                    }
                    Id {
                        visible: text !== ""
                        text: root.chain?.channel?.id ?? ""
                    }
                    Line {
                        visible: root.chain?.organiser !== undefined
                        font.pixelSize: 12
                        color: "#a9a492"
                        text: "Key of the organiser"
                    }
                    Id {
                        visible: text !== ""
                        text: root.chain?.organiser ?? ""
                    }
                    Line {
                        visible: root.chain?.height !== undefined
                        font.pixelSize: 12
                        color: "#a9a492"
                        text: `Block ${root.amount(root.chain?.height)}, slot ${root.amount(root.chain?.slot)}, final up to slot ${root.amount(root.chain?.final_slot)}`
                    }
                }

                Card {
                    heading: "Players"
                    visible: root.exploring

                    Line {
                        visible: root.people.length === 0
                        text: root.chain?.people === undefined ? "Nothing to show without a blockchain node." : "Nobody stands on the chain yet."
                    }
                    Repeater {
                        model: root.people
                        Rectangle {
                            id: player
                            required property var modelData
                            readonly property bool open: root.person === modelData.id
                            readonly property var chosen: modelData.feats.find(one => one.id === root.badge) ?? null
                            Layout.fillWidth: true
                            implicitHeight: card.implicitHeight + 20
                            radius: 6
                            color: open || hover.containsMouse ? "#33f2e6c8" : "#18f2e6c8"

                            MouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.person = player.open ? "" : player.modelData.id;
                                    root.badge = "";
                                }
                            }
                            ColumnLayout {
                                id: card
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                spacing: 6

                                Line {
                                    color: player.modelData.mine ? "#f2b01e" : "#f2e6c8"
                                    font.pixelSize: 16
                                    text: root.personName(player.modelData)
                                }
                                Line {
                                    font.pixelSize: 12
                                    color: "#a9a492"
                                    text: `${root.count(player.modelData.feats.length, "achievement")}, ${root.count(player.modelData.claims, "claim")}`
                                }
                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    visible: player.modelData.feats.length > 0

                                    Repeater {
                                        model: player.open ? player.modelData.feats : player.modelData.feats.slice(0, 8)
                                        Rectangle {
                                            id: tile
                                            required property var modelData
                                            readonly property int side: player.open ? 60 : 36
                                            width: side
                                            height: side
                                            radius: 8
                                            color: "transparent"
                                            border.width: player.open && root.badge === modelData.id ? 2 : 0
                                            border.color: "#f2b01e"

                                            Image {
                                                anchors.fill: parent
                                                anchors.margins: 2
                                                source: Qt.resolvedUrl(`feats/${tile.modelData.id}.png`)
                                                mipmap: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: player.open
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.badge = tile.modelData.id
                                            }
                                        }
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: player.open && player.chosen !== null
                                    spacing: 3

                                    Line {
                                        color: "#f2e6c8"
                                        text: player.chosen?.name ?? ""
                                    }
                                    Line {
                                        font.pixelSize: 13
                                        text: player.chosen ? `${player.chosen.text}. Earned ${new Date(player.chosen.at).toLocaleString(Qt.locale("en_GB"), "d MMMM yyyy, hh:mm")}.` : ""
                                    }
                                    Line {
                                        font.pixelSize: 12
                                        color: "#a9a492"
                                        text: player.chosen ? `Confirmed by the game server, which had seen this player for ${root.played(player.chosen.secs)} and ${root.amount(player.chosen.metres)} m of walking. The server does not see the deed itself. Written at slot ${root.amount(player.chosen.slot)}.` : ""
                                    }
                                }
                                Line {
                                    visible: player.open && player.modelData.feats.length > 0 && player.chosen === null
                                    font.pixelSize: 12
                                    color: "#a9a492"
                                    text: "Click a picture to see what it was for."
                                }
                                Line {
                                    visible: player.open
                                    font.pixelSize: 11
                                    color: "#a9a492"
                                    text: "Key of the player"
                                }
                                Id {
                                    visible: player.open
                                    text: player.modelData.id
                                }
                            }
                        }
                    }
                }

                Card {
                    heading: "Latest entries"
                    visible: root.exploring

                    Line {
                        objectName: "noentries"
                        visible: root.log.length === 0
                        text: root.chain?.log === undefined ? "Nothing to show without a blockchain node." : root.chain.read === false ? "Still reading older blocks." : "Nothing was written about this hunt yet."
                    }
                    Repeater {
                        model: root.log
                        Rectangle {
                            id: entry
                            required property var modelData
                            readonly property string name: `${modelData.channel}/${modelData.slot}/${modelData.text.length}/${modelData.kind}`
                            readonly property bool open: root.opened === name
                            Layout.fillWidth: true
                            implicitHeight: about.implicitHeight + 20
                            radius: 6
                            color: open || touch.containsMouse ? "#33f2e6c8" : "#18f2e6c8"

                            MouseArea {
                                id: touch
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.opened = entry.open ? "" : entry.name
                            }
                            ColumnLayout {
                                id: about
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                spacing: 4

                                Line {
                                    color: entry.modelData.mine ? "#f2b01e" : "#f2e6c8"
                                    text: root.entryTitle(entry.modelData)
                                }
                                Line {
                                    font.pixelSize: 12
                                    color: "#a9a492"
                                    text: `${root.since(entry.modelData.ago)}, slot ${root.amount(entry.modelData.slot)}, channel ${entry.modelData.channel.slice(0, 8)}, ${entry.modelData.final ? "final" : "not final yet"}`
                                }
                                Line {
                                    visible: entry.open
                                    font.pixelSize: 13
                                    text: root.entryProof(entry.modelData)
                                }
                                Repeater {
                                    model: entry.open ? [["Signed by", entry.modelData.by], ["Channel", entry.modelData.channel], ["Entry as written", entry.modelData.text]] : []
                                    ColumnLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Line {
                                            font.pixelSize: 11
                                            color: "#a9a492"
                                            text: modelData[0]
                                        }
                                        Id { text: modelData[1] }
                                    }
                                }
                            }
                        }
                    }
                }

                Card {
                    heading: "On the Logos blockchain"
                    visible: !root.exploring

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
                    visible: root.feats !== null && !root.exploring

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
                    visible: root.feats !== null && !root.exploring

                    Flow {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: [...(root.feats?.list ?? [])].sort((a, b) => (b.earned ? 1 : 0) - (a.earned ? 1 : 0))
                            Rectangle {
                                required property var modelData
                                readonly property bool earned: !!modelData.earned
                                width: (parent.width - 8) / 2
                                height: Math.max(50, words.implicitHeight + 16)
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
                                Image {
                                    id: picture
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    width: 34
                                    height: 34
                                    mipmap: true
                                    opacity: parent.earned ? 1 : 0.25
                                    source: Qt.resolvedUrl(`feats/${modelData.id}.png`)
                                }
                                ColumnLayout {
                                    id: words
                                    anchors.left: picture.right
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
                                        text: (parent.parent.earned || modelData.goal === 1 ? modelData.text : `${modelData.text} (${root.amount(modelData.value)})`) + (modelData.written ? ". On the blockchain" : "")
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
