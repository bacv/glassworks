.pragma library

const LONGEST = 240;
const MOST = 6;
const FADE = 1.2;
const WIDE = 340;
const GAP = 6;
const EDGE = 8;
const TURN = 26;
const PAD = [22, 11];
const CELL = 570 / 64;

let count = 0;

function clean(text) {
    return [...text].slice(0, LONGEST).map(letter => letter.codePointAt(0) < 32 || letter === "\u007f" ? " " : letter).join("").replace(/ {2,}/g, " ").replace(/^ | $/g, "");
}

function measure(line, cells) {
    return line.split(" ").reduce((sum, word, i) => sum + Math.round(cells(i ? ` ${word}` : word) * CELL), 0);
}

function ruler(line, scale, cells) {
    return {
        scale: scale,
        across: text => (Math.max(...text.split("\n").map(part => measure(part, cells))) + 2) * scale,
        down: text => text.split("\n").length * line
    };
}

function broken(text, rule) {
    const fits = part => rule.across(part) <= WIDE * rule.scale + 0.001;
    const lines = [""];
    for (let word of text.split(" ").filter(part => part !== "")) {
        while (!fits(word)) {
            const letters = [...word];
            let many = letters.length - 1;
            while (many > 1 && !fits(letters.slice(0, many).join("")))
                many--;
            lines.push(letters.slice(0, many).join(""));
            word = letters.slice(many).join("");
        }
        const last = lines[lines.length - 1];
        const longer = last === "" ? word : `${last} ${word}`;
        if (fits(longer))
            lines[lines.length - 1] = longer;
        else
            lines.push(word);
    }
    return lines.filter(line => line !== "").join("\n");
}

function speaker() {
    return { notes: [], side: 0, swing: 0, slide: null, span: null };
}

function ease(from, to, delta, rate) {
    return from === null ? to : from + (to - from) * (1 - Math.exp(-delta * rate));
}

function between(value, low, high) {
    return Math.max(low, Math.min(high, value));
}

function say(one, text, stay, rule) {
    const said = clean(text);
    if (said === "")
        return [];
    const words = broken(said, rule);
    const note = {
        words: words, letters: [...words], born: ++count, left: stay, lift: null,
        full: rule.across(words), wide: 4 * rule.scale, tall: rule.down(""), seen: 0, want: 0,
        age: 0, takes: between([...said].length * 0.028, 0.25, 2.2), x: 0, y: 0, alpha: 0
    };
    reveal(note);
    one.notes.push(note);
    return one.notes.splice(0, one.notes.length - MOST);
}

function reveal(note) {
    const share = Math.min(1, Math.fround(Math.fround(note.age) / Math.fround(note.takes)));
    const size = note.letters.length;
    let end = Math.floor(share * size);
    while (end < size && note.letters[end] !== " " && note.letters[end] !== "\n")
        end++;
    note.want = share >= 1 || end === size ? size : end;
}

function grow(note, delta, rule) {
    const part = note.letters.slice(0, note.want);
    const goal = rule.across(part.join(""));
    const half = 0.5 * rule.scale;
    note.wide = goal - note.wide < half ? goal : ease(note.wide, goal, delta, 20);
    note.tall = rule.down(part.join(""));
    if (note.wide >= goal - half) {
        note.seen = note.want;
        return;
    }
    let fits = part.length;
    while (fits > 0 && rule.across(part.slice(0, fits).join("")) > note.wide + half)
        fits--;
    note.seen = Math.max(fits, note.seen);
}

function age(one, delta, rule) {
    for (const note of one.notes) {
        grow(note, delta, rule);
        if (note.seen === note.letters.length)
            note.left -= delta;
    }
    const over = one.notes.filter(note => note.left <= 0);
    one.notes = one.notes.filter(note => note.left > 0);
    return over;
}

function turn(one, way) {
    if (one.side === 0)
        one.swing = way;
    one.side = way;
}

function newest(one) {
    return one.notes[one.notes.length - 1];
}

function sides(talking, mine, middle, delta, rule) {
    let latest = null;
    for (const one of talking) {
        if (one === mine)
            continue;
        const off = one.foot.x - middle;
        if (one.side === 0 || Math.abs(off) > TURN * rule.scale)
            turn(one, off >= 0 ? -1 : 1);
        if (latest === null || newest(one).born > newest(latest).born)
            latest = one;
    }
    if (mine)
        turn(mine, latest ? -latest.side : -1);
    for (const one of talking)
        one.swing += between(one.side - one.swing, -delta * 9, delta * 9);
}

function start(foot, block, wide, swing) {
    return foot - block / 2 + (block - wide) * (1 - swing) / 2;
}

function meet(a, b, room) {
    return a.x - room < b.x + b.wide && b.x < a.x + a.wide + room && a.y - room < b.y + b.tall && b.y < a.y + a.tall + room;
}

function layout(talking, mine, middle, screen, delta, rule) {
    const scale = rule.scale;
    const edge = EDGE * scale;
    sides(talking, talking.includes(mine) ? mine : null, middle, delta, rule);
    const list = [];
    for (const one of talking) {
        const block = Math.max(...one.notes.map(note => note.full)) + PAD[0] * scale;
        one.span = ease(one.span, block, delta, 12);
        const left = one.foot.x - block / 2;
        const shift = between(left, edge, Math.max(edge, screen.width - block - edge)) - left;
        one.slide = ease(one.slide, shift, delta, 12);
        for (const note of one.notes)
            list.push({ note: note, one: one, block: block, shift: shift });
    }
    list.sort((a, b) => b.note.born - a.note.born);
    list.forEach((each, i) => {
        const note = each.note;
        const one = each.one;
        const wide = note.full + PAD[0] * scale;
        const tall = note.tall + PAD[1] * scale;
        each.pile = i;
        each.box = { x: start(one.foot.x, each.block, wide, one.swing) + each.shift, y: Math.min(one.foot.y, screen.height - edge) - tall, wide: wide, tall: tall };
        let moved = true;
        while (moved) {
            moved = false;
            for (let k = 0; k < i; k++) {
                if (!meet(each.box, list[k].box, (GAP - 0.5) * scale))
                    continue;
                each.box.y = list[k].box.y - tall - GAP * scale;
                moved = true;
                const old = list[k].pile;
                for (let m = 0; m < i; m++)
                    if (list[m].pile === old)
                        list[m].pile = each.pile;
            }
        }
    });
    const down = {};
    for (const each of list)
        if (each.note === newest(each.one))
            down[each.pile] = Math.max(down[each.pile] ?? 0, edge - each.box.y);
    for (const each of list) {
        const note = each.note;
        const one = each.one;
        note.lift = ease(note.lift, each.box.y + (down[each.pile] ?? 0) - one.foot.y, delta, 14);
        note.x = start(one.foot.x, one.span, note.wide + PAD[0] * scale, one.swing) + one.slide;
        note.y = one.foot.y + note.lift;
        note.alpha = between(note.left / FADE, 0, 1);
    }
}

function step(speakers, mine, middle, screen, delta, rule) {
    const over = [];
    for (const one of speakers)
        over.push(...age(one, delta, rule));
    const talking = speakers.filter(one => one.notes.length > 0);
    if (talking.length)
        layout(talking, mine, middle, screen, delta, rule);
    for (const one of talking) {
        for (const note of one.notes) {
            note.age += delta;
            reveal(note);
        }
    }
    return over;
}
