// AAProdigy - the pages around the phone's picture, and the fingers on it, always dark, in Material Design 3 with the colours of SPAppstore. The program draws the
// picture itself, over everything here (src/screen.c), and sets the properties below from what it knows (src/shell.cpp).
import QtQuick 2.0

Item {
    id: plane
    width: 768; height: 1024

    // ---- set by the program ----
    property int safeX: 0
    property int safeY: 0
    property int safeWidth: 0
    property int safeHeight: 0
    property int freeY: 0                          // on the home screen a banner of the unit covers what is above
    property int viewX: 0                          // the phone's picture: the whole place, in the small view all that is free
    property int viewY: 0
    property int viewWidth: 0
    property int viewHeight: 0
    property int knobSize: 76                      // the two buttons on it in the small view; the program leaves holes in the picture for them
    property int knobY: 0
    property int gearX: 0
    property int fullX: 0
    property int layoutState: 0                    // 3: a place on the home screen, 4: full screen
    property int mouseOnly: 0
    property int stage: 0                          // 1 to 6: how far the connection is, 7 ended, 8 failed
    property int got: 0                            // the last step reached, kept when it fails there
    property int connected: 0
    property int projecting: 0
    property int videoBad: 0                       // 1: the decoder does not work, 2: it is left alone until the user wants it, 3: an IHU 3.0's did not start, twice
    property int planeRows: 0                      // an IHU 3.0: the unit itself draws the picture under this window, so many rows from the top of the place
    property int stockApp: 0
    property int identity: 0                       // 1: the certificate is good, 2: it cannot be used, 3: there is none, 0: not looked yet
    property bool lacking: identity > 1
    property int guiding: 0
    property int sign: 0
    property int playing: 0
    property string head: ""
    property string detail: ""
    property string turn: ""
    property string distance: ""
    property string songTitle: ""
    property string songArtist: ""
    property string cover: ""                      // the file of the song's picture
    property string phone: ""
    property string lines: ""
    property string version: ""
    property int resolution: 720
    property int fps: 30
    property int size: 100
    property int dpi: 0                            // a size of the user's own, 0: as "size" says
    property int dpiNormal: 134                    // what size 100 is in dpi
    property int dpiNew: 0
    property int asking: 0                         // a question over the settings, 1: how many dpi, 2: connect the phone anew?, 3: maps on a weak unit?
    function pickSize(v) {
        if (v === 0) { dpiNew = dpi > 0 ? dpi : Math.round(dpiNormal * size / 100); asking = 1; }
        else if (dpi > 0 || v !== size) { command(5, v); askAnew(); }
    }
    function pickDpi() { if (dpiNew !== dpi) { command(15, dpiNew); askAnew(); } else asking = 0; }
    function pickMaps(on) { if (!on) command(12, 0); else if (oldUnit) asking = 3; else mapsOn(); }
    function mapsOn() { command(12, 3); askAnew(); }     // the phone is told of the map at the start as well
    function askAnew() { asking = connected ? 2 : 0; }      // the phone is told these things once, at the start
    function connectAnew() { asking = 0; leaf = 0; command(1, 0); if (pages) command(13, 0); }
    function step(n) { dpiNew = Math.max(60, Math.min(400, dpiNew + n)); }
    property int night0: 0                         // the colours of Android Auto itself, not of these pages
    property int mic: 1
    property int wireless: 1
    property int radioGuidance: 1
    property int audioManifest: -1
    property int audioReported: -1
    property int categoryManifest: -1
    property int categoryReported: -1
    property int display: 2
    property int fullScreen: 1                     // by itself, when it is opened and when the car starts
    property int oldUnit: 0                        // 1: an IHU 3.0
    property int mapHeld: 0                        // the live map is left alone, as a run ended while it was starting
    property int map: 0                            // a small map on the driver display, 1: when no route runs, 2: always, 3: a live one
    property int pages: 0                          // 1: these pages although the phone's picture could be shown, from the small view's gear

    signal fullScreenAsked()
    signal command(int what, int value)            // 1 try again, 2 back to Android Auto, 3 resolution, 4 fps, 5 size, 6 colours, 7 microphone, 8 wireless, 9 the decoder all the same, 10 a key, 11 the driver display, 12 its map, 13 the pages instead of the phone's picture, 14 full screen by itself, 15 the size in dpi
    signal finger(int kind, int id, int x, int y)  // 0 down, 1 up, 2 moved, 3 that was all of a move; 1/10000 of the picture

    property bool full: layoutState === 4
    property bool small: layoutState === 3
    property bool showing: (full || (small && planeRows === 0)) && projecting === 1 && videoBad === 0 && pages === 0
    property int leaf: 0                           // 0 home, 1 settings, 2 log
    function openSettings() { leaf = 1; command(13, 1); fullScreenAsked(); }
    function openPhone() { if (pages) command(13, 0); else command(2, 0); }
    function openFull() { if (stage === 6 && projecting === 0 && pages === 0) command(2, 0); fullScreenAsked(); }      // left in the phone's menu: back to it at once
    onStageChanged: { if (stage < 7) got = stage; }
    onConnectedChanged: { if (!connected) { got = 0; if (asking === 2) asking = 0; } }
    onLeafChanged: asking = 0
    onFullChanged: asking = 0
    onShowingChanged: { if (showing) leaf = 0; }

    // ---- the colours, by the role they play: Material Design 3, dark, as SPAppstore ----
    property color back: "#131314"
    property color card: "#1e1f20"
    property color raised: "#2b2c2e"               // what can be pressed, and is not the main thing
    property color line: "#444746"
    property color ink: "#e3e3e3"
    property color soft: "#c4c7c5"
    property color primary: "#a8c7fa"              // the main thing to do
    property color overPrimary: "#062e6f"
    property color tonal: "#364050"
    property color overTonal: "#d7e3f8"
    property color chosen: "#004a77"               // the one that is used, and signs
    property color overChosen: "#c2e7ff"
    property color wrong: "#f2b8b5"

    Rectangle {                                    // everything outside of the app's place stays see-through
        x: plane.safeX; y: plane.safeY; width: plane.safeWidth; height: plane.safeHeight
        color: plane.showing && plane.full ? (plane.planeRows > 0 ? "transparent" : "black") : plane.back
    }

    // ---- above the small view ----
    Banner { objectName: "banner"; visible: plane.small && height >= 110; x: plane.safeX; y: plane.safeY; width: plane.safeWidth; height: plane.freeY - plane.safeY }

    // ---- the phone's picture: only the fingers on it ----
    Item {
        id: glass
        visible: plane.showing
        x: plane.viewX; y: plane.viewY; width: plane.viewWidth; height: plane.planeRows > 0 ? plane.planeRows : plane.viewHeight
        Rectangle { anchors.fill: parent; color: "black"; visible: plane.planeRows === 0 }
        function tell(kind, id, x, y) {
            plane.finger(kind, id, Math.round(x * 10000 / Math.max(1, width)), Math.round(y * 10000 / Math.max(1, height)));
        }
        MultiPointTouchArea {
            anchors.fill: parent
            enabled: plane.showing && plane.mouseOnly === 0
            minimumTouchPoints: 1; maximumTouchPoints: 5
            onPressed: { for (var i = 0; i < touchPoints.length; i++) glass.tell(0, touchPoints[i].pointId, touchPoints[i].x, touchPoints[i].y); }
            onUpdated: {
                for (var i = 0; i < touchPoints.length; i++) glass.tell(2, touchPoints[i].pointId, touchPoints[i].x, touchPoints[i].y);
                glass.tell(3, 0, 0, 0);
            }
            onReleased: { for (var i = 0; i < touchPoints.length; i++) glass.tell(1, touchPoints[i].pointId, touchPoints[i].x, touchPoints[i].y); }
            onCanceled: { for (var i = 0; i < touchPoints.length; i++) glass.tell(1, touchPoints[i].pointId, touchPoints[i].x, touchPoints[i].y); }
        }
        MouseArea {
            anchors.fill: parent
            enabled: plane.showing && plane.mouseOnly === 1
            visible: enabled
            onPressed: glass.tell(0, 0, mouse.x, mouse.y)
            onPositionChanged: { glass.tell(2, 0, mouse.x, mouse.y); glass.tell(3, 0, 0, 0); }
            onReleased: glass.tell(1, 0, mouse.x, mouse.y)
            onCanceled: glass.tell(1, 0, 0, 0)
        }
    }

    // ---- the small view with the phone's picture in it: two buttons on it, at the top right ----
    Item {
        visible: plane.showing && plane.small
        Knob { objectName: "smallGear"; strong: true; width: plane.knobSize; height: width; sign: "settings"; x: plane.gearX; y: plane.knobY; onHit: plane.openSettings() }
        Knob { objectName: "smallFull"; strong: true; width: plane.knobSize; height: width; sign: "full"; x: plane.fullX; y: plane.knobY; onHit: plane.openFull() }
    }

    // ---- the small view without it ----
    Item {
        id: tile
        visible: plane.small && !plane.showing
        x: plane.safeX + 28; y: plane.freeY + 16; width: plane.safeWidth - 56; height: plane.safeY + plane.safeHeight - plane.freeY - 32
        property bool live: plane.stage === 6
        property bool song: live && plane.songTitle !== ""
        MouseArea { anchors.fill: parent; onClicked: plane.openFull() }
        Turn { visible: tile.live && plane.guiding === 1; width: parent.width - 108; height: tile.song ? parent.height - 130 : parent.height; large: 60 }
        Column {
            visible: !(tile.live && plane.guiding === 1)
            width: parent.width - 108; spacing: 10
            y: ((tile.song ? parent.height - 130 : parent.height) - height) / 2
            Text { width: parent.width; elide: Text.ElideRight; font.pixelSize: 40; color: plane.ink; textFormat: Text.PlainText
                   text: tile.live ? "Android Auto" : plane.lacking ? "One thing is missing" : plane.head }
            Text { width: parent.width; visible: text !== ""; wrapMode: Text.WordWrap; maximumLineCount: 4; elide: Text.ElideRight; font.pixelSize: 26; color: plane.soft; textFormat: Text.PlainText
                   text: tile.live ? "Tap to open it" + (plane.phone !== "" ? ". " + plane.phone : "") : plane.lacking ? "Tap to see what" : plane.detail }
        }
        Song { visible: tile.song; anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
               height: 110 }
        Knob { objectName: "gear"; strong: true; width: 92; height: 92; sign: "settings"; anchors { right: parent.right; top: parent.top } onHit: plane.openSettings() }
    }

    // ---- in full screen, as long as there is no picture ----
    Item {
        id: page
        property int touched: -1                   // of the bar below
        visible: plane.full && !plane.showing
        x: plane.safeX + 24; y: plane.safeY + 20; width: plane.safeWidth - 48; height: plane.safeHeight - 20 - 116

        // -- home --
        Item {
            anchors.fill: parent
            visible: plane.leaf === 0
            Card {
                id: status
                width: parent.width; height: plane.lacking ? parent.height : 416
                Rectangle {
                    id: badge
                    x: 28; y: 28; width: 112; height: 112; radius: 28; color: plane.chosen
                    Image { anchors.centerIn: parent; width: 88; height: 88; source: "icons/android-on.png" }
                }
                Column {
                    anchors { left: badge.right; leftMargin: 24; right: parent.right; rightMargin: 24; verticalCenter: badge.verticalCenter }
                    Text { text: plane.phone !== "" && plane.connected ? plane.phone : "Android Auto"; textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; color: plane.soft; font.pixelSize: 24 }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText
                        text: plane.identity === 3 ? "No certificate could be loaded" : plane.identity === 2 ? "Your certificate cannot be used"
                            : plane.videoBad ? "Connected, but there is no picture" : plane.stage === 6 && plane.projecting === 0 ? "Android Auto is connected" : plane.head
                        color: plane.stage === 8 || plane.lacking || plane.videoBad ? plane.wrong : plane.ink; font.pixelSize: 36
                    }
                }
                Text {
                    x: 28; y: 160; width: parent.width - 56; height: 104; visible: !plane.lacking
                    wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.PlainText
                    text: plane.videoBad === 2 ? "The last run ended while the car's video decoder was starting, so it is left alone. Try it only when parked."
                        : plane.videoBad === 3 ? "The car's video decoder did not start, twice. Unplug the phone, wait ten seconds and plug it in again."
                        : plane.videoBad ? "The car's video decoder could not be used. The log says at which step." : plane.detail
                    color: plane.soft; font.pixelSize: 25
                }
                Row {                              // how far the connection is
                    x: 28; y: 268; spacing: 8; visible: !plane.lacking
                    Repeater {
                        model: ["Link", "Hello", "Secure", "Consent", "Setup", "Open", "Run"]
                        Item {
                            width: (status.width - 56 - 48) / 7; height: 32
                            property int reached: plane.stage === 6 ? 7 : Math.max(plane.got, plane.connected)
                            Rectangle {
                                id: bar
                                width: parent.width; height: 6; radius: 3
                                property bool here: index === parent.reached && plane.connected > 0 && plane.stage < 7
                                color: index < parent.reached || (index === 0 && plane.connected) || here ? plane.primary : plane.line
                                SequentialAnimation on opacity {
                                    running: bar.here && page.visible; loops: Animation.Infinite
                                    onRunningChanged: { if (!running) bar.opacity = 1; }
                                    NumberAnimation { from: 1; to: 0.3; duration: 700 }
                                    NumberAnimation { from: 0.3; to: 1; duration: 700 }
                                }
                            }
                            Text { y: 10; text: modelData; color: plane.soft; font.pixelSize: 20 }
                        }
                    }
                }
                Row {
                    x: 28; y: 322; spacing: 16; visible: !plane.lacking
                    Press { visible: plane.videoBad === 2; width: 300; strong: true; label: "Try anyway"; onHit: plane.command(9, 0) }
                    Press { visible: plane.stage === 6 && (plane.projecting === 0 || plane.pages === 1) && plane.videoBad === 0; width: 360; strong: true; label: "Back to Android Auto"; onHit: plane.openPhone() }
                    Press { width: 240; strong: plane.stage > 6; label: "Try again"; onHit: plane.command(1, 0) }
                }
                Column {                           // the one thing the user has to bring
                    visible: plane.lacking
                    x: 28; y: 176; width: parent.width - 56; spacing: 18
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: plane.ink; font.pixelSize: 26
                           text: plane.identity === 2 ? "The two certificate files you put on the USB stick do not belong together, or are damaged. The log says more."
                                                      : "The built-in certificate could not be loaded. The app file may be damaged; reinstalling it should help. The log says more." }
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: plane.soft; font.pixelSize: 26; lineHeight: 1.25; textFormat: Text.PlainText
                           text: plane.identity === 2 ? "Take those two files off the stick to fall back to the built-in certificate, or replace them with a matching headunit.crt and headunit.key."
                                                      : "Android Auto+ ships with a certificate, so normally you need bring nothing. To use your own instead, put a matching headunit.crt and headunit.key in a folder named AAProdigy on a USB stick." }
                }
            }
            Card {
                id: way
                visible: !plane.lacking && plane.stage === 6 && plane.guiding === 1
                anchors { top: status.bottom; topMargin: 16 }
                width: parent.width; height: 150
                Turn { x: 24; width: parent.width - 48; height: parent.height }
            }
            Card {
                visible: !plane.lacking && plane.stage === 6 && plane.songTitle !== ""
                anchors { bottom: parent.bottom }
                width: parent.width; height: 124
                Song { x: 24; width: parent.width - 40; height: parent.height }
            }
            Card {                                 // nothing connected: the two ways
                visible: !plane.lacking && !plane.connected
                anchors { top: status.bottom; topMargin: 16; bottom: parent.bottom }
                width: parent.width; clip: true
                Text { x: 28; y: 20; width: parent.width - 56; wrapMode: Text.WordWrap; color: plane.soft; font.pixelSize: 24; lineHeight: 1.15; textFormat: Text.PlainText
                       text: "By cable: plug the phone in and unlock it." + " It does not matter if it is plugged in already. While this app is open, the car's own Android Auto leaves the phone alone."
                           + (plane.wireless ? "\n\nBy Wi-Fi: join the car to the phone's hotspot. In Android Auto's settings on the phone, tap Version ten times for the developer mode, then menu: Start head unit server." : "") }
            }
        }

        // -- settings --
        Column {
            objectName: "settings"; visible: plane.leaf === 1
            property int lineHeight: plane.mic ? 88 : 80       // room for one more card
            property int cardHeight: plane.mic ? 116 : 96
            id: rows
            width: parent.width; spacing: plane.mic ? 16 : 12
            Item {
                width: parent.width; height: 60
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Settings"; color: plane.ink; font.pixelSize: 38 }
                Press { visible: plane.stage === 6 && plane.videoBad === 0; anchors.right: parent.right; width: 330; height: 60; strong: true; label: "Open Android Auto"; onHit: plane.openPhone() }
            }
            Card {                                 // how Android Auto looks
                width: parent.width; height: looks.height + 8
                Column {
                    id: looks
                    y: 4; width: parent.width
                    Choice { width: parent.width; height: rows.lineHeight; name: "Theme"; values: [0, 1, 2]; texts: ["Auto", "Light", "Dark"]; now: plane.night0; onPicked: plane.command(6, value) }
                    Choice { width: parent.width; height: rows.lineHeight; name: "Size"; values: [80, 100, 125, 0]; texts: ["Small", "Normal", "Large", plane.dpi > 0 ? plane.dpi + " dpi" : "DPI"]; now: plane.dpi > 0 ? 0 : plane.size; onPicked: plane.pickSize(value) }
                    Choice { width: parent.width; height: rows.lineHeight; name: "Resolution"; values: [480, 720, 1080]; texts: ["480p", "720p", "1080p"]; now: plane.resolution; onPicked: { if (value !== now) { plane.command(3, value); plane.askAnew(); } } }
                    Choice { width: parent.width; height: rows.lineHeight; name: "FPS"; values: [30, 60]; texts: ["30", "60"]; now: plane.fps; onPicked: { if (value !== now) { plane.command(4, value); plane.askAnew(); } } }
                }
            }
            Flip { objectName: "maps"; width: parent.width; height: rows.cardHeight; name: "Maps on the driver display"; now: plane.display > 0 && plane.map > 0 ? 1 : 0; onPicked: plane.pickMaps(value)
                   hint: now && plane.mapHeld ? "Stopped after a restart. Turn off and on to retry." : "Set the driver display application to Map" }
            Row {
                width: parent.width; spacing: rows.spacing
                Flip { objectName: "wifi"; visible: !plane.wireless; width: (parent.width - parent.spacing) / 2; height: rows.cardHeight; name: "Wi-Fi"; hint: "Cable only"; now: plane.wireless; onPicked: plane.command(8, value) }      // as the microphone below
                Flip { objectName: "fullScreen"; width: plane.wireless ? parent.width : (parent.width - parent.spacing) / 2; height: rows.cardHeight; name: "Full screen"; hint: "At start"; now: plane.fullScreen; onPicked: plane.command(14, value) }
            }
            Flip { objectName: "microphone"; visible: !plane.mic; width: parent.width; height: rows.cardHeight; name: "Microphone"; now: plane.mic; onPicked: plane.command(7, value) }      // only for who had it off: else there is no way back
        }

        // -- the last lines of the log --
        Column {
            objectName: "audioTests"; visible: plane.leaf === 3
            width: parent.width; spacing: 16
            Text { text: "Audio test"; color: plane.ink; font.pixelSize: 38 }
            Card {
                width: parent.width; height: 275
                Column {
                    anchors { fill: parent; margins: 20 }
                    spacing: 8
                    Text { text: "Manifest priority: " + (plane.audioManifest < 0 ? "unknown" : plane.audioManifest); color: plane.ink; font.pixelSize: 25 }
                    Text { text: "Sensus priority: " + (plane.audioReported < 0 ? "unknown" : plane.audioReported); color: plane.ink; font.pixelSize: 25 }
                    Text { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 22
                           color: plane.audioManifest >= 0 && plane.audioReported >= 0 && plane.audioManifest !== plane.audioReported ? plane.wrong : plane.soft
                           text: plane.audioManifest < 0 || plane.audioReported < 0 ? "Comparison unavailable" : plane.audioManifest === plane.audioReported ? "Priorities match" : "MISMATCH: Sensus has not applied the manifest value" }
                    Text { text: "2 = navigation; 3 = telephone"; color: plane.soft; font.pixelSize: 20 }
                    Text { text: "Category: manifest " + (plane.categoryManifest < 0 ? "?" : plane.categoryManifest) + "; Sensus startup " + (plane.categoryReported < 0 ? "?" : plane.categoryReported); color: plane.ink; font.pixelSize: 22 }
                    Text { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 20
                           color: plane.categoryManifest >= 0 && plane.categoryReported >= 0 && plane.categoryManifest !== plane.categoryReported ? plane.wrong : plane.soft
                           text: plane.categoryManifest < 0 || plane.categoryReported < 0 ? "Category comparison unavailable" : plane.categoryManifest === plane.categoryReported ? "Category matches at startup" : "Category MISMATCH at startup" }
                    Text { text: "0 Nav, 1 Media, 2 Phone, 3 Other"; color: plane.soft; font.pixelSize: 20 }
                }
            }
            Flip { objectName: "guidanceOverRadio"; width: parent.width; height: 110; name: "Guidance over radio"; now: plane.radioGuidance
                   hint: "Applied to the next voice focus request"; onPicked: plane.command(16, value) }
            Text { width: parent.width; wrapMode: Text.WordWrap; color: plane.soft; font.pixelSize: 22
                   text: "Music is disabled. Category and priority require another build; restart or reinstall may be required. Microphone and driver display are in Settings." }
        }
        Item {
            visible: plane.leaf === 2
            anchors.fill: parent
            Text { id: logs; text: "Log"; color: plane.ink; font.pixelSize: 38 }
            Text { anchors { right: parent.right; baseline: logs.baseline }
                   text: "Android Auto+ " + plane.version; color: plane.soft; font.pixelSize: 22 }
            Card {
                anchors { top: logs.bottom; topMargin: 12; bottom: parent.bottom }
                width: parent.width; clip: true
                Text { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
                       text: plane.lines; textFormat: Text.PlainText; color: plane.soft; font.pixelSize: 18; wrapMode: Text.WrapAnywhere }
            }
        }
    }

    // ---- the bar at the bottom ----
    Rectangle {
        visible: page.visible
        x: plane.safeX; y: plane.safeY + plane.safeHeight - 100; width: plane.safeWidth; height: 100
        color: plane.card
        Row {
            anchors.fill: parent
            Repeater {
                model: ["home", "settings", "log", "settings"]
                Item {
                    width: plane.safeWidth / 4; height: 100
                    Rectangle { x: (parent.width - width) / 2; y: 9; width: 116; height: 52; radius: 26; color: plane.leaf === index ? plane.chosen : page.touched === index ? plane.raised : "transparent" }
                    Image { x: (parent.width - width) / 2; y: 15; width: 40; height: 40; smooth: true; source: "icons/" + modelData + ".png" }
                    Text { y: 65; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: ["Home", "Settings", "Log", "Audio"][index]; font.pixelSize: 20; font.bold: plane.leaf === index; color: plane.leaf === index ? plane.ink : plane.soft }
                    MouseArea { anchors.fill: parent; onPressed: page.touched = index; onReleased: page.touched = -1; onCanceled: page.touched = -1; onClicked: { plane.leaf = index; if (index === 0 && plane.stage !== 6 && plane.pages) plane.command(13, 0); } }
                }
            }
        }
    }

    // ---- a question over all of it ----
    Item {
        visible: page.visible && plane.asking > 0
        x: plane.safeX; y: plane.safeY; width: plane.safeWidth; height: plane.safeHeight
        Rectangle { anchors.fill: parent; color: "black"; opacity: 0.6 }
        MouseArea { objectName: "beside"; anchors.fill: parent; onClicked: plane.asking = 0 }
        Rectangle {
            anchors.centerIn: parent
            width: 660; height: words.height + 56; radius: 28; color: plane.raised
            MouseArea { anchors.fill: parent }     // a finger between the buttons does not close it
            Column {
                id: words
                x: 28; y: 28; width: parent.width - 56; spacing: 24
                Text { width: parent.width; color: plane.ink; font.pixelSize: 34; text: plane.asking === 1 ? "Size in dpi" : plane.asking === 3 ? "This head unit lacks power" : "Reconnect the phone?" }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: plane.soft; font.pixelSize: 25
                       text: plane.asking === 1 ? "Higher is larger. Normal is " + plane.dpiNormal + "."
                           : plane.asking === 3 ? "Don't expect good performance with maps on the driver display."
                           : "The change shows after that. Music stops for a few seconds." }
                Row {
                    visible: plane.asking === 1; spacing: 12
                    Press { width: 104; label: "-10"; onHit: plane.step(-10) }
                    Press { width: 104; label: "-1"; onHit: plane.step(-1) }
                    Text { width: 140; height: 76; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: plane.dpiNew; color: plane.ink; font.pixelSize: 46 }
                    Press { width: 104; label: "+1"; onHit: plane.step(1) }
                    Press { width: 104; label: "+10"; onHit: plane.step(10) }
                }
                Row {
                    spacing: 16
                    Press { width: 294; label: plane.asking === 2 ? "Later" : "Cancel"; onHit: plane.asking = 0 }
                    Press { width: 294; strong: true; label: plane.asking === 1 ? "Use this size" : plane.asking === 3 ? "Turn on anyway" : "Reconnect"
                            onHit: { if (plane.asking === 1) plane.pickDpi(); else if (plane.asking === 3) plane.mapsOn(); else plane.connectAnew(); } }
                }
            }
        }
    }
}
