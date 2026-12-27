// SPDX-License-Identifier: MIT
// Files. The unit has Qt 5.1: QtQuick 2.0 and ES5 JavaScript only.
// The window covers the whole screen and is see-through; the kit's host/tile.cpp says which part of it is ours.
// This page asks and shows. What may be changed is decided by src/files.rs, whatever is asked here.
import QtQuick 2.0

Item {
    id: root
    width: 768
    height: 1024

    // set by the host
    property int placeX: 0
    property int placeY: 0
    property int placeWidth: 0
    property int placeHeight: 0
    property int banner: 0                  // the height above the place where the unit takes the touches
    property int full: 0
    property string reply: ""               // JSON: src/lib.rs has the kinds
    signal wantsFullScreen()
    signal asked(string what)               // the fields on lines of their own

    property string base: "file://"         // in front of a path; the tests have the unit's folders elsewhere
    property var places: []
    readonly property var sticks: places.filter(function (p) { return p.kind === "usb"; })
    property var usbRequest: null
    property int usbIndex: 0
    property bool rootCopy: false
    property string path: ""                // the open folder, whole; "" shows the places
    property string entry: ""                 // the place through which it was opened: there "back" leaves it
    property var rows: []                   // [name, folder, size, date, hidden]
    property bool into: false               // things may be put here, and taken away
    property bool more: false
    property bool loading: false
    property string error: ""
    property string space: ""
    property var picked: ({})               // "/" + name -> true: a name alone could be one of JavaScript's own
    property int pickedCount: 0
    property var carry: null                // {move, items, from}: chosen, and to be put somewhere
    property string opening: ""
    property var view: null                 // the open file
    property var lines: []
    property int turned: 0
    property bool deleting: false           // the question
    property var job: null
    property string made: ""                // the new folder
    property var spots: ({})                // path -> how far its list was scrolled
    readonly property int rowHeight: 80

    onReplyChanged: if (reply !== "") take(JSON.parse(reply))

    function take(r) {
        if (r.is === "places") {
            // A job refreshes free space after completion. Keep the picker
            // open if the mounts have not changed while that reply was in flight.
            var nextSticks = r.rows.filter(function (p) { return p.kind === "usb"; });
            if (usbRequest && (nextSticks.length !== sticks.length ||
                    nextSticks.some(function (s, i) { return s.path !== sticks[i].path; }))) {
                usbRequest = null;
                say("USB sticks changed. Choose the destination again.");
            }
            places = r.rows;
            // the stick has been pulled out
            var stick = volume(path), there = places.some(function (p) { return volume(p.path) === stick; });
            if (/^\\UH/i.test(path) && !there) { leave(); say("The USB stick is gone"); }
            if (carry && /^\\UH/i.test(carry.from) && !places.some(function (p) { return volume(p.path) === volume(carry.from); })) carry = null;
        } else if (r.is === "list") {
            if (r.path !== path && r.path !== "") return;
            loading = false; opening = "";
            error = r.error ? reason(r.error) : "";
            rows = r.rows || [];
            into = !!r.into; more = !!r.more; made = r.made || "";
            space = r.size ? size(r.free) + " free of " + size(r.size) : "";
            choose({}); deleting = false;
            var at = spots[path] || 0;
            for (var i = 0; made !== "" && i < rows.length; i++) if (rows[i][0] === made) at = (i - 1) * rowHeight;
            list.contentY = Math.max(0, Math.min(at, rows.length * rowHeight - list.height));
        } else if (r.is === "folder") {
            loading = false;
            say("No folder made: " + reason(r.error));
        } else if (r.is === "open") {
            if (r.path !== opening) return;
            opening = ""; loading = false;
            if (r.error) { say(reason(r.error)); return; }
            turned = 0;
            lines = r.kind === "text" ? r.text.split("\n") : [];
            view = r;
        } else if (r.is === "job") {
            if (!r.end) { job = r; return; }
            job = null;
            if (r.what === "tree") {
                if (r.stopped) { say("Stopped. No inventory saved."); return; }
                notice.title = r.error ? "Tree export failed" : r.skipped ? "Tree saved with gaps" : "System tree saved";
                notice.body = r.error ? reason(r.error) : r.output + "\n" + count(r.files, "file") + ", " + count(r.folders, "folder")
                    + (r.skipped ? ". See " + count(r.skipped, "error") + " in the inventory." : ".");
                notice.visible = true;
                return;
            }
            if (r.what === "usb" && (rootCopy || r.error || r.stopped || r.skipped)) {
                notice.title = r.error ? "Copy not finished" : r.stopped ? "Copy stopped" : r.skipped ? "Copied with gaps" : "System folders copied";
                var summary = count(r.files, "file") + ", " + count(r.folders, "folder");
                notice.body = r.needed > 0
                    ? "Not enough space. The files need at least " + size(r.needed) + ". " + size(r.available) + " is free. Try fewer folders."
                    : (r.error ? reason(r.error) + ".\n" : "") + (r.output ? r.output + "\n" : "")
                      + summary + (r.skipped ? ". Skipped " + count(r.skipped, "item") + ". First skipped: " + r.first : ".");
                rootCopy = false;
                if (!r.error && !r.stopped && !r.skipped) choose({});
                notice.visible = true;
                return;
            }
            var done = { usb: "Copied ", copy: "Copied ", move: "Moved ", "delete": "Deleted " }[r.what] + count(r.files, "file");
            if (r.what === "usb" && r.output)
                done = (r.files ? done : "Copied") + " to " + r.output;
            if (r.what === "delete" && !r.files && !r.stopped && !r.error) done = "Deleted";            // empty folders
            if (r.what !== "delete" && carry) {                       // what has arrived is not put there again
                var rest = carry.items.slice(r.items);
                carry = rest.length && (r.error || r.stopped) ? { move: carry.move, items: rest, from: carry.from } : null;
            }
            if (r.error || r.skipped) {
                notice.title = r.error ? "Not finished" : "Some files are left out";
                notice.body = (r.error ? reason(r.error) + ". " : "") + done + "."
                    + (r.skipped ? " " + count(r.skipped, "file") + " stayed where " + (r.skipped === 1 ? "it was: " : "they were, the first is ") + r.first : "");
                notice.visible = true;
            } else say(r.stopped ? "Stopped. " + done : done);
            if (r.what === "usb") {
                if (!r.error && !r.stopped && !r.skipped) choose({});
            } else if (path !== "") load();
        }
    }

    function reason(n) {
        if (n === 2 || n === 3) return "It is no longer there";
        if (n === 5 || n === 32 || n === 33) return "The unit does not allow it, or is using it";
        if (n === 8 || n === 14) return "The unit has no memory left";
        if (n === 19) return "The stick is write-protected";
        if (n === 39 || n === 112) return "There is not enough space";
        if (n === 21 || n === 55 || n === 1110 || n === 1167) return "The stick is gone";
        if (n === 206) return "A path would be too long";
        if (n === 100001) return "This location is protected";
        if (n === 100002) return "A folder cannot go into itself";
        if (n === 100003) return "It is there already";
        return "The disk reports error " + n;
    }
    function count(n, what) { return n + " " + what + (n === 1 ? "" : "s"); }
    function size(n) {
        var units = ["bytes", "KB", "MB", "GB", "TB"], i = 0;
        while (n >= 1000 && i < 4) { n /= 1024; i++; }
        return (i && n < 10 ? n.toFixed(1) : Math.round(n)) + " " + units[i];
    }
    function join(dir, name) { return dir === "\\" ? dir + name : dir + "\\" + name; }
    function volume(p) { return p.split("\\")[1] || ""; }
    function last(p) { return p.substring(p.lastIndexOf("\\") + 1); }
    function title() {
        if (view) return last(view.path);
        if (path === "") return "Places";
        if (path === entry) for (var i = 0; i < places.length; i++) if (places[i].path === path) return places[i].name;
        return last(path);
    }
    // a file name can have any character, also half of one
    function address(p) {
        try { return base + p.split("\\").map(encodeURIComponent).join("/"); } catch (e) { return ""; }
    }
    function say(text) { toast.text = text; hush.restart(); }
    function choose(names) { picked = names; pickedCount = Object.keys(names).length; }
    function pick(name) {
        var p = picked;
        if (p["/" + name]) delete p["/" + name]; else p["/" + name] = true;
        picked = ({}); choose(p);
    }
    function pickAll() {
        var p = {};
        for (var i = 0; i < rows.length; i++)
            if (pickable(rows[i])) p["/" + rows[i][0]] = true;
        choose(Object.keys(p).length === pickedCount ? {} : p);
    }
    function pickPlace(place) {
        // My files is already inside Apps. Do not copy it twice.
        var key = "/" + place.path, next = {};
        Object.keys(picked).forEach(function (old) {
            if (old !== key && key.indexOf(old + "\\") !== 0 && old.indexOf(key + "\\") !== 0) next[old] = true;
        });
        if (!picked[key]) next[key] = true;
        choose(next);
    }
    function chosen() {
        return Object.keys(picked).map(function (n) {
            return path === "" ? n.substring(1) : join(path, n.substring(1));
        });
    }

    function load() { spots[path] = list.contentY; loading = true; asked("list\n" + path); }
    function go(to) {
        if (path !== "") spots[path] = list.contentY;
        choose({}); rows = []; error = ""; space = ""; made = ""; into = false; more = false; opening = "";
        path = to; loading = true;
        asked("list\n" + to);
    }
    function leave() { path = ""; entry = ""; rows = []; view = null; error = ""; opening = ""; made = ""; loading = false; deleting = false; into = false; spots = ({}); choose({}); }
    function back() {
        if (view) view = null;
        else if (pickedCount > 0) choose({});
        else if (path === entry) leave();
        else { spots[path] = 0; go(path.substring(0, path.lastIndexOf("\\")) || "\\"); }
    }
    function tap(row) {
        if (loading) return;
        if (pickedCount > 0) {
            if (pickable(row)) pick(row[0]);
        }
        else if (row[1]) go(join(path, row[0]));
        else if (!carry) { opening = join(path, row[0]); loading = true; asked("open\n" + opening); }
    }
    function lift(move) { carry = { move: move, items: chosen(), from: path }; choose({}); }
    function put() { start(carry.move ? "move" : "copy", [path].concat(carry.items)); }
    function pickable(row) {
        return !carry && !(path === "\\" && /^(UH[0-9]+|\$device|\$bus)$/i.test(row[0]));
    }
    function toUsb(what, items, whole) {
        if (job || usbRequest || loading || carry) return;
        if (!sticks.length) {
            say("Connect a USB stick first");
            asked("places");
            return;
        }
        usbIndex = 0;
        usbRequest = { what: what, items: items, whole: !!whole, root: items.length === 1 && items[0] === "\\" };
        if (sticks.length === 1 && !whole && !usbRequest.root) sendUsb();
    }
    function sendUsb() {
        var request = usbRequest, stick = sticks[usbIndex];
        usbRequest = null;
        if (request && stick) {
            rootCopy = request.root;
            start(request.what, [stick.path].concat(request.items));
        }
    }
    function start(what, fields) {
        if (job || fields.length < (what === "delete" || what === "tree" ? 1 : 2)) return;
        toast.text = "";
        job = { what: what, files: 0, of: 0, permille: 0 };
        asked([what].concat(fields).join("\n"));
    }

    Timer { id: hush; interval: 5000; onTriggered: toast.text = "" }

    Rectangle {
        x: root.placeX; y: root.placeY - root.banner
        width: root.placeWidth; height: root.banner
        visible: root.banner > 0
        color: "#181818"
        Image { id: logo; x: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 14; source: "logo.png" }
        Text { anchors.left: logo.right; anchors.leftMargin: 20; anchors.verticalCenter: logo.verticalCenter; text: "Files"; color: "#ffffff"; font.pixelSize: 44 }
    }

    Rectangle {
        id: page
        x: root.placeX; y: root.placeY
        width: root.placeWidth; height: root.placeHeight
        color: "#181818"
        clip: true

        Item {
            id: head
            width: parent.width; height: 88
            Button {
                id: backButton
                objectName: "back"
                x: 10; y: 8
                width: visible ? 84 : 0
                visible: root.path !== "" || root.view !== null
                picture: "pics/back.png"
                base: "#303030"
                onTapped: root.back()
            }
            Column {
                anchors.left: backButton.right; anchors.leftMargin: 18
                anchors.right: tools.left; anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                Text { width: parent.width; text: root.title(); textFormat: Text.PlainText; elide: Text.ElideMiddle; color: "#ffffff"; font.pixelSize: 32 }
                Text {
                    width: parent.width
                    text: root.view ? root.size(root.view.bytes) + (root.view.date ? ", " + root.view.date : "")
                        : root.path === "" ? "The unit and USB"
                        : root.space !== "" && root.path === root.entry ? root.space + (root.into ? "" : ", view only") : root.path + (root.into || root.loading ? "" : ", view only")
                    textFormat: Text.PlainText; elide: Text.ElideLeft; color: "#a0a0a0"; font.pixelSize: 22
                }
            }
            Row {
                id: tools
                anchors.right: parent.right; anchors.rightMargin: 10
                y: 8
                spacing: 10
                Button {
                    objectName: "treeUsb"
                    visible: root.path === "" && !root.carry && root.pickedCount === 0
                    width: 165; pixels: 23; label: "Tree to USB"; base: "#494039"
                    onTapped: root.toUsb("tree", [], false)
                }
                Button {
                    objectName: "copyRoot"
                    visible: root.path === "" && !root.carry && root.pickedCount === 0
                    width: 148; pixels: 23; label: "Copy root"; base: "#96501f"
                    onTapped: root.toUsb("usb", ["\\"], true)
                }
                Button {
                    objectName: "copyUsb"
                    property bool currentFolder: root.view === null && root.pickedCount === 0
                    visible: !root.carry && (root.path !== "" || root.pickedCount > 0) && !/^UH[0-9]+$/i.test(root.volume(root.path))
                    live: !root.loading && (!currentFolder || root.error === "")
                    width: currentFolder ? 230 : 210; base: "#96501f"
                    label: !currentFolder ? "Copy to USB" : root.path === "\\" ? "Copy root" : "Folder to USB"
                    onTapped: {
                        if (currentFolder) root.toUsb("usb", [root.path], true);
                        else if (root.view) root.toUsb("usb", [root.view.path], false);
                        else root.toUsb("usb", root.chosen(), root.path === "" || root.path === "\\");
                    }
                }
                Button { objectName: "turn"; width: 84; visible: root.view !== null && root.view.kind === "picture" && root.view.fits; picture: "pics/turn.png"; base: "#303030"; onTapped: root.turned = (root.turned + 90) % 360 }
                Button { objectName: "newFolder"; width: 84; visible: root.into && !root.view && root.error === ""; live: !root.loading; picture: "pics/new.png"; base: "#303030"; onTapped: { root.loading = true; root.asked("folder\n" + root.path); } }
                Button { objectName: "fullScreen"; width: 84; visible: !root.full; picture: "pics/full.png"; base: "#303030"; onTapped: root.wantsFullScreen() }
            }
        }

        // the places
        ListView {
            objectName: "places"
            anchors.top: head.bottom; anchors.bottom: foot.top
            width: parent.width
            visible: root.path === "" && !root.view
            clip: true
            model: root.places
            delegate: Rectangle {
                width: ListView.view.width; height: 88
                id: placeLine
                property bool selectable: !root.carry && modelData.kind !== "usb" && modelData.path !== "\\"
                property bool on: root.pickedCount > 0 && root.picked["/" + modelData.path] === true
                color: on ? "#4a2a10" : touch.pressed ? "#303030" : "#181818"
                Image { x: 24; anchors.verticalCenter: parent.verticalCenter; source: modelData.kind === "usb" ? "pics/usb.png" : modelData.kind === "own" ? "pics/own.png" : "pics/disk.png" }
                Column {
                    x: 100; width: parent.width - x - 92; anchors.verticalCenter: parent.verticalCenter
                    Text { width: parent.width; elide: Text.ElideRight; text: modelData.name; textFormat: Text.PlainText; color: "#ffffff"; font.pixelSize: 30 }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: [modelData.note, modelData.size ? root.size(modelData.free) + " free of " + root.size(modelData.size) : ""].filter(function (s) { return s; }).join(", ")
                        visible: text !== ""; color: "#a0a0a0"; font.pixelSize: 22
                    }
                }
                Rectangle { anchors.bottom: parent.bottom; x: 100; width: parent.width - x; height: 1; color: "#303030" }
                MouseArea {
                    id: touch; anchors.fill: parent
                    onClicked: {
                        if (root.pickedCount > 0) {
                            if (placeLine.selectable) root.pickPlace(modelData);
                        } else { root.entry = modelData.path; root.go(modelData.path); }
                    }
                }
                MouseArea {
                    anchors.right: parent.right; width: 88; height: parent.height
                    visible: placeLine.selectable
                    onClicked: root.pickPlace(modelData)
                    Rectangle {
                        anchors.centerIn: parent
                        width: 38; height: 38; radius: 19
                        color: placeLine.on ? "#ff7800" : "transparent"
                        border.width: 2; border.color: placeLine.on ? "#ff7800" : "#888888"
                        Image { anchors.centerIn: parent; visible: placeLine.on; source: "pics/check.png" }
                    }
                }
            }
        }

        // a folder. The rows are looked up by number: there can be thousands
        ListView {
            id: list
            objectName: "rows"
            anchors.top: head.bottom; anchors.bottom: foot.top
            width: parent.width
            visible: root.path !== "" && !root.view
            clip: true
            model: root.rows.length
            delegate: Rectangle {
                id: line
                property var row: root.rows[index] || ["", 0, 0, "", 0]
                property bool on: root.pickedCount > 0 && root.picked["/" + row[0]] === true
                property bool pickable: root.pickable(row)
                width: ListView.view.width; height: root.rowHeight
                color: on ? "#4a2a10" : touch.pressed || root.made !== "" && row[0] === root.made ? "#303030" : "#181818"
                Rectangle {
                    x: 24; anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 18
                    visible: line.pickable
                    color: line.on ? "#ff7800" : "transparent"
                    border.width: 2; border.color: line.on ? "#ff7800" : "#707070"
                    Image { anchors.centerIn: parent; visible: line.on; source: "pics/check.png" }
                }
                Image { x: 84; anchors.verticalCenter: parent.verticalCenter; source: line.row[1] ? "pics/folder.png" : "pics/file.png"; opacity: line.row[4] ? 0.5 : 1 }
                Column {
                    x: 150; width: parent.width - x - 20
                    anchors.verticalCenter: parent.verticalCenter
                    Text { width: parent.width; text: line.row[0]; textFormat: Text.PlainText; elide: Text.ElideMiddle; color: line.row[4] ? "#a0a0a0" : "#ffffff"; font.pixelSize: 28 }
                    Text { text: (line.row[1] ? "" : root.size(line.row[2]) + (line.row[3] ? ", " : "")) + line.row[3]; color: "#a0a0a0"; font.pixelSize: 20 }
                }
                Rectangle { anchors.bottom: parent.bottom; x: 150; width: parent.width - x; height: 1; color: "#303030" }
                MouseArea { id: touch; anchors.fill: parent; onClicked: root.tap(line.row) }
                MouseArea { width: 80; height: parent.height; visible: line.pickable; onClicked: if (!root.loading) root.pick(line.row[0]) }
            }
            footer: Text {
                width: page.width; height: visible ? 70 : 0
                visible: root.more
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: "There is more: only " + root.rows.length + " entries are read"
                color: "#a0a0a0"; font.pixelSize: 24
            }
        }
        Column {
            anchors.centerIn: list
            spacing: 24
            visible: root.path !== "" && !root.view && root.rows.length === 0
            Text { objectName: "empty"; anchors.horizontalCenter: parent.horizontalCenter; text: root.loading ? "Reading..." : root.error !== "" ? root.error : "This folder is empty"; color: "#a0a0a0"; font.pixelSize: 28 }
            Button { objectName: "again"; anchors.horizontalCenter: parent.horizontalCenter; width: 200; visible: root.error !== ""; label: "Try again"; onTapped: root.go(root.path) }
        }

        // a file
        Item {
            id: shown
            anchors.top: head.bottom; anchors.bottom: parent.bottom
            width: parent.width
            visible: root.view !== null
            clip: true
            Image {
                id: picture
                objectName: "picture"
                property bool here: root.view !== null && root.view.kind === "picture" && root.view.fits
                property int how: status               // for the tests
                property bool side: root.turned % 180 !== 0
                property real fit: here ? Math.min(1, shown.width / (side ? root.view.h : root.view.w), shown.height / (side ? root.view.w : root.view.h)) : 1
                anchors.centerIn: parent
                width: here ? root.view.w * fit : 0
                height: here ? root.view.h * fit : 0
                rotation: root.turned
                visible: here
                asynchronous: true; cache: false; smooth: true
                sourceSize.width: 1024; sourceSize.height: 1024
                source: here ? root.address(root.view.path) : ""
            }
            ListView {
                objectName: "lines"
                anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                visible: root.lines.length > 0 && root.view !== null
                model: root.lines.length
                delegate: Text { width: ListView.view.width; text: root.lines[index] || " "; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: "#e0e0e0"; font.pixelSize: 24 }
                footer: Text { height: 60; verticalAlignment: Text.AlignVCenter; visible: root.view !== null && root.view.cut === true; text: "Only the first 64 KB are shown"; color: "#a0a0a0"; font.pixelSize: 22 }
            }
            Text {
                objectName: "noView"
                anchors.centerIn: parent
                width: parent.width - 80
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                visible: text !== ""
                text: !root.view ? "" : root.view.kind === "other" ? "This kind of file cannot be shown" : root.view.kind === "text" ? ""
                    : !root.view.fits ? "This picture is too large to show: " + root.view.w + " x " + root.view.h
                    : picture.status === Image.Error || picture.source == "" ? "This picture cannot be shown" : picture.status === Image.Loading ? "Reading..." : ""
                color: "#a0a0a0"; font.pixelSize: 28
            }
        }

        // what to do with the chosen
        Rectangle {
            id: foot
            anchors.bottom: parent.bottom
            width: parent.width
            height: (root.pickedCount > 0 || root.carry !== null) && !root.view ? 92 : 0
            visible: height > 0
            clip: true
            color: "#242424"
            Text {
                x: 24; anchors.verticalCenter: parent.verticalCenter
                width: (root.carry ? putRow.x : pickRow.x) - x - 12
                elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: 2
                color: "#ffffff"; font.pixelSize: 24
                text: !root.carry ? root.pickedCount + " chosen"
                    : root.path !== "" && root.into ? root.count(root.carry.items.length, "item") + " to " + (root.carry.move ? "move" : "copy") : "Open a USB stick or My files"
            }
            Row {
                id: pickRow
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                visible: root.carry === null
                Button { objectName: "clearPlaces"; visible: root.path === ""; width: 132; label: "Clear"; onTapped: root.choose({}) }
                Button { objectName: "all"; visible: root.path !== ""; live: !root.loading; width: root.more ? 118 : 90; label: root.more ? "Shown" : "All"; onTapped: root.pickAll() }
                Button { objectName: "copy"; visible: root.path !== ""; live: !root.loading; width: 130; label: "Copy"; base: "#1f7f48"; onTapped: root.lift(false) }
                Button { objectName: "move"; live: !root.loading; width: 130; visible: root.into; label: "Move"; base: "#1f7f48"; onTapped: root.lift(true) }
                Button { objectName: "delete"; live: !root.loading; width: 130; visible: root.into; label: "Delete"; base: "#a83232"; onTapped: root.deleting = true }
            }
            Row {
                id: putRow
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                visible: root.carry !== null
                Button { objectName: "drop"; label: "Cancel"; onTapped: root.carry = null }
                Button {
                    objectName: "put"
                    width: 190
                    live: root.path !== "" && root.into && !root.loading && root.carry !== null && !(root.carry.move && root.carry.from === root.path)
                    label: root.carry && root.carry.move ? "Move here" : "Copy here"
                    base: "#1f7f48"
                    onTapped: root.put()
                }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: foot.top; anchors.bottomMargin: 14
            width: Math.min(toast.implicitWidth + 48, parent.width - 40); height: 60; radius: 30
            visible: toast.text !== ""
            color: "#505050"
            Text { id: toast; objectName: "toast"; anchors.centerIn: parent; width: Math.min(implicitWidth, page.width - 88); elide: Text.ElideRight; textFormat: Text.PlainText; color: "#ffffff"; font.pixelSize: 24 }
        }

        Panel {
            visible: root.deleting
            title: root.pickedCount === 1 ? "Delete " + (Object.keys(root.picked)[0] || "").substring(1) + "?" : "Delete " + root.count(root.pickedCount, "item") + "?"
            body: "Folders go with all that is in them. This cannot be undone."
            Button { objectName: "keep"; label: "Keep"; onTapped: root.deleting = false }
            Button { objectName: "sure"; label: "Delete"; base: "#a83232"; onTapped: { root.deleting = false; root.start("delete", root.chosen()); } }
        }
        Panel {
            objectName: "usbPicker"
            visible: root.usbRequest !== null
            property var request: root.usbRequest
            title: !request ? "" : request.root ? "Copy entire root to USB?" : request.whole
                ? (root.path === "" || root.pickedCount > 0 ? "Copy selected items to USB?" : "Copy this folder to USB?")
                : "Choose a USB stick"
            property var destination: root.sticks[root.usbIndex] || null
            body: destination ? destination.name + "  " + destination.path
                + (destination.size ? "  (" + root.size(destination.free) + " free)" : "")
                + (!request || !request.whole ? "" : request.root
                    ? "\nAll readable files and subfolders, including private data. USB drives are excluded. This can take a long time."
                    : "\n" + (request.items.length === 1 ? request.items[0] : root.count(request.items.length, "item")) + " including all subfolders.") : ""
            Button { objectName: "usbCancel"; label: "Cancel"; onTapped: root.usbRequest = null }
            Button { objectName: "usbNext"; visible: root.sticks.length > 1; label: "Next USB"; width: 180; onTapped: root.usbIndex = (root.usbIndex + 1) % root.sticks.length }
            Button { objectName: "usbSave"; label: root.usbRequest && root.usbRequest.what === "tree" ? "Save tree" : "Copy here"; width: 184; base: "#96501f"; onTapped: root.sendUsb() }
        }
        Panel {
            objectName: "job"
            visible: root.job !== null
            title: !root.job ? "" : root.rootCopy ? "Copying the system root" : { tree: "Saving the system tree", usb: "Copying to USB", copy: "Copying", move: "Moving", "delete": "Deleting" }[root.job.what]
            body: root.job && root.job.what === "tree" ? root.count(root.job.files, "file") + ", " + root.count(root.job.of, "folder") + ". Leave the stick in."
                : root.job && root.job.what === "usb" && !root.job.of ? "Checking space. " + root.count(root.job.files, "file") + " found."
                : root.job && root.job.of ? root.job.files + " of " + root.count(root.job.of, "file") + ". Leave the stick in." : "Looking what there is. Leave the stick in."
            part: root.job && root.job.what !== "tree" && root.job.of ? root.job.permille / 1000 : -1
            Button { objectName: "stop"; label: "Stop"; onTapped: root.asked("stop") }
        }
        Panel {
            id: notice
            objectName: "notice"
            visible: false
            Button { objectName: "ok"; label: "OK"; onTapped: notice.visible = false }
        }
    }
}
