.pragma library

const GLASS = [0x5a2e1c, 0x1d3f5e, 0x5c4315, 0x4b2338, 0x1f4a44, 0x6b2a22, 0x33405a, 0x4a3a2c, 0x3a2f55, 0x3f4a22];

function hash(text) {
    let sum = 5381;
    for (const letter of text)
        sum = (Math.imul(sum, 33) + letter.codePointAt(0)) >>> 0;
    return sum;
}

function glaze(id) {
    const number = hash(id);
    const code = GLASS[number % GLASS.length];
    const more = 0.05 * (Math.floor(number / GLASS.length) % 3);
    const parts = [code >> 16, code >> 8 & 255, code & 255].map(part => part / 255 + (1 - part / 255) * more);
    return Qt.rgba(parts[0], parts[1], parts[2], 1);
}

function pastel(id) {
    const tone = glaze(id);
    return Qt.hsva(Math.max(tone.hsvHue, 0), Math.min(tone.hsvSaturation * 0.46, 0.34), 0.90 + 0.08 * tone.hsvValue, 1);
}
