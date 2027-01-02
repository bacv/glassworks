import QtQuick
import "map/map.js" as Ground
import "talk.js" as Talk

Item {
    id: root

    property var ask: null
    property string face: ""
    property string link: "connecting"
    property var people: []
    property var cast: ({})
    property int present: 0
    property var clock: () => Date.now()
    property real ahead: -Infinity
    property real stepped: 0
    property bool lively: false
    property real stay: 30
    property var papers: new Map()
    property real n: 0
    property bool waiting: false
    property real asked: 0
    property real zoom: 1
    property point middle: Qt.point(ground.w / 2, 850)

    readonly property var ground: Ground.map
    readonly property real most: 1.8
    readonly property real behind: 400
    readonly property real small: 11 / 14
    readonly property real above: 10
    readonly property var rule: Talk.ruler(23 * small, small, text => metrics.advanceWidth(text) / 7)
    readonly property real size: Math.max(width / ground.w, height / ground.h) * zoom
    readonly property real west: between(width / 2 - middle.x * size, width - ground.w * size, 0)
    readonly property real north: between(height / 2 - middle.y * size, height - ground.h * size, 0)
    readonly property string words: link === "connecting" ? "Connecting to the game server" : link !== "connected" ? "The game server does not answer" : present === 0 ? "Nobody is here right now" : ""

    function between(value, low, high) {
        return Math.max(low, Math.min(high, value));
    }

    function spot(x, y, z) {
        const a = x - ground.cx;
        const b = z - ground.cz;
        return Qt.point(ground.w / 2 + ground.s * (a - b) / Math.sqrt(2), ground.h / 2 + ground.s * ((a + b) / Math.sqrt(6) - y * Math.sqrt(2 / 3)));
    }

    function look(x, y) {
        const wide = width / size / 2;
        const tall = height / size / 2;
        middle = Qt.point(between(x, wide, ground.w - wide), between(y, tall, ground.h - tall));
    }

    function pan(x, y) {
        look(middle.x - x / size, middle.y - y / size);
    }

    function zoomAt(x, y, by) {
        const px = (x - west) / size;
        const py = (y - north) / size;
        zoom = between(zoom * by, 1, most);
        look(px + (width / 2 - x) / size, py + (height / 2 - y) / size);
    }

    function inside(box, p) {
        return p[0] >= box.low[0] && p[0] <= box.high[0] && p[1] >= box.low[1] && p[1] < box.high[1] && p[2] >= box.low[2] && p[2] <= box.high[2];
    }

    function take(text) {
        waiting = false;
        const said = JSON.parse(text);
        const fresh = n > 0 ? said.says.filter(one => one.n > n) : [];
        n = said.n;
        link = said.state;
        present = said.players.length;
        const lead = said.now - clock();
        ahead = Math.abs(lead - ahead) > 1000 ? lead : Math.max(lead, ahead - 1);
        const here = {};
        for (const one of said.players) {
            here[one.id] = true;
            if (!cast[one.id] && one.path.length === 0)
                continue;
            const person = cast[one.id] ?? (cast[one.id] = someone.createObject(crowd, { who: one.id, agent: one.agent }));
            person.name = one.name || `Player ${one.id.slice(0, 8)}`;
            person.gone = false;
            person.me = one.me;
            person.hear(one.path);
        }
        for (const id in cast)
            if (!here[id])
                leave(cast[id]);
        stay = said.stay;
        for (const one of fresh)
            hear(one.id, one.text);
        step();
        people = Object.values(cast).filter(one => one.at && !one.gone && !one.outside).map(one => one.at);
    }

    function hear(id, text) {
        const one = cast[id];
        if (!one || one.gone || one.outside)
            return;
        one.speech = one.speech ?? Talk.speaker();
        tear(Talk.say(one.speech, text, stay, rule));
        lively = true;
    }

    function tear(notes) {
        for (const note of notes) {
            papers.get(note)?.destroy();
            papers.delete(note);
        }
    }

    function talk(delta) {
        const speakers = [];
        let mine = null;
        for (const id in cast) {
            const one = cast[id];
            if (one.me && !one.outside && !one.gone)
                mine = one;
            if (!one.speech || one.speech.notes.length === 0)
                continue;
            if (one.outside) {
                tear(one.speech.notes);
                one.speech = null;
                continue;
            }
            one.speech.foot = { x: one.x, y: one.y - above };
            speakers.push(one);
        }
        tear(Talk.step(speakers.map(one => one.speech), mine ? mine.speech : null, mine ? mine.x : width / 2, { width: width, height: height }, delta, rule));
        for (const one of speakers) {
            for (const note of one.speech.notes) {
                if (!papers.has(note))
                    papers.set(note, paper.createObject(air, { tint: one.glaze, ink: one.ink, z: note.born }));
                const sheet = papers.get(note);
                sheet.x = Math.round(note.x);
                sheet.y = Math.round(note.y);
                sheet.width = Math.round(note.wide + 22 * small);
                sheet.height = Math.round(note.tall + 11 * small);
                sheet.words = note.letters.slice(0, note.seen).join("");
                sheet.opacity = note.alpha * one.shown;
            }
        }
        return speakers.length > 0;
    }

    function leave(person) {
        person.gone = true;
        person.settled = false;
    }

    function step() {
        const now = clock();
        const delta = Math.max(0, Math.min(0.1, (now - stepped) / 1000));
        stepped = now;
        let busy = false;
        for (const id in cast) {
            const one = cast[id];
            if (one.settled)
                continue;
            one.step(now + ahead - behind, delta);
            if (one.gone && one.shown === 0) {
                if (one.speech)
                    tear(one.speech.notes);
                one.destroy();
                delete cast[id];
                continue;
            }
            busy = busy || !one.settled;
        }
        const talking = talk(delta);
        lively = busy || talking;
    }

    function empty() {
        for (const id in cast)
            cast[id].destroy();
        tear([...papers.keys()]);
        cast = {};
        people = [];
        present = 0;
        n = 0;
        ahead = -Infinity;
        lively = false;
    }

    function fail() {
        waiting = false;
        link = "no answer";
        n = 0;
        present = 0;
        people = [];
        for (const id in cast)
            leave(cast[id]);
        step();
    }

    function next() {
        if (!ask || waiting && Date.now() - asked < 3000)
            return;
        waiting = true;
        asked = Date.now();
        ask(n, take, fail);
    }

    clip: true
    onVisibleChanged: {
        if (visible)
            return;
        empty();
        waiting = false;
        link = "connecting";
    }

    Timer {
        interval: 200
        repeat: true
        triggeredOnStart: true
        running: root.visible && root.ask !== null
        onTriggered: root.next()
    }

    FrameAnimation {
        running: root.visible && root.lively
        onTriggered: root.step()
    }

    FontLoader {
        id: letters
        source: Qt.resolvedUrl("fonts/departure.otf")
    }

    FontMetrics {
        id: metrics
        font.family: letters.name
        font.pixelSize: 11
    }

    Component {
        id: paper

        Bubble {
            face: letters.name
            tall: 18
            scaling: root.small
        }
    }

    Component {
        id: someone

        Person {
            readonly property point foot: at === null ? Qt.point(0, 0) : root.spot(at[0], at[1], at[2])

            x: root.west + foot.x * root.size
            y: root.north + foot.y * root.size
            z: foot.y
            face: letters.name
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    Item {
        width: root.ground.w
        height: root.ground.h
        x: root.west
        y: root.north
        scale: root.size
        transformOrigin: Item.TopLeft

        Image {
            source: Qt.resolvedUrl(`map/${root.ground.file}`)
            asynchronous: true
            mipmap: true
        }
        Repeater {
            model: [...new Set(root.ground.opened.map(one => one.file))]

            Image {
                id: picture
                required property string modelData
                readonly property var boxes: root.ground.opened.filter(one => one.file === modelData)
                readonly property bool busy: root.people.some(one => boxes.some(box => root.inside(box, one)))
                readonly property bool open: busy || closing.running
                readonly property bool shown: root.visible

                objectName: `open_${modelData}`
                x: boxes[0].x
                y: boxes[0].y
                source: root.visible && (open || opacity > 0) ? Qt.resolvedUrl(`map/${modelData}`) : ""
                asynchronous: true
                mipmap: true
                opacity: open && status === Image.Ready ? 1 : 0
                visible: opacity > 0
                onShownChanged: closing.stop()
                onBusyChanged: {
                    if (busy)
                        closing.stop();
                    else if (root.visible)
                        closing.restart();
                }

                Behavior on opacity {
                    enabled: root.visible
                    NumberAnimation { duration: 450; easing.type: Easing.InOutQuad }
                }
                Timer {
                    id: closing
                    interval: 1500
                }
            }
        }
    }

    Item {
        id: crowd
    }

    Item {
        id: air
    }

    DragHandler {
        target: null
        cursorShape: Qt.ClosedHandCursor
        onTranslationChanged: delta => root.pan(delta.x, delta.y)
    }
    PinchHandler {
        target: null
        onScaleChanged: delta => root.zoomAt(centroid.position.x, centroid.position.y, delta)
    }
    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (event.device.type === PointerDevice.TouchPad && !(event.modifiers & Qt.ControlModifier))
                root.pan(event.pixelDelta.x || event.angleDelta.x / 2, event.pixelDelta.y || event.angleDelta.y / 2);
            else
                root.zoomAt(event.x, event.y, Math.pow(1.0015, event.angleDelta.y));
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        width: note.implicitWidth + 32
        height: note.implicitHeight + 16
        radius: 6
        color: "#cc121712"
        border.color: "#33f2e6c8"
        visible: root.words !== ""

        Text {
            id: note
            objectName: "mapNote"
            anchors.centerIn: parent
            text: root.words
            textFormat: Text.PlainText
            color: "#f2e6c8"
            font.family: root.face
            font.pixelSize: 14
        }
    }
}
