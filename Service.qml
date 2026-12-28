import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "NoteStore.js" as Store

Item {
  id: root

  property var shell: null
  readonly property string home: Quickshell.env("HOME")
  readonly property string storePath: home + "/.local/state/omarchy/desktop-notes.json"

  property bool loaded: false
  property bool notesVisible: true
  property bool peeking: false
  property string pendingFocusId: ""
  property var lastDeleted: null

  Commons.Translations {
    id: pluginStrings
    directory: Qt.resolvedUrl("i18n")
  }

  ListModel {
    id: notesModel
  }

  // Bar insets so notes spawn and clamp cleanly outside the Omarchy bar.
  function barInsetsFor(screenName) {
    var pos = root.shell && root.shell.bar ? String(root.shell.bar.position || "top") : "top"
    var hidden = root.shell && root.shell.bar ? root.shell.bar.barHidden === true : false
    var size = 0
    if (!hidden && root.shell && root.shell.bar) {
      var sizes = root.shell.bar.barSizes
      if (sizes && screenName && Number(sizes[screenName]) > 0) size = Number(sizes[screenName])
      else size = Math.max(0, Number(root.shell.bar.barSize) || 0)
    }
    return {
      top: pos === "top" ? size : 0,
      bottom: pos === "bottom" ? size : 0,
      left: pos === "left" ? size : 0,
      right: pos === "right" ? size : 0
    }
  }

  function primaryScreenSize() {
    var mon = Hyprland.focusedMonitor
    if (mon && mon.width > 0 && mon.height > 0) {
      var scale = mon.scale > 0 ? mon.scale : 1
      return { width: Math.round(mon.width / scale), height: Math.round(mon.height / scale), name: String(mon.name || "") }
    }
    var screens = Quickshell.screens
    if (screens && screens.length > 0 && screens[0]) {
      return { width: screens[0].width || 1920, height: screens[0].height || 1080, name: String(screens[0].name || "") }
    }
    return { width: 1920, height: 1080, name: "" }
  }

  function snapshotNotes() {
    var out = []
    for (var i = 0; i < notesModel.count; i++) {
      var it = notesModel.get(i)
      out.push({
        id: it.noteId,
        title: it.titleText,
        body: it.bodyText,
        x: it.noteX,
        y: it.noteY,
        width: it.noteWidth,
        height: it.noteHeight,
        tint: it.tintKey,
        collapsed: it.collapsed,
        z: it.noteZ,
        screen: it.noteScreen
      })
    }
    return out
  }

  function indexOfNote(noteId) {
    for (var i = 0; i < notesModel.count; i++) {
      if (notesModel.get(i).noteId === noteId) return i
    }
    return -1
  }

  function saveNow() {
    if (!root.loaded) return
    saveTimer.stop()
    storeFile.setText(Store.serializeStore(snapshotNotes(), root.notesVisible))
  }

  function scheduleSave() {
    if (!root.loaded) return
    saveTimer.restart()
  }

  function loadFromText(rawText) {
    var scr = primaryScreenSize()
    var insets = barInsetsFor(scr.name)
    var parsed = Store.parseStore(rawText, scr.width, scr.height, insets)
    root.notesVisible = parsed.visible
    notesModel.clear()
    for (var i = 0; i < parsed.notes.length; i++) {
      var n = parsed.notes[i]
      notesModel.append({
        noteId: n.id,
        titleText: n.title,
        bodyText: n.body,
        noteX: n.x,
        noteY: n.y,
        noteWidth: n.width,
        noteHeight: n.height,
        tintKey: n.tint,
        collapsed: n.collapsed,
        noteZ: n.z,
        noteScreen: n.screen
      })
    }
    root.loaded = true
  }

  function raiseNote(noteId) {
    var idx = indexOfNote(noteId)
    if (idx < 0) return
    var nextZ = Store.nextZ(snapshotNotes())
    if (notesModel.get(idx).noteZ === nextZ - 1) return
    notesModel.setProperty(idx, "noteZ", nextZ)
    scheduleSave()
  }

  function updateTitle(noteId, value) {
    var idx = indexOfNote(noteId)
    if (idx < 0) return
    notesModel.setProperty(idx, "titleText", String(value || "").slice(0, Store.MAX_TITLE_LENGTH))
    scheduleSave()
  }

  function updateBody(noteId, value) {
    var idx = indexOfNote(noteId)
    if (idx < 0) return
    notesModel.setProperty(idx, "bodyText", String(value || "").slice(0, Store.MAX_BODY_LENGTH))
    scheduleSave()
  }

  function moveNote(noteId, nx, ny) {
    var idx = indexOfNote(noteId)
    if (idx < 0) return
    notesModel.setProperty(idx, "noteX", Math.round(nx))
    notesModel.setProperty(idx, "noteY", Math.round(ny))
    saveNow()
  }

  function resizeNote(noteId, nw, nh) {
    var idx = indexOfNote(noteId)
    if (idx < 0) return
    notesModel.setProperty(idx, "noteWidth", Math.round(nw))
    notesModel.setProperty(idx, "noteHeight", Math.round(nh))
    saveNow()
  }

  function cycleTint(noteId) {
    var idx = indexOfNote(noteId)
    if (idx < 0) return
    var next = Store.nextTint(notesModel.get(idx).tintKey)
    notesModel.setProperty(idx, "tintKey", next)
    saveNow()
  }

  function toggleCollapse(noteId) {
    var idx = indexOfNote(noteId)
    if (idx < 0) return
    notesModel.setProperty(idx, "collapsed", !notesModel.get(idx).collapsed)
    saveNow()
  }

  function createNote(anchorId, initialTitle, initialBody, focusAfter) {
    if (notesModel.count >= Store.MAX_NOTES) return ""
    var scr = primaryScreenSize()
    var insets = barInsetsFor(scr.name)
    var current = snapshotNotes()
    var anchor = null
    if (anchorId) {
      for (var i = 0; i < current.length; i++) {
        if (current[i].id === anchorId) {
          anchor = current[i]
          break
        }
      }
    }
    var pos = Store.pickSpawnPosition(current, scr.width, scr.height, insets, anchor)
    var id = Store.makeId()
    var tint = anchor ? anchor.tint : "accent"
    notesModel.append({
      noteId: id,
      titleText: String(initialTitle || "").slice(0, Store.MAX_TITLE_LENGTH),
      bodyText: String(initialBody || "").slice(0, Store.MAX_BODY_LENGTH),
      noteX: pos.x,
      noteY: pos.y,
      noteWidth: Store.DEFAULT_WIDTH,
      noteHeight: Store.DEFAULT_HEIGHT,
      tintKey: Store.validTint(tint),
      collapsed: false,
      noteZ: Store.nextZ(current),
      noteScreen: scr.name
    })
    root.notesVisible = true
    saveNow()
    if (focusAfter) {
      root.pendingFocusId = id
      focusTimer.restart()
    }
    return id
  }

  function deleteNote(noteId) {
    var idx = indexOfNote(noteId)
    if (idx < 0) return
    var it = notesModel.get(idx)
    var hadText = (String(it.titleText || "").trim().length > 0 || String(it.bodyText || "").trim().length > 0)
    if (hadText) {
      root.lastDeleted = {
        noteId: it.noteId,
        titleText: it.titleText,
        bodyText: it.bodyText,
        noteX: it.noteX,
        noteY: it.noteY,
        noteWidth: it.noteWidth,
        noteHeight: it.noteHeight,
        tintKey: it.tintKey,
        collapsed: it.collapsed,
        noteZ: it.noteZ,
        noteScreen: it.noteScreen
      }
      undoTimer.restart()
    }
    notesModel.remove(idx)
    saveNow()
  }

  function undoDelete() {
    if (!root.lastDeleted) return
    var d = root.lastDeleted
    root.lastDeleted = null
    undoTimer.stop()
    notesModel.append(d)
    root.notesVisible = true
    saveNow()
  }

  function togglePeek() {
    if (root.peeking) {
      root.peeking = false
      saveNow()
      return
    }
    root.notesVisible = true
    root.peeking = true
    if (notesModel.count === 0) {
      createNote("", "", "", true)
    } else {
      // Focus the top-most note if only one exists or let user pick
      var topId = ""
      var maxZ = -1
      for (var i = 0; i < notesModel.count; i++) {
        var it = notesModel.get(i)
        if (it.noteZ > maxZ) {
          maxZ = it.noteZ
          topId = it.noteId
        }
      }
      if (topId) {
        root.pendingFocusId = topId
        focusTimer.restart()
      }
    }
  }

  function openAndAdd() {
    root.notesVisible = true
    root.peeking = true
    createNote("", "", "", true)
  }

  function closePeek() {
    if (!root.peeking) return
    root.peeking = false
    saveNow()
  }

  Timer {
    id: saveTimer
    interval: 350
    repeat: false
    onTriggered: root.saveNow()
  }

  Timer {
    id: undoTimer
    interval: 5000
    repeat: false
    onTriggered: root.lastDeleted = null
  }

  Timer {
    id: focusTimer
    interval: 30
    repeat: false
    onTriggered: {
      if (!root.pendingFocusId) return
      var targetId = root.pendingFocusId
      root.pendingFocusId = ""
      for (var panel of boards.instances) {
        if (panel.focusCardById(targetId)) break
      }
    }
  }

  FileView {
    id: storeFile
    path: root.storePath
    preload: true
    atomicWrites: true
    printErrors: false
    onLoaded: root.loadFromText(text())
    onLoadFailed: {
      // First run: no file yet. Start clean with an empty board.
      root.loaded = true
    }
  }

  ShellIpc {
    target: "maure.notes"

    function toggle(): void {
      root.togglePeek()
    }

    function add(): void {
      root.openAndAdd()
    }

    function addText(title: string, body: string): void {
      root.createNote("", title, body, false)
    }

    function show(): void {
      root.notesVisible = true
      root.saveNow()
    }

    function hide(): void {
      root.peeking = false
      root.notesVisible = false
      root.saveNow()
    }

    function toggleVisible(): void {
      root.peeking = false
      root.notesVisible = !root.notesVisible
      root.saveNow()
    }

    function close(): void {
      root.closePeek()
    }
  }

  Variants {
    id: boards
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData

      screen: modelData
      visible: root.peeking || (root.notesVisible && notesModel.count > 0) || root.lastDeleted !== null
      anchors { top: true; bottom: true; left: true; right: true }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore

      WlrLayershell.namespace: "omarchy-notes"
      WlrLayershell.layer: root.peeking ? WlrLayer.Overlay : WlrLayer.Bottom
      WlrLayershell.keyboardFocus: root.peeking
        ? WlrKeyboardFocus.Exclusive
        : (panel.releasingFocus ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand)

      property bool anyPointerCapture: false
      property bool releasingFocus: false
      property int maskRevision: 0

      Timer {
        id: releaseFocusTimer
        interval: 40
        repeat: false
        onTriggered: panel.releasingFocus = false
      }

      function dropKeyboardFocus() {
        panel.unfocusAll()
        if (!root.peeking) {
          panel.releasingFocus = true
          releaseFocusTimer.restart()
        }
      }

      readonly property var insets: root.barInsetsFor(modelData ? String(modelData.name || "") : "")
      readonly property bool fullInput: root.peeking || panel.anyPointerCapture

      function cardAt(index) {
        if (panel.maskRevision < 0) return null
        if (!root.notesVisible && !root.peeking) return null
        return index < cardRepeater.count ? cardRepeater.itemAt(index) : null
      }

      function focusCardById(targetId) {
        for (var i = 0; i < cardRepeater.count; i++) {
          var item = cardRepeater.itemAt(i)
          if (item && item.noteId === targetId) {
            item.focusBody()
            return true
          }
        }
        return false
      }

      function unfocusAll() {
        for (var i = 0; i < cardRepeater.count; i++) {
          var item = cardRepeater.itemAt(i)
          if (item) item.unfocus()
        }
      }

      // Click-through everywhere except active cards (and undo toast),
      // expanding to full screen while dragging/resizing or peeking via Super+N.
      mask: Region {
        x: 0
        y: 0
        width: panel.fullInput ? panel.width : 0
        height: panel.fullInput ? panel.height : 0

        Region { item: panel.cardAt(0) }
        Region { item: panel.cardAt(1) }
        Region { item: panel.cardAt(2) }
        Region { item: panel.cardAt(3) }
        Region { item: panel.cardAt(4) }
        Region { item: panel.cardAt(5) }
        Region { item: panel.cardAt(6) }
        Region { item: panel.cardAt(7) }
        Region { item: panel.cardAt(8) }
        Region { item: panel.cardAt(9) }
        Region { item: panel.cardAt(10) }
        Region { item: panel.cardAt(11) }
        Region { item: panel.cardAt(12) }
        Region { item: panel.cardAt(13) }
        Region { item: panel.cardAt(14) }
        Region { item: panel.cardAt(15) }
        Region { item: panel.cardAt(16) }
        Region { item: panel.cardAt(17) }
        Region { item: panel.cardAt(18) }
        Region { item: panel.cardAt(19) }
        Region { item: panel.cardAt(20) }
        Region { item: panel.cardAt(21) }
        Region { item: panel.cardAt(22) }
        Region { item: panel.cardAt(23) }
        Region { item: undoToast.visible ? undoToast : null }
      }

      Item {
        id: canvas
        anchors.fill: parent
        focus: root.peeking

        Keys.onEscapePressed: function(event) {
          panel.unfocusAll()
          root.closePeek()
          event.accepted = true
        }

        Keys.onPressed: function(event) {
          if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
            root.createNote("", "", "", true)
            event.accepted = true
          } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Z && root.lastDeleted !== null) {
            root.undoDelete()
            event.accepted = true
          }
        }

        // Subtle translucent backdrop active only while peeking via Super+N
        Rectangle {
          id: scrim
          anchors.fill: parent
          color: Qt.rgba(0, 0, 0, 0.24)
          opacity: root.peeking ? 1.0 : 0.0
          visible: opacity > 0.001

          Behavior on opacity {
            NumberAnimation {
              duration: Style.duration(root.peeking ? 160 : 110)
              easing.type: Easing.OutCubic
            }
          }

          MouseArea {
            anchors.fill: parent
            enabled: root.peeking
            onClicked: {
              panel.unfocusAll()
              root.closePeek()
            }
          }
        }

        // Sticky note cards
        Repeater {
          id: cardRepeater
          model: notesModel

          onItemAdded: panel.maskRevision += 1
          onItemRemoved: panel.maskRevision += 1

          delegate: StickyCard {
            boundsItem: canvas
            strings: pluginStrings
            peeking: root.peeking
            minX: panel.insets.left + 16
            minY: panel.insets.top + 16

            onActivated: function(id) { root.raiseNote(id) }
            onTitleEdited: function(id, value) { root.updateTitle(id, value) }
            onBodyEdited: function(id, value) { root.updateBody(id, value) }
            onMoved: function(id, nx, ny) { root.moveNote(id, nx, ny) }
            onResized: function(id, nw, nh) { root.resizeNote(id, nw, nh) }
            onTintCycled: function(id) { root.cycleTint(id) }
            onCollapseToggled: function(id) { root.toggleCollapse(id) }
            onAddRequested: function(id) { root.createNote(id, "", "", true) }
            onDeleteRequested: function(id) { root.deleteNote(id) }
            onEscapePressed: {
              if (root.peeking) root.closePeek()
              else panel.dropKeyboardFocus()
            }
            onPointerCaptureChanged: function(active) { panel.anyPointerCapture = active }
          }
        }

        // Minimalist bottom action pill shown only while peeking (Super+N)
        Rectangle {
          id: peekBar
          z: 200000
          anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: panel.insets.bottom + Style.space(22)
          }
          width: peekRow.implicitWidth + Style.space(20)
          height: Style.space(34)
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.background, 0.90)
          border.width: 1
          border.color: Util.alpha(Commons.Color.accent, 0.48)
          opacity: root.peeking ? 1.0 : 0.0
          scale: root.peeking ? 1.0 : 0.96
          visible: opacity > 0.001

          Behavior on opacity {
            NumberAnimation {
              duration: Style.duration(root.peeking ? 170 : 110)
              easing.type: Easing.OutCubic
            }
          }
          Behavior on scale {
            NumberAnimation {
              duration: Style.duration(170)
              easing.type: Easing.Bezier
              easing.bezierCurve: Style.easeOut
            }
          }

          Row {
            id: peekRow
            anchors.centerIn: parent
            spacing: Style.space(12)

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: addLabel.implicitWidth + Style.space(16)
              height: Style.space(24)
              radius: Math.min(4, Style.cornerRadius)
              color: addArea.containsMouse
                ? Util.alpha(Commons.Color.accent, 0.30)
                : Util.alpha(Commons.Color.accent, 0.16)
              border.width: 1
              border.color: Util.alpha(Commons.Color.accent, 0.55)

              Text {
                id: addLabel
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: "+ " + pluginStrings.t("peek.newNote")
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }

              MouseArea {
                id: addArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.createNote("", "", "", true)
              }
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: pluginStrings.t("peek.hint")
              color: Util.alpha(Commons.Color.foreground, 0.65)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
            }
          }
        }

        // Undo toast after deleting a non-empty note
        Rectangle {
          id: undoToast
          z: 200001
          anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: peekBar.visible ? peekBar.top : parent.bottom
            bottomMargin: peekBar.visible ? Style.space(10) : (panel.insets.bottom + Style.space(22))
          }
          width: undoRow.implicitWidth + Style.space(20)
          height: Style.space(32)
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.background, 0.92)
          border.width: 1
          border.color: Util.alpha(Commons.Color.warning, 0.55)
          visible: root.lastDeleted !== null

          Row {
            id: undoRow
            anchors.centerIn: parent
            spacing: Style.space(10)

            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: pluginStrings.t("note.deleted")
              color: Util.alpha(Commons.Color.foreground, 0.85)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
            }

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: undoBtnText.implicitWidth + Style.space(12)
              height: Style.space(22)
              radius: Math.min(4, Style.cornerRadius)
              color: undoArea.containsMouse
                ? Util.alpha(Commons.Color.warning, 0.30)
                : Util.alpha(Commons.Color.warning, 0.16)

              Text {
                id: undoBtnText
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: pluginStrings.t("note.undo")
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }

              MouseArea {
                id: undoArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.undoDelete()
              }
            }
          }
        }
      }
    }
  }
}
