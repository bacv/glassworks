.pragma library
.import "../../src/qml/map/map.js" as Ground

const START = 1767370000000;
const STEP = 100;
const GAP = [6000, 7000];
const LEAP = 9000;

let seed = 7;

function dice() {
    seed = Math.imul(seed, 1103515245) + 12345 >>> 0;
    return (seed >>> 8) / 16777216;
}

function folk() {
    const boxes = Ground.map.opened;
    const out = [];
    for (let i = 0; i < 23; i++) {
        const agent = i >= 20;
        const box = boxes[(agent ? i - 20 : i) % boxes.length];
        out.push({
            id: agent ? `id${i - 20}+` : `id${i}`,
            name: agent ? `Robin ${i - 20} (agent)` : `Player ${i}`,
            agent: agent,
            middle: [(box.low[0] + box.high[0]) / 2, Math.max(0.1, box.low[1] + 0.4), (box.low[2] + box.high[2]) / 2],
            wide: [(box.high[0] - box.low[0]) * 0.3, (box.high[2] - box.low[2]) * 0.3],
            pace: i === 0 ? 0 : 3 + i % 3,
            sent: -Infinity,
            bag: []
        });
    }
    return out;
}

function where(one, time) {
    const turn = time / 1000 * one.pace / Math.max(one.wide[0], one.wide[1]);
    const shift = one.id === "id5" && time >= LEAP ? 30 : 0;
    return [one.middle[0] + Math.cos(turn) * one.wide[0] + shift, one.middle[1], one.middle[2] + Math.sin(turn) * one.wide[1]];
}

function silent(one, time) {
    return one.id === "id7" && time > GAP[0] && time < GAP[1];
}

function film() {
    const cast = folk();
    let n = 0;
    const due = [];
    for (const one of cast)
        for (let time = 0; time <= 15000; time += STEP)
            if (!silent(one, time))
                due.push({ id: one.id, at: time + 20 + dice() * 180, step: [START + time, ...where(one, time).map(part => Math.round(part * 1000) / 1000)] });
    const answers = [];
    for (let time = 200; time <= 15000; time += 200) {
        const players = cast.map(one => ({
            id: one.id, name: one.name, me: one.id === "id0", agent: one.agent,
            path: due.filter(each => each.id === one.id && each.at <= time && each.at > time - 200).map(each => each.step).sort((a, b) => a[0] - b[0])
        }));
        n += players.reduce((sum, one) => sum + one.path.length, 0);
        answers.push({ n: n, now: START + time, state: "connected", stay: 30, players: players, says: [] });
    }
    return answers;
}
