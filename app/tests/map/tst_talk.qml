import QtQuick
import QtTest
import "../../src/qml/talk.js" as Talk
import "game.js" as Game

TestCase {
    name: "Talk"

    readonly property var game: Game.game
    readonly property var rule: Talk.ruler(game.line, 1, text => [...text].length)

    function spot(keys, frame) {
        for (let i = 1; i < keys.length; i++) {
            const a = keys[i - 1];
            const b = keys[i];
            if (frame < b[0]) {
                const share = (frame - a[0]) / (b[0] - a[0]);
                return { x: a[1] + (b[1] - a[1]) * share, y: a[2] + (b[2] - a[2]) * share };
            }
        }
        const last = keys[keys.length - 1];
        return { x: last[1], y: last[2] };
    }

    function test_same_as_the_game_data() {
        return game.films.map(film => ({ tag: film.name, film: film }));
    }

    function test_same_as_the_game(data) {
        const film = data.film;
        const people = {};
        for (const id in film.feet)
            people[id] = Talk.speaker();
        let most = 0;
        let notes = 0;
        for (let frame = 0; frame < film.frames; frame++) {
            for (const one of film.leaves ?? [])
                if (one[0] === frame)
                    delete people[one[1]];
            for (const id in people)
                people[id].foot = spot(film.feet[id], frame);
            for (const one of film.says)
                if (one[0] === frame)
                    Talk.say(people[one[1]], one[2], game.stay, rule);
            const mine = people[film.me] ?? null;
            Talk.step(Object.values(people), mine, mine ? mine.foot.x : game.screen[0] / 2, { width: game.screen[0], height: game.screen[1] }, 1 / 60, rule);
            if (frame % game.every)
                continue;
            const shot = film.shots[frame / game.every];
            const talking = Object.keys(people).filter(id => people[id].notes.length);
            compare(talking.sort().join(), Object.keys(shot).sort().join(), `who talks at ${frame}`);
            for (const id of talking) {
                const one = people[id];
                compare(one.side, shot[id].side, `side of ${id} at ${frame}`);
                compare(one.notes.length, shot[id].notes.length, `bubbles of ${id} at ${frame}`);
                one.notes.forEach((note, i) => {
                    const [words, seen, x, y, wide, tall, alpha] = shot[id].notes[i];
                    compare(note.words, words);
                    const where = `${id} ${i} at ${frame}`;
                    compare(note.seen, seen < 0 ? note.letters.length : seen, `letters of ${where}`);
                    most = Math.max(most, Math.abs(note.x - x), Math.abs(note.y - y), Math.abs(note.wide + 22 - wide), Math.abs(note.tall + 11 - tall));
                    verify(most < 0.5, `${where}: ${[note.x, note.y, note.wide + 22, note.tall + 11]} and not ${[x, y, wide, tall]}`);
                    fuzzyCompare(note.alpha, alpha, 0.02, where);
                    notes++;
                });
            }
        }
        console.log(`${notes} bubbles compared, at most ${most.toFixed(3)} px apart`);
    }

    function test_clean() {
        compare(Talk.clean("  a \t\n b\u007f "), "a b");
        compare([...Talk.clean("\ud83d\ude00".repeat(300))].length, 240);
        compare(Talk.clean(" \n "), "");
        compare(Talk.say(Talk.speaker(), "   ", 30, rule).length, 0);
    }
}
