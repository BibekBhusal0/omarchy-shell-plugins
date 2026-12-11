import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "FuzzySearch.js" as FuzzySearch

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null
  property bool opened: false
  property string filterText: ""
  property int selectedIndex: 0
  property bool cursorActive: false
  property var items: []
  property var allItems: []
  readonly property string searchScript: Qt.resolvedUrl("search.sh").toString().replace(/^file:\/\//, "")
  property string readestCmd: "readest"

  Component.onCompleted: {
    root.detectReadestCmd();
    root.loadConfig();
  }

  property color background: Commons.Color.menu.background
  property color foreground: Commons.Color.menu.text
  property color border: Commons.Color.menu.border
  property var borderSpec: Border.surfaceSpec("menu", "border", border, Math.max(1, Style.space(2)))
  property color scrim: Commons.Color.menu.scrim
  property color selectedBackground: Commons.Color.menu.selectedBackground
  property color selectedText: Commons.Color.menu.selectedText
  readonly property int cornerRadius: Style.cornerRadius
  property string fontFamily: Style.font.menuFamily
  property int contentMargin: Style.spacing.panelPadding
  property int headerHeight: Math.max(Style.space(34), Style.font.title + Style.spacing.controlPaddingY * 2)
  property int contentSpacing: Style.spacing.md
  property int cardWidth: Math.min(Style.space(560), panel.width - Style.gapsOut * 2)
  property int rowHeight: Math.max(Style.space(44), Style.font.body + Style.spacing.rowPaddingX * 2)
  property int cardHeight: Math.min(contentMargin * 2 + headerHeight + contentSpacing + rowHeight * Math.min(root.items.length, 9) + Style.space(8), panel.height - Style.gapsOut * 2)
  property int searchSerial: 0
  property bool searchPending: false

  function open(payloadJson) {
    root.opened = true;
    root.filterText = "";
    root.selectedIndex = 0;
    root.cursorActive = true;
    root.disarmPointer();
    root.loadConfig();
    root.filter();
    if (!searchProc.running)
      root.runSearch();
    Qt.callLater(function () {
      keyCatcher.forceActiveFocus();
    });
  }

  function detectReadestCmd() {
    detectProc.command = ["sh", "-c", "command -v readest || (flatpak list 2>/dev/null | grep -q com.bilingify.readest && echo 'flatpak run com.bilingify.readest')"];
    detectProc.running = true;
  }

  function close() {
    root.opened = false;
  }

  function toggle() {
    if (root.opened)
      root.close();
    else
      root.open("{}");
  }

  function runSearch() {
    if (searchProc.running) {
      root.searchPending = true;
      return;
    }
    root.searchSerial += 1;
    searchProc.serial = root.searchSerial;
    searchProc.collected = "";
    var args = [root.searchScript];
    var libPath = root.cfg("libraryPath", "");
    if (libPath)
      args.push(libPath);
    searchProc.command = args;
    searchProc.running = true;
  }

  property var fileConfig: ({})
  function parseFileConfig(raw) {
    try {
      var parsed = JSON.parse(String(raw || ""));
      return parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : ({});
    } catch (e) {
      return ({});
    }
  }
  function cfg(name, fallback) {
    var value = root.fileConfig ? root.fileConfig[name] : undefined;
    return value === undefined || value === null ? fallback : value;
  }
  property int maxConfigBytes: 65536
  property int configTimeoutMs: 5000
  readonly property string readScriptPath: Qt.resolvedUrl("read-config").toString().replace(/^file:\/\//, "")
  property string configRaw: ""
  property bool configApplied: false

  function killProc(proc) {
    try {
      proc.signal(9);
    } catch (e) {}
    proc.running = false;
  }

  function loadConfig() {
    if (configProc.running)
      return;
    configProc.collected = "";
    configProc.collectedBytes = 0;
    configProc.overflowed = false;
    configProc.timedOut = false;
    configProc.command = [root.readScriptPath, Quickshell.env("HOME") + "/.config/omarchy/readest.json", String(root.maxConfigBytes)];
    configWatchdog.restart();
    configProc.running = true;
  }

  function applyConfig(ok, raw) {
    var next = ok ? String(raw || "") : "";
    if (next === root.configRaw && root.configApplied)
      return;
    root.configRaw = next;
    root.configApplied = true;
    root.fileConfig = root.parseFileConfig(next);
    root.onConfigChanged();
  }

  Timer {
    id: configWatchdog
    interval: root.configTimeoutMs
    repeat: false
    onTriggered: {
      if (configProc.running) {
        configProc.timedOut = true;
        configProc.collected = "";
        configProc.collectedBytes = 0;
        root.killProc(configProc);
      }
    }
  }

  Timer {
    id: configPoll
    interval: 10000
    repeat: true
    running: true
    onTriggered: root.loadConfig()
  }

  Process {
    id: configProc
    property string collected: ""
    property int collectedBytes: 0
    property bool overflowed: false
    property bool timedOut: false
    stdout: SplitParser {
      onRead: function (data) {
        if (configProc.overflowed || configProc.timedOut)
          return;
        var chunk = String(data + "\n");
        if (configProc.collectedBytes + chunk.length > root.maxConfigBytes) {
          configProc.overflowed = true;
          configProc.collected = "";
          configProc.collectedBytes = 0;
          root.killProc(configProc);
          return;
        }
        configProc.collected += chunk;
        configProc.collectedBytes += chunk.length;
      }
    }
    stderr: SplitParser {
      onRead: function (data) {
        if (configProc.overflowed || configProc.timedOut)
          return;
        configProc.collectedBytes += String(data + "\n").length;
        if (configProc.collectedBytes > root.maxConfigBytes) {
          configProc.overflowed = true;
          configProc.collected = "";
          configProc.collectedBytes = 0;
          root.killProc(configProc);
        }
      }
    }
    onExited: function (exitCode) {
      configWatchdog.stop();
      var ok = !configProc.overflowed && !configProc.timedOut && exitCode === 0;
      var output = String(configProc.collected);
      configProc.collected = "";
      configProc.collectedBytes = 0;
      configProc.overflowed = false;
      configProc.timedOut = false;
      root.applyConfig(ok, output);
    }
  }

  // Re-lists with the new libraryPath once the config arrives or changes,
  // and prewarms the cache at shell startup so the first open is instant.
  // Cached rows stay visible until the fresh list lands.
  function onConfigChanged() {
    root.filter();
    root.runSearch();
  }

  function parseResults(raw) {
    var lines = String(raw || "").split("\n");
    var rows = [];
    for (var i = 0; i < lines.length && rows.length < 200; i++) {
      var line = lines[i].trim();
      if (!line)
        continue;
      var parts = line.split("\t");
      if (parts.length < 3)
        continue;
      var label = String(parts[0] || "").substring(0, 256);
      var detail = String(parts[1] || "").substring(0, 128);
      var cover = parts.length > 3 ? parts[3] : "";
      rows.push({
        "icon": "󱓷",
        "label": label,
        "detail": detail,
        "cover": cover,
        "title": label,
        "domain": detail,
        "link": parts[2]
      });
    }
    return rows;
  }

  function filter() {
    var shown = root.filterText.trim() ? FuzzySearch.search(root.filterText, root.allItems) : root.allItems.slice();
    root.items = shown;
    root.rebuildDisplay();
  }

  function rebuildDisplay() {
    displayModel.clear();
    for (var j = 0; j < root.items.length; j++)
      displayModel.append(root.items[j]);
    if (displayModel.count === 0)
      selectedIndex = 0;
    else if (selectedIndex >= displayModel.count)
      selectedIndex = displayModel.count - 1;
    else if (selectedIndex < 0)
      selectedIndex = 0;
    Qt.callLater(function () {
      if (displayModel.count > 0)
        resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    });
  }

  function select(delta) {
    if (displayModel.count === 0)
      return;
    root.disarmPointer();
    if (!cursorActive) {
      cursorActive = true;
      selectedIndex = delta < 0 ? displayModel.count - 1 : 0;
    } else {
      selectedIndex = (selectedIndex + delta + displayModel.count) % displayModel.count;
    }
    resultList.positionViewAtIndex(selectedIndex, ListView.Contain);
  }

  function setFilter(nextFilter) {
    root.filterText = nextFilter;
    root.selectedIndex = 0;
    root.cursorActive = true;
    root.disarmPointer();
    root.filter();
  }

  function disarmPointer() {
    pointerGate.reset();
  }

  function selectFromPointer(index, item, mouse) {
    if (!pointerGate.moved(item, mouse))
      return;
    root.cursorActive = true;
    root.selectedIndex = index;
  }

  function activateIndex(index) {
    if (index < 0 || index >= displayModel.count)
      return;
    var row = displayModel.get(index);
    var bookPath = row.link;
    root.opened = false;
    var isFlatpak = root.readestCmd.indexOf("flatpak") !== -1;
    if (isFlatpak) {
      launchProc.command = ["flatpak", "run", "com.bilingify.readest", bookPath];
    } else {
      launchProc.command = ["readest", bookPath];
    }
    launchProc.running = true;
  }

  ListModel {
    id: displayModel
  }

  Process {
    id: searchProc
    property string collected: ""
    property int serial: 0
    stdout: SplitParser {
      onRead: function (data) {
        searchProc.collected += data + "\n";
      }
    }
    onExited: {
      if (searchProc.serial !== root.searchSerial)
        return;
      root.allItems = root.parseResults(searchProc.collected);
      root.filter();
      if (root.searchPending) {
        root.searchPending = false;
        root.runSearch();
      }
    }
  }

  Process {
    id: detectProc
    stdout: SplitParser {
      onRead: function (data) {
        var cmd = data.trim();
        if (cmd)
          root.readestCmd = cmd;
      }
    }
  }

  Process {
    id: launchProc
  }

  PointerMoveGate {
    id: pointerGate
    referenceItem: card
  }

  PanelWindow {
    id: panel
    visible: root.opened
    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }
    color: "transparent"
    WlrLayershell.namespace: "readest-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    Rectangle {
      anchors.fill: parent
      color: root.scrim
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.close()
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: Math.min(root.cardHeight, panel.height - Style.gapsOut * 2)
      radius: root.cornerRadius
      anchors.centerIn: parent
      color: root.background
      borderSpec: root.borderSpec
      padding: root.contentMargin

      MouseArea {
        anchors.fill: parent
        onClicked: {}
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function (event) {
          if (event.key === Qt.Key_Escape) {
            if (root.filterText)
              root.setFilter("");
            else
              root.close();
            event.accepted = true;
          } else if (Util.editsFilter(event, root.filterText)) {
            root.setFilter(Util.editedFilter(event, root.filterText));
            event.accepted = true;
          } else if (event.key === Qt.Key_Up) {
            root.select(-1);
            event.accepted = true;
          } else if (event.key === Qt.Key_Down) {
            root.select(1);
            event.accepted = true;
          } else if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_K || event.key === Qt.Key_P)) {
            root.select(-1);
            event.accepted = true;
          } else if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_J || event.key === Qt.Key_N)) {
            root.select(1);
            event.accepted = true;
          } else if (event.key === Qt.Key_PageUp) {
            root.select(-6);
            event.accepted = true;
          } else if (event.key === Qt.Key_PageDown) {
            root.select(6);
            event.accepted = true;
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Right) {
            if (root.cursorActive)
              root.activateIndex(root.selectedIndex);
            else if (displayModel.count > 0)
              root.cursorActive = true;
            event.accepted = true;
          } else if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127 && (event.modifiers === Qt.NoModifier || event.modifiers === Qt.ShiftModifier)) {
            root.setFilter(root.filterText + event.text);
            event.accepted = true;
          }
        }

        Column {
          anchors.fill: parent
          anchors.topMargin: card.contentTopInset
          anchors.rightMargin: card.contentRightInset
          anchors.bottomMargin: card.contentBottomInset
          anchors.leftMargin: card.contentLeftInset
          spacing: root.contentSpacing

          Rectangle {
            width: parent.width
            height: root.headerHeight
            radius: root.cornerRadius
            color: "transparent"

            Text {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: root.filterText || "Search books…"
              color: root.foreground
              opacity: root.filterText ? 1 : 0.58
              font.family: root.fontFamily
              font.pixelSize: Style.font.heading
              elide: Text.ElideRight
            }
          }

          Item {
            width: parent.width
            height: root.cardHeight - root.contentMargin * 2 - root.headerHeight - root.contentSpacing

            ListView {
              id: resultList
              anchors.fill: parent
              model: displayModel
              clip: true
              spacing: Style.space(4)
              boundsBehavior: Flickable.StopAtBounds

              delegate: BorderSurface {
                id: row
                required property int index
                required property string icon
                required property string label
                required property string detail
                required property string cover

                readonly property bool hasCursor: root.cursorActive && index === root.selectedIndex

                width: ListView.view.width
                height: root.rowHeight
                radius: root.cornerRadius
                color: hasCursor ? root.selectedBackground : "transparent"
                borderSpec: hasCursor ? Border.surfaceSpec("menu", "selected-border", root.selectedText, 0) : Border.none()

                Image {
                  visible: row.cover.length > 0
                  width: visible ? Math.round(root.rowHeight * 0.7) : 0
                  height: visible ? root.rowHeight - Style.space(8) : 0
                  source: visible ? Util.fileUrl(row.cover) : ""
                  fillMode: Image.PreserveAspectFit
                  asynchronous: true
                  smooth: true
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(14)
                  anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                  text: row.icon
                  visible: !row.cover.length
                  color: row.hasCursor ? root.selectedText : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(14)
                  anchors.verticalCenter: parent.verticalCenter
                }

                Column {
                  anchors.left: parent.left
                  anchors.leftMargin: row.cover.length > 0 ? Style.space(14) + Math.round(root.rowHeight * 0.7) + Style.space(8) : Style.space(46)
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(12)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(2)

                  Text {
                    width: parent.width
                    text: row.label
                    textFormat: Text.PlainText
                    color: row.hasCursor ? root.selectedText : root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.heading
                    elide: Text.ElideRight
                  }

                  Text {
                    width: parent.width
                    text: row.detail
                    textFormat: Text.PlainText
                    visible: row.detail.length > 0
                    color: row.hasCursor ? root.selectedText : root.foreground
                    opacity: 0.5
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    elide: Text.ElideRight
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onPositionChanged: function (mouse) {
                    root.selectFromPointer(row.index, row, mouse);
                  }
                  onClicked: {
                    root.cursorActive = true;
                    root.selectedIndex = row.index;
                    root.activateIndex(row.index);
                  }
                }
              }
            }

            Column {
              anchors.centerIn: parent
              spacing: Style.space(8)
              visible: displayModel.count === 0 && !searchProc.running

              Text {
                text: "󰂚"
                color: root.selectedText
                opacity: 0.8
                font.family: root.fontFamily
                font.pixelSize: Style.font.displayLarge
                horizontalAlignment: Text.AlignHCenter
                width: parent.width
              }

              Text {
                text: root.filterText ? "No matches for “" + root.filterText + "”" : "No books found"
                color: root.foreground
                opacity: 0.7
                font.family: root.fontFamily
                font.pixelSize: Style.font.title
                horizontalAlignment: Text.AlignHCenter
                width: parent.width
              }
            }
          }
        }
      }
    }
  }
}
