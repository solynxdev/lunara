.pragma library

function avatarSize(height) {
    return Math.round(Math.max(52, Math.min(76, height * 0.074)))
}

function clockSize(height) {
    return Math.round(Math.max(52, Math.min(124, height * 0.125)))
}

function fieldHeight(height) {
    return Math.round(Math.max(42, Math.min(50, height * 0.046)))
}

function fieldWidth(width) {
    return Math.max(1, Math.min(width - 48, 320))
}

function naturalX(width, objectWidth, alignment) {
    const band = Math.min(width, Math.round(Math.min(430, Math.max(260, width * 0.42))))
    const inset = Math.min(width * 0.08, (width - band) / 2)
    return inset + (width - objectWidth - 2 * inset) * alignment
}

function clockFormat(hour24, seconds) {
    return hour24 ? (seconds ? "HH:mm:ss" : "HH:mm") : (seconds ? "h:mm:ss AP" : "h:mm AP")
}

function initials(name) {
    const parts = name.trim().split(/[\s._-]+/).filter(Boolean)
    return (parts.length > 1 ? parts[0][0] + parts[1][0] : name.trim().slice(0, 2) || "?").toUpperCase()
}
