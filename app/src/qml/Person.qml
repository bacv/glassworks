import QtQuick
import "tone.js" as Tone

Item {
    id: root

    required property string who
    required property bool agent
    property bool me: false
    property string name: ""
    property string face: ""
    property var steps: []
    property var at: null
    property var off: [0, 0, 0]
    property bool starved: false
    property bool gone: false
    property bool settled: true
    property real shown: 0
    property var speech: null

    readonly property color ink: Qt.rgba(tone.r * 0.45 + 0.55, tone.g * 0.45 + 0.97 * 0.55, tone.b * 0.45 + 0.88 * 0.55, 1)
    readonly property color glaze: Tone.glaze(who)
    readonly property color tone: Tone.pastel(who)
    readonly property bool outside: at !== null && Math.abs(at[0]) > 400

    function far(a, b) {
        return Math.hypot(a[1] - b[1], a[2] - b[2], a[3] - b[3]);
    }

    function leapt(a, b) {
        return far(a, b) > 4 + 12 * Math.max(0, (b[0] - a[0]) / 1000 - 0.2);
    }

    function hear(path) {
        const last = steps.length ? steps[steps.length - 1][0] : -Infinity;
        for (const one of path) {
            if (one[0] <= last)
                continue;
            const size = steps.length;
            if (size > 1 && far(steps[size - 1], one) === 0 && far(steps[size - 2], one) === 0)
                steps[size - 1] = one;
            else
                steps.push(one);
        }
        settled = false;
    }

    function place(time) {
        while (steps.length > 1 && steps[1][0] <= time)
            steps.shift();
        const a = steps[0];
        const b = steps[1];
        if (!b || a[0] >= time || leapt(a, b))
            return [a[1], a[2], a[3]];
        const share = (time - a[0]) / (b[0] - a[0]);
        return [1, 2, 3].map(i => a[i] + (b[i] - a[i]) * share);
    }

    function step(time, delta) {
        if (steps.length === 0)
            return;
        const first = steps[0];
        const goal = place(time);
        if (at === null || steps[0] !== first && leapt(first, steps[0]))
            off = [0, 0, 0];
        else if (starved && steps.length > 1)
            off = [0, 1, 2].map(i => at[i] - goal[i]);
        starved = steps.length === 1;
        const keep = Math.exp(-delta * 4);
        off = off.map(part => Math.abs(part) < 0.002 ? 0 : part * keep);
        at = [0, 1, 2].map(i => goal[i] + off[i]);
        const wanted = gone || outside ? 0 : 1;
        shown += Math.max(-delta * 3, Math.min(delta * 3, wanted - shown));
        settled = steps.every(one => far(one, steps[0]) === 0) && shown === wanted && off.every(part => part === 0);
    }

    opacity: shown
    visible: shown > 0

    Rectangle {
        anchors.centerIn: parent
        width: 22
        height: 22
        radius: 11
        color: root.tone
        opacity: 0.22
    }
    Rectangle {
        anchors.centerIn: parent
        width: 13
        height: 13
        radius: 6.5
        color: "#e60b0f0c"
    }
    Rectangle {
        anchors.centerIn: parent
        width: 10
        height: 10
        radius: 5
        color: root.agent ? "transparent" : root.tone
        border.color: root.tone
        border.width: root.agent ? 2.5 : 0
    }
    Text {
        x: 12
        y: -Math.round(height / 2)
        text: root.name
        textFormat: Text.PlainText
        color: root.agent ? "#9eebff" : "#f2eddb"
        style: Text.Outline
        styleColor: "#e60b0f0c"
        font.family: root.face
        font.pixelSize: 11
    }
}
