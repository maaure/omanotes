.pragma library

var TINTS = ["neutral", "accent", "warning", "urgent", "muted"]
var MIN_WIDTH = 210
var MAX_WIDTH = 520
var MIN_HEIGHT = 120
var MAX_HEIGHT = 560
var DEFAULT_WIDTH = 264
var DEFAULT_HEIGHT = 196
var MAX_NOTES = 24
var MAX_TITLE_LENGTH = 80
var MAX_BODY_LENGTH = 8000

function clamp(value, min, max) {
  var n = Number(value)
  if (!isFinite(n)) return min
  return Math.max(min, Math.min(max, n))
}

function nextTint(current) {
  var idx = TINTS.indexOf(String(current || "neutral"))
  return TINTS[(idx + 1) % TINTS.length]
}

function validTint(value) {
  var s = String(value || "neutral")
  return TINTS.indexOf(s) !== -1 ? s : "neutral"
}

function makeId() {
  return "n-" + Date.now().toString(36) + "-" + Math.floor(Math.random() * 1679616).toString(36)
}

function sanitizeNote(raw, index, screenWidth, screenHeight, topInset, bottomInset, leftInset, rightInset) {
  if (!raw || typeof raw !== "object") return null
  var sw = Math.max(400, Number(screenWidth) || 1920)
  var sh = Math.max(300, Number(screenHeight) || 1080)
  var w = Math.round(clamp(raw.width !== undefined ? raw.width : DEFAULT_WIDTH, MIN_WIDTH, Math.min(MAX_WIDTH, sw - 32)))
  var h = Math.round(clamp(raw.height !== undefined ? raw.height : DEFAULT_HEIGHT, MIN_HEIGHT, Math.min(MAX_HEIGHT, sh - 64)))
  var minX = Math.round((Number(leftInset) || 0) + 16)
  var minY = Math.round((Number(topInset) || 0) + 16)
  var maxX = Math.max(minX, Math.round(sw - (Number(rightInset) || 0) - w - 16))
  var maxY = Math.max(minY, Math.round(sh - (Number(bottomInset) || 0) - h - 16))
  var defaultX = Math.max(minX, maxX - (index % 4) * 24)
  var defaultY = Math.min(maxY, minY + (index % 5) * 32)
  return {
    id: String(raw.id || makeId()).slice(0, 48),
    title: String(raw.title || "").slice(0, MAX_TITLE_LENGTH),
    body: String(raw.body || "").slice(0, MAX_BODY_LENGTH),
    x: Math.round(clamp(raw.x !== undefined ? raw.x : defaultX, minX, maxX)),
    y: Math.round(clamp(raw.y !== undefined ? raw.y : defaultY, minY, maxY)),
    width: w,
    height: h,
    tint: validTint(raw.tint),
    collapsed: raw.collapsed === true,
    z: isFinite(Number(raw.z)) ? Math.round(Number(raw.z)) : (index + 1),
    screen: String(raw.screen || "")
  }
}

function parseStore(rawText, screenWidth, screenHeight, insets) {
  var result = { notes: [], visible: true }
  var ins = insets || {}
  var text = String(rawText || "").trim()
  if (!text) return result
  try {
    var parsed = JSON.parse(text)
    if (!parsed || typeof parsed !== "object") return result
    if (typeof parsed.visible === "boolean") result.visible = parsed.visible
    var list = Array.isArray(parsed.notes) ? parsed.notes : []
    var seen = ({})
    for (var i = 0; i < list.length && result.notes.length < MAX_NOTES; i++) {
      var note = sanitizeNote(list[i], i, screenWidth, screenHeight, ins.top, ins.bottom, ins.left, ins.right)
      if (!note || seen[note.id]) continue
      seen[note.id] = true
      result.notes.push(note)
    }
  } catch (e) {
    return result
  }
  return result
}

function serializeStore(notes, visible) {
  return JSON.stringify({
    version: 1,
    visible: visible !== false,
    notes: Array.isArray(notes) ? notes : []
  }, null, 2) + "\n"
}

function nextZ(notes) {
  var maxZ = 0
  for (var i = 0; i < notes.length; i++) {
    var z = Number(notes[i].z) || 0
    if (z > maxZ) maxZ = z
  }
  return maxZ + 1
}

// Pick a clean non-overlapping spawn position starting from the top-right
// corner and cascading neatly downward/leftward.
function pickSpawnPosition(notes, screenWidth, screenHeight, insets, anchorNote) {
  var sw = Math.max(400, Number(screenWidth) || 1920)
  var sh = Math.max(300, Number(screenHeight) || 1080)
  var ins = insets || {}
  var minX = Math.round((Number(ins.left) || 0) + 24)
  var minY = Math.round((Number(ins.top) || 0) + 24)
  var maxX = Math.max(minX, Math.round(sw - (Number(ins.right) || 0) - DEFAULT_WIDTH - 24))
  var maxY = Math.max(minY, Math.round(sh - (Number(ins.bottom) || 0) - DEFAULT_HEIGHT - 24))

  var candidates = []
  if (anchorNote) {
    candidates.push({ x: anchorNote.x - DEFAULT_WIDTH - 18, y: anchorNote.y })
    candidates.push({ x: anchorNote.x, y: anchorNote.y + (anchorNote.collapsed ? 48 : anchorNote.height) + 18 })
    candidates.push({ x: anchorNote.x + anchorNote.width + 18, y: anchorNote.y })
    candidates.push({ x: anchorNote.x + 28, y: anchorNote.y + 28 })
  }

  // Right column top-to-bottom, then shift one column left
  for (var col = 0; col < 4; col++) {
    var cx = maxX - col * (DEFAULT_WIDTH + 18)
    if (cx < minX) break
    for (var row = 0; row < 4; row++) {
      var cy = minY + row * (DEFAULT_HEIGHT + 18)
      if (cy > maxY) break
      candidates.push({ x: cx, y: cy })
    }
  }

  for (var i = 0; i < candidates.length; i++) {
    var cand = candidates[i]
    if (cand.x < minX || cand.x > maxX || cand.y < minY || cand.y > maxY) continue
    var overlaps = false
    for (var j = 0; j < notes.length; j++) {
      var n = notes[j]
      var nh = n.collapsed ? 36 : n.height
      if (cand.x < n.x + n.width + 10 && cand.x + DEFAULT_WIDTH + 10 > n.x
          && cand.y < n.y + nh + 10 && cand.y + DEFAULT_HEIGHT + 10 > n.y) {
        overlaps = true
        break
      }
    }
    if (!overlaps) return { x: Math.round(cand.x), y: Math.round(cand.y) }
  }

  var step = (notes.length % 6) * 28
  return {
    x: Math.round(clamp(maxX - step, minX, maxX)),
    y: Math.round(clamp(minY + step, minY, maxY))
  }
}
