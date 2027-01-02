import QtQuick
import QtTest
import "../../src/qml"
import "../../src/qml/map/map.js" as Ground
import "../../src/qml/tone.js" as Tone
import "../../src/qml/talk.js" as Talk
import "crowd.js" as Crowd
import "game.js" as Game

Item {
    id: stage

    property var answer: null
    property int asked: 0
    property int since: -1
    property real last: 0
    property real virtual: 0

    width: 900
    height: 560

    function person(id, x, y, z) {
        last = Math.max(last + 1, Date.now() - 450);
        return { id: id, name: id, me: false, agent: id.endsWith("+"), path: [[last, x, y, z]] };
    }

    function say(state, players) {
        answer = { n: 7, now: Date.now(), state: state, stay: 30, players: players, says: [] };
        map.next();
    }

    LiveMap {
        id: map
        anchors.fill: parent
        ask: (since, done, fail) => {
            stage.asked++;
            stage.since = since;
            if (stage.answer)
                done(JSON.stringify(stage.answer));
            else
                fail();
        }
    }

    TestCase {
        name: "LiveMap"
        when: windowShown

        function init() {
            map.clock = () => Date.now();
            map.visible = false;
            map.visible = true;
            map.zoom = 1;
            map.look(1600, 1000);
            stage.say("connected", []);
        }

        function picture(file) {
            return findChild(map, `open_${file}`);
        }

        function test_formula() {
            const p = map.spot(Ground.map.cx, 0, Ground.map.cz);
            compare(p.x, Ground.map.w / 2);
            compare(p.y, Ground.map.h / 2);
            fuzzyCompare(map.spot(Ground.map.cx + Math.sqrt(2), 0, Ground.map.cz).x, p.x + Ground.map.s, 0.001);
            fuzzyCompare(map.spot(Ground.map.cx, 3, Ground.map.cz).y, p.y - Ground.map.s * Math.sqrt(6), 0.001);
        }

        function test_states() {
            const note = findChild(map, "mapNote");
            stage.say("connecting", []);
            compare(note.text, "Connecting to the game server");
            stage.say("no answer", []);
            compare(note.text, "The game server does not answer");
            stage.say("connected", []);
            compare(note.text, "Nobody is here right now");
            stage.say("connected", [stage.person("a", 0, 0, 15)]);
            compare(note.text, "");
            stage.answer = null;
            map.next();
            compare(note.text, "The game server does not answer");
        }

        function test_roofs() {
            const hall = picture("furnace_hall.png");
            compare(hall.source.toString(), "");
            stage.say("connected", [stage.person("a", 0, 0.1, 15)]);
            compare(hall.open, false);
            stage.say("connected", [stage.person("a", 0, 9.35, 0)]);
            compare(hall.open, false);
            stage.say("connected", [stage.person("a", 0, 0.1, 0)]);
            tryCompare(hall, "opacity", 1);
            compare(picture("warehouse.png").source.toString(), "");
            stage.say("connected", [stage.person("a", 0, 0.1, 15)]);
            wait(700);
            compare(hall.opacity, 1);
            tryCompare(hall, "opacity", 0);
            tryVerify(() => hall.source.toString() === "");
        }

        function test_floors() {
            stage.say("connected", [stage.person("a", -20, 0.1, -60)]);
            verify(picture("great_hall_low.png").open);
            verify(!picture("great_hall.png").busy);
            stage.say("connected", [stage.person("a", -20, 8.1, -60)]);
            verify(picture("great_hall.png").open);
            verify(!picture("great_hall_low.png").busy);
        }

        function test_keeps_the_last_place() {
            stage.say("connected", [stage.person("a", 0, 0.1, 0)]);
            const still = stage.person("a", 0, 0, 0);
            still.path = [];
            stage.say("connected", [still]);
            verify(picture("furnace_hall.png").busy);
        }

        function edges() {
            verify(map.west <= 0.001 && map.north <= 0.001);
            verify(map.west + Ground.map.w * map.size >= map.width - 0.001);
            verify(map.north + Ground.map.h * map.size >= map.height - 0.001);
        }

        function test_zoom_and_pan() {
            mouseWheel(map, 300, 200, 0, -1200);
            compare(map.zoom, 1);
            const before = Qt.point((300 - map.west) / map.size, (200 - map.north) / map.size);
            mouseWheel(map, 300, 200, 0, 120);
            verify(map.zoom > 1.1 && map.zoom < 1.3);
            fuzzyCompare((300 - map.west) / map.size, before.x, 1);
            fuzzyCompare((200 - map.north) / map.size, before.y, 1);
            mouseWheel(map, 300, 200, 0, 12000);
            compare(map.zoom, 1.8);
            edges();
            const from = map.west;
            mouseDrag(map, 400, 300, -120, 0);
            verify(map.west < from - 60);
            for (const way of [[-5000, -5000], [5000, 5000]]) {
                map.pan(way[0], way[1]);
                edges();
            }
        }

        function test_rests_when_hidden() {
            map.visible = false;
            wait(50);
            const count = stage.asked;
            wait(500);
            compare(stage.asked, count);
            map.visible = true;
            tryVerify(() => stage.asked > count);
            compare(stage.since === 0 || stage.since === 7, true);
        }

        function test_tones() {
            const known = { "": ["#284966", "#acceee"], "a": ["#623827", "#edbfac"], "Gusto": ["#5d394c", "#edc3d9"], "3f9a0c": ["#284966", "#acceee"], "3f9a0c+": ["#2a534d", "#b7ece5"], "me": ["#534437", "#ecd8c7"], "\u017e\u20ac\ud83d\ude00": ["#49532d", "#deecba"] };
            for (const id in known) {
                compare(Tone.glaze(id).toString(), known[id][0], id);
                compare(Tone.pastel(id).toString(), known[id][1], id);
            }
        }

        function test_come_and_go() {
            stage.say("connected", [stage.person("a", 0, 0.1, 15)]);
            const one = map.cast.a;
            tryCompare(one, "opacity", 1);
            const foot = map.spot(0, 0.1, 15);
            fuzzyCompare(one.x, map.west + foot.x * map.size, 0.01);
            fuzzyCompare(one.y, map.north + foot.y * map.size, 0.01);
            tryCompare(map, "lively", false);
            stage.say("connected", [stage.person("a", -600, 0, 0)]);
            tryCompare(one, "visible", false);
            stage.say("connected", [stage.person("a", 700, 0, 0)]);
            wait(100);
            compare(one.visible, false);
            stage.say("connected", [stage.person("a", 0, 0.1, 15)]);
            tryCompare(one, "opacity", 1);
            stage.say("connected", []);
            verify(one.opacity > 0);
            tryVerify(() => map.cast.a === undefined);
        }

        function test_agent_beside_a_still_host() {
            const host = stage.person("h", 0, 0.1, 15);
            stage.say("connected", [host, stage.person("h+", 1, 0.1, 15)]);
            tryCompare(map, "lively", false);
            const before = [map.cast.h.x, map.cast["h+"].x];
            stage.say("connected", [Object.assign({}, host, { path: [] }), stage.person("h+", 3, 0.1, 15)]);
            tryVerify(() => map.cast["h+"].x > before[1] + 5);
            compare(map.cast.h.x, before[0]);
            compare(map.cast["h+"].agent, true);
            compare(map.cast.h.agent, false);
            stage.say("connected", [stage.person("h", 0, 0.1, 15), stage.person("h+", 0, 0.1, 0)]);
            verify(picture("furnace_hall.png").busy);
        }

        function test_crowd() {
            const film = Crowd.film();
            const fast = {};
            const jumps = {};
            const before = {};
            map.visible = false;
            stage.virtual = Crowd.START;
            map.clock = () => stage.virtual;
            map.visible = true;
            stage.answer = film[0];
            for (let frame = 1; frame < 14 * 60; frame++) {
                stage.virtual = Crowd.START + frame * 1000 / 60;
                if (frame % 12 === 0) {
                    stage.answer = film[frame / 12 - 1];
                    map.next();
                }
                map.step();
                for (const id in map.cast) {
                    const one = map.cast[id];
                    if (before[id]) {
                        const metres = Math.hypot(one.at[0] - before[id][0], one.at[1] - before[id][1], one.at[2] - before[id][2]);
                        if (metres > 1)
                            jumps[id] = (jumps[id] ?? 0) + 1;
                        else
                            fast[id] = Math.max(fast[id] ?? 0, metres * 60);
                    }
                    before[id] = one.at;
                }
            }
            compare(Object.keys(map.cast).length, 23);
            compare(JSON.stringify(jumps), JSON.stringify({ id5: 1 }));
            compare(fast.id0, 0);
            for (const id in fast)
                verify(fast[id] < (id === "id7" ? 30 : 6.5), `${id} moved at ${fast[id]} m/s`);
            const start = Date.now();
            for (let i = 0; i < 600; i++) {
                stage.virtual += 0.1;
                map.step();
            }
            console.log(`${(Date.now() - start) / 600} ms a frame for 23 people`);
            stage.width = 1280;
            stage.height = 800;
            wait(900);
            grabImage(map).save("crowd.png");
            stage.width = 900;
            stage.height = 560;
        }

        function words(one) {
            return one.speech.notes.map(note => note.words);
        }

        function speak(says, players) {
            map.n = 6;
            stage.answer = { n: 7, now: Date.now(), state: "connected", stay: 5, players: players, says: says.map(one => ({ n: 7, id: one[0], name: one[0], text: one[1], at: Date.now() })) };
            map.next();
        }

        function test_talk() {
            const a = stage.person("a", 0, 0.1, 15);
            const b = stage.person("b", 60, 0.1, 15);
            map.visible = false;
            map.visible = true;
            stage.answer = { n: 7, now: Date.now(), state: "connected", stay: 5, players: [a, b], says: [{ n: 7, id: "a", name: "a", text: "old", at: Date.now() }] };
            map.next();
            compare(map.cast.a.speech, null);
            speak([["a", "<b>Hello</b>  there"], ["nobody", "x"]], [a, b]);
            compare(words(map.cast.a).join(), "<b>Hello</b> there");
            speak([], [a, b]);
            compare(map.cast.a.speech.notes.length, 1);
            tryVerify(() => map.papers.size === 1);
            const sheet = [...map.papers.values()][0];
            tryCompare(sheet, "words", "<b>Hello</b> there");
            tryCompare(sheet, "opacity", 1);
            fuzzyCompare(sheet.x + sheet.width / 2, map.cast.a.x, 2);
            fuzzyCompare(sheet.y + sheet.height, map.cast.a.y - map.above, 2);
            mouseWheel(map, 450, 300, 0, 240);
            map.pan(160, -40);
            wait(700);
            fuzzyCompare(sheet.x + sheet.width / 2, map.cast.a.x, 2);
            fuzzyCompare(sheet.y + sheet.height, map.cast.a.y - map.above, 2);
            verify(map.lively);
            speak([], [b]);
            tryVerify(() => map.cast.a === undefined);
            compare(map.papers.size, 0);
            speak([["b", "And then silence"]], [b]);
            tryVerify(() => map.papers.size === 1);
            tryVerify(() => map.papers.size === 0, 8000);
            tryCompare(map, "lively", false);
        }

        function test_same_lines_as_the_game() {
            const wide = [];
            for (let size = 1; size < 60; size++)
                wide.push("m".repeat(size), `a ${"m".repeat(size)} b`);
            const game = Talk.ruler(23, 1, text => [...text].length);
            for (const text of wide.concat([].concat(...Array.from(Game.game.films).map(film => Array.from(film.says).map(one => one[2])))))
                compare(Talk.broken(Talk.clean(text), map.rule), Talk.broken(Talk.clean(text), game));
        }

        function test_beside_the_game() {
            stage.width = 1280;
            stage.height = 720;
            map.middle = Qt.point(1600, 1000);
            const at = (x, y) => {
                const a = ((x - map.west) / map.size - 1600) / 17 * Math.sqrt(2);
                const b = ((y + map.above - map.north) / map.size - 1000) / 17 * Math.sqrt(6);
                return [(a + b) / 2 + 25.5, 0, (b - a) / 2 - 38.5];
            };
            const small = 11 / 14;
            const all = [["Gusto", 410, 400], ["anna", 620, 500], ["moss", 860, 480]].map(one => stage.person(one[0], ...at(one[1] * small, one[2] * small)));
            all[0].me = true;
            stage.say("connected", all);
            map.stay = 30;
            for (const one of [["anna", "anyone near the kiln?"], ["moss", "yes, bring the blue note"], ["anna", Game.game.films[0].says[1][2]], ["Gusto", "I have it"], ["moss", "the door is open"]]) {
                speak([one], all);
                wait(500);
            }
            wait(2500);
            grabImage(map).save("beside.png");
            stage.width = 900;
            stage.height = 560;
        }

        function test_talk_picture() {
            stage.width = 1280;
            stage.height = 800;
            const all = [stage.person("Gusto", -10, 0.1, -2), stage.person("anna", 2, 0.1, 6), stage.person("moss", 68, 0.1, 5), stage.person("fablius", 40, 0.1, -6), stage.person("fablius+", 52, 0.1, 18)];
            all[0].me = true;
            stage.say("connected", all);
            speak([["fablius", "anyone near the kiln?"]], all);
            wait(300);
            speak([["moss", "yes, bring the blue note"], ["anna", "This is a longer message, so it needs more than one line, and the box should follow it."]], all);
            wait(300);
            speak([["Gusto", "I have it"], ["fablius+", "I walk behind you"], ["moss", "the door is open"]], all);
            wait(3500);
            grabImage(map).save("talk.png");
            stage.width = 900;
            stage.height = 560;
        }

        function test_picture() {
            stage.say("connected", [stage.person("a", 0, 0.1, 0), stage.person("b", 68, 0.1, 5), stage.person("c", -20, 8.1, -60)]);
            for (const file of ["furnace_hall.png", "kiln_shed.png", "great_hall.png"])
                tryCompare(picture(file), "opacity", 1);
            for (const wide of [900, 1920]) {
                stage.width = wide;
                stage.height = wide === 900 ? 560 : 1080;
                wait(300);
                grabImage(map).save(`map-${wide}.png`);
            }
            stage.width = 900;
            stage.height = 560;
        }
    }
}
