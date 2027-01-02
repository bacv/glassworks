import QtQuick
import "../../src/qml"
import "sample.js" as Sample

LiveMap {
    property int turn: 0

    width: 1280
    height: 800
    ask: (since, done) => done(JSON.stringify(Sample.answers[turn++ % Sample.answers.length]))
}
