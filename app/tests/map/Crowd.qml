import QtQuick
import "../../src/qml"
import "crowd.js" as Crowd

LiveMap {
    property int turn: 0
    readonly property var film: Crowd.film()

    width: 1280
    height: 800
    ask: (since, done) => done(JSON.stringify(film[Math.min(turn++, film.length - 1)]))
}
