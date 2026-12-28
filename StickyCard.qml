import QtQuick
import qs.Commons
import qs.Commons as Commons
import "NoteStore.js" as Store

Item {
  id: card

  required property string noteId
  required property string titleText
  required property string bodyText
  required property string tintKey
  required property bool collapsed
  required property int noteX
  required property int noteY
  required property int noteWidth
  required property int noteHeight
  required property int noteZ
  required property Item boundsItem
  required property var strings

  property bool peeking: false
  property int minX: 16
  property int minY: 16
  property int maxX: 1600
  property int maxY: 900
  property int maxWidth: Store.MAX_WIDTH
  property int maxHeight: Store.MAX_HEIGHT

  signal activated(string noteId)
  signal titleEdited(string noteId, string value)
  signal bodyEdited(string noteId, string value)
  signal moved(string noteId, int nx, int ny)
  signal resized(string noteId, int nw, int nh)
  signal tintCycled(string noteId)
  signal collapseToggled(string noteId)
  signal addRequested(string noteId)
  signal deleteRequested(string noteId)
  signal escapePressed()
  signal pointerCaptureChanged(bool active)

  readonly property bool editing: titleInput.activeFocus || bodyEdit.activeFocus
  readonly property bool hovered: cardHover.hovered || dragging || resizing
  readonly property int headerHeight: Math.max(30, Style.space(32))
  readonly property int displayHeight: collapsed ? headerHeight : noteHeight

  property bool dragging: false
  property bool dragArmed: false
  property bool resizing: false
  property real dragStartSceneX: 0
  property real dragStartSceneY: 0
  property real dragOrigX: 0
  property real dragOrigY: 0
  property real resizeStartSceneX: 0
  property real resizeStartSceneY: 0
  property real resizeOrigW: 0
  property real resizeOrigH: 0

  x: noteX
  y: noteY
  width: noteWidth
  height: displayHeight
  z: dragging || resizing ? 100000 : noteZ

  readonly property color accentTone: {
    switch (tintKey) {
      case "accent": return Commons.Color.accent
      case "warning": return Commons.Color.warning
      case "urgent": return Commons.Color.urgent
      case "muted": return Commons.Color.muted
      default: return Commons.Color.foreground
    }
  }

  readonly property color baseSurface: tintKey === "neutral"
    ? Commons.Color.background
    : Util.mix(Commons.Color.background, accentTone, 0.08)

  readonly property real surfaceAlpha: {
    if (dragging || resizing) return 0.92
    if (editing) return 0.90
    if (peeking) return hovered ? 0.90 : 0.84
    return hovered ? 0.85 : 0.72
  }

  readonly property int cornerRadius: Style.cornerRadius

  function focusBody() {
    if (collapsed) collapseToggled(noteId)
    activated(noteId)
    bodyEdit.forceActiveFocus()
    bodyEdit.cursorPosition = bodyEdit.length
  }

  function focusTitle() {
    activated(noteId)
    titleInput.forceActiveFocus()
    titleInput.selectAll()
  }

  function unfocus() {
    titleInput.focus = false
    bodyEdit.focus = false
  }

  onTitleTextChanged: {
    if (!titleInput.activeFocus && titleInput.text !== titleText)
      titleInput.text = titleText
  }

  onBodyTextChanged: {
    if (!bodyEdit.activeFocus && bodyEdit.text !== bodyText)
      bodyEdit.text = bodyText
  }

  onNoteXChanged: if (!dragging) x = noteX
  onNoteYChanged: if (!dragging) y = noteY
  onNoteWidthChanged: if (!resizing) width = noteWidth
  onDisplayHeightChanged: if (!resizing) height = displayHeight

  Behavior on height {
    enabled: !card.resizing
    NumberAnimation {
      duration: Style.duration(160)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }

  HoverHandler {
    id: cardHover
  }

  Rectangle {
    id: frame
    anchors.fill: parent
    radius: card.cornerRadius
    color: Util.alpha(card.baseSurface, card.surfaceAlpha)
    border.width: 1
    border.color: Util.alpha(
      card.editing || card.tintKey !== "neutral" ? card.accentTone : Commons.Color.foreground,
      card.editing ? 0.68 : (card.hovered ? 0.36 : 0.18)
    )
    clip: true

    Behavior on color {
      ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
    }
    Behavior on border.color {
      ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
    }

    // Subtle top accent hairline
    Rectangle {
      id: accentBar
      anchors {
        top: parent.top
        left: parent.left
        right: parent.right
      }
      height: 2
      color: Util.alpha(
        card.accentTone,
        card.editing ? 0.92 : (card.tintKey === "neutral" ? 0.25 : 0.72)
      )
    }

    // Header bar (drag handle + tint dot + title + quick actions)
    Item {
      id: header
      anchors {
        top: accentBar.bottom
        left: parent.left
        right: parent.right
      }
      height: card.headerHeight - accentBar.height

      // Drag handle spans the header; clicking the title edits it, dragging anywhere moves the card.
      MouseArea {
        id: headerDrag
        z: 1
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: card.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onPressed: function(mouse) {
          card.activated(card.noteId)
          var pt = headerDrag.mapToItem(card.boundsItem, mouse.x, mouse.y)
          card.dragStartSceneX = pt.x
          card.dragStartSceneY = pt.y
          card.dragOrigX = card.x
          card.dragOrigY = card.y
          card.dragArmed = true
          card.dragging = false
          card.pointerCaptureChanged(true)
        }
        onPositionChanged: function(mouse) {
          if (!card.dragArmed) return
          var pt = headerDrag.mapToItem(card.boundsItem, mouse.x, mouse.y)
          var dx = pt.x - card.dragStartSceneX
          var dy = pt.y - card.dragStartSceneY
          if (!card.dragging && (Math.abs(dx) > 4 || Math.abs(dy) > 4)) {
            card.dragging = true
            titleInput.focus = false
          }
          if (!card.dragging) return
          var maxAllowedX = Math.max(card.minX, card.boundsItem.width - card.width - 16)
          var maxAllowedY = Math.max(card.minY, card.boundsItem.height - card.height - 16)
          card.x = Math.round(Util.clamp(card.dragOrigX + dx, card.minX, maxAllowedX))
          card.y = Math.round(Util.clamp(card.dragOrigY + dy, card.minY, maxAllowedY))
        }
        onReleased: function(mouse) {
          var wasDragging = card.dragging
          card.dragArmed = false
          card.dragging = false
          card.pointerCaptureChanged(false)
          if (wasDragging) {
            card.moved(card.noteId, Math.round(card.x), Math.round(card.y))
          } else if (mouse.x >= titleBox.x && mouse.x <= titleBox.x + titleBox.width) {
            titleInput.forceActiveFocus()
            titleInput.cursorPosition = titleInput.positionAt(mouse.x - titleBox.x)
          }
        }
        onCanceled: {
          var wasDragging = card.dragging
          card.dragArmed = false
          card.dragging = false
          card.pointerCaptureChanged(false)
          if (wasDragging) card.moved(card.noteId, Math.round(card.x), Math.round(card.y))
        }
        onDoubleClicked: card.collapseToggled(card.noteId)
      }

      // Color tint dot
      Item {
        id: tintButton
        z: 3
        anchors {
          left: parent.left
          leftMargin: Style.space(8)
          verticalCenter: parent.verticalCenter
        }
        width: Style.space(18)
        height: Style.space(18)

        Rectangle {
          anchors.centerIn: parent
          width: tintArea.containsMouse ? Style.space(10) : Style.space(8)
          height: width
          radius: width / 2
          color: card.tintKey === "neutral"
            ? Util.alpha(Commons.Color.foreground, 0.45)
            : card.accentTone
          border.width: 1
          border.color: Util.alpha(Commons.Color.foreground, 0.25)

          Behavior on width {
            NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
          }
        }

        MouseArea {
          id: tintArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            card.activated(card.noteId)
            card.tintCycled(card.noteId)
          }
        }
      }

      // Optional compact title input (falls back to clean placeholder; drag works on empty right space)
      Item {
        id: titleBox
        z: titleInput.activeFocus ? 2 : 0
        anchors {
          left: tintButton.right
          leftMargin: Style.space(4)
          right: actionsRow.left
          rightMargin: Style.space(4)
          top: parent.top
          bottom: parent.bottom
        }
        clip: true

        Text {
          anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
          }
          visible: titleInput.text.length === 0
          textFormat: Text.PlainText
          text: card.strings.t("note.titlePlaceholder")
          color: Util.alpha(Commons.Color.foreground, card.hovered || card.editing ? 0.42 : 0.28)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: true
          elide: Text.ElideRight
        }

        TextInput {
          id: titleInput
          anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
          }
          text: card.titleText
          color: Commons.Color.foreground
          selectionColor: Util.alpha(card.accentTone, 0.35)
          selectedTextColor: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: true
          selectByMouse: true
          maximumLength: Store.MAX_TITLE_LENGTH

          onActiveFocusChanged: {
            if (activeFocus) card.activated(card.noteId)
          }
          onTextEdited: card.titleEdited(card.noteId, text)
          Keys.onReturnPressed: card.focusBody()
          Keys.onEnterPressed: card.focusBody()
          Keys.onEscapePressed: function(event) {
            card.unfocus()
            card.escapePressed()
            event.accepted = true
          }
          Keys.onPressed: function(event) {
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
              card.addRequested(card.noteId)
              event.accepted = true
            }
          }
        }
      }

      // Header action buttons (quiet at rest, crisp on hover/focus)
      Row {
        id: actionsRow
        z: 3
        anchors {
          right: parent.right
          rightMargin: Style.space(6)
          verticalCenter: parent.verticalCenter
        }
        spacing: Style.space(2)
        opacity: card.hovered || card.editing || card.peeking ? 1.0 : 0.22

        Behavior on opacity {
          NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
        }

        HeaderIconButton {
          glyph: card.collapsed ? "▸" : "▾"
          onClicked: {
            card.activated(card.noteId)
            card.collapseToggled(card.noteId)
          }
        }

        HeaderIconButton {
          glyph: "+"
          onClicked: {
            card.activated(card.noteId)
            card.addRequested(card.noteId)
          }
        }

        HeaderIconButton {
          glyph: "×"
          danger: true
          onClicked: card.deleteRequested(card.noteId)
        }
      }
    }

    // Subtle divider between header and body
    Rectangle {
      id: headerDivider
      visible: !card.collapsed
      anchors {
        top: header.bottom
        left: parent.left
        right: parent.right
        leftMargin: Style.space(10)
        rightMargin: Style.space(10)
      }
      height: 1
      color: Util.alpha(Commons.Color.foreground, 0.10)
    }

    // Scrollable plain-text note body
    Item {
      id: bodyContainer
      visible: !card.collapsed
      anchors {
        top: headerDivider.bottom
        left: parent.left
        right: parent.right
        bottom: parent.bottom
        topMargin: Style.space(6)
        bottomMargin: Style.space(8)
        leftMargin: Style.space(10)
        rightMargin: Style.space(10)
      }

      // Clicking empty space below text focuses editor at end
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.IBeamCursor
        onClicked: card.focusBody()
      }

      Flickable {
        id: bodyFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, bodyEdit.implicitHeight + Style.space(10))
        clip: true
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds

        WheelHandler {
          acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
          onWheel: function(event) {
            Util.wheelScroll(bodyFlick, event, Style.space(36))
          }
        }

        Text {
          anchors {
            top: parent.top
            left: parent.left
            right: parent.right
          }
          visible: bodyEdit.text.length === 0
          textFormat: Text.PlainText
          text: card.strings.t("note.bodyPlaceholder")
          color: Util.alpha(Commons.Color.foreground, 0.34)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          wrapMode: Text.WordWrap
        }

        TextEdit {
          id: bodyEdit
          width: bodyFlick.width
          height: Math.max(bodyFlick.height, implicitHeight)
          text: card.bodyText
          textFormat: TextEdit.PlainText
          wrapMode: TextEdit.Wrap
          color: Util.alpha(Commons.Color.foreground, 0.94)
          selectionColor: Util.alpha(card.accentTone, 0.35)
          selectedTextColor: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          selectByMouse: true
          persistentSelection: false

          onActiveFocusChanged: {
            if (activeFocus) card.activated(card.noteId)
          }

          onTextChanged: {
            if (text.length > Store.MAX_BODY_LENGTH) {
              var pos = cursorPosition
              text = text.slice(0, Store.MAX_BODY_LENGTH)
              cursorPosition = Math.min(pos, text.length)
            }
            if (activeFocus && text !== card.bodyText) {
              card.bodyEdited(card.noteId, text)
            }
          }

          onCursorRectangleChanged: {
            if (!activeFocus) return
            if (cursorRectangle.y < bodyFlick.contentY) {
              bodyFlick.contentY = cursorRectangle.y
            } else if (cursorRectangle.y + cursorRectangle.height > bodyFlick.contentY + bodyFlick.height) {
              bodyFlick.contentY = Math.max(0, cursorRectangle.y + cursorRectangle.height - bodyFlick.height)
            }
          }

          Keys.onEscapePressed: function(event) {
            card.unfocus()
            card.escapePressed()
            event.accepted = true
          }

          Keys.onPressed: function(event) {
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
              card.addRequested(card.noteId)
              event.accepted = true
            }
          }
        }
      }
    }

    // Subtle bottom-right resize grip
    Item {
      id: resizeHandle
      visible: !card.collapsed
      anchors {
        right: parent.right
        bottom: parent.bottom
      }
      width: Style.space(16)
      height: Style.space(16)
      opacity: card.hovered || card.resizing ? 0.65 : 0.0

      Behavior on opacity {
        NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
      }

      // Two tiny diagonal grip ticks
      Rectangle {
        width: 7
        height: 1
        rotation: -45
        color: Commons.Color.foreground
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: 2
        anchors.verticalCenterOffset: 2
      }
      Rectangle {
        width: 4
        height: 1
        rotation: -45
        color: Commons.Color.foreground
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: 4
        anchors.verticalCenterOffset: 4
      }

      MouseArea {
        id: resizeArea
        anchors.fill: parent
        cursorShape: Qt.SizeFDiagCursor
        onPressed: function(mouse) {
          card.activated(card.noteId)
          var pt = resizeArea.mapToItem(card.boundsItem, mouse.x, mouse.y)
          card.resizeStartSceneX = pt.x
          card.resizeStartSceneY = pt.y
          card.resizeOrigW = card.width
          card.resizeOrigH = card.height
          card.resizing = true
          card.pointerCaptureChanged(true)
        }
        onPositionChanged: function(mouse) {
          if (!card.resizing) return
          var pt = resizeArea.mapToItem(card.boundsItem, mouse.x, mouse.y)
          var maxW = Math.min(card.maxWidth, card.boundsItem.width - card.x - 16)
          var maxH = Math.min(card.maxHeight, card.boundsItem.height - card.y - 16)
          card.width = Math.round(Util.clamp(card.resizeOrigW + (pt.x - card.resizeStartSceneX), Store.MIN_WIDTH, Math.max(Store.MIN_WIDTH, maxW)))
          card.height = Math.round(Util.clamp(card.resizeOrigH + (pt.y - card.resizeStartSceneY), Store.MIN_HEIGHT, Math.max(Store.MIN_HEIGHT, maxH)))
        }
        onReleased: {
          if (!card.resizing) return
          card.resizing = false
          card.pointerCaptureChanged(false)
          card.resized(card.noteId, Math.round(card.width), Math.round(card.height))
        }
        onCanceled: {
          if (!card.resizing) return
          card.resizing = false
          card.pointerCaptureChanged(false)
          card.resized(card.noteId, Math.round(card.width), Math.round(card.height))
        }
      }
    }
  }

  component HeaderIconButton: Item {
    id: btn
    required property string glyph
    property bool danger: false
    signal clicked()

    width: Style.space(20)
    height: Style.space(20)

    Rectangle {
      anchors.fill: parent
      radius: Math.min(4, Style.cornerRadius)
      color: btnArea.containsMouse
        ? Util.alpha(btn.danger ? Commons.Color.urgent : Commons.Color.foreground, 0.18)
        : "transparent"
    }

    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: btn.glyph
      color: btnArea.containsMouse && btn.danger
        ? Commons.Color.urgent
        : Util.alpha(Commons.Color.foreground, btnArea.containsMouse ? 1.0 : 0.72)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }

    MouseArea {
      id: btnArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: btn.clicked()
    }
  }
}
