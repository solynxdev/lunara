.pragma library

/*
 * Relief sampling and ASCII shading adapted from Fetch.
 *
 * ISC License
 *
 * Copyright (c) 2026 areofyl
 *
 * Permission to use, copy, modify, and/or distribute this software for any
 * purpose with or without fee is hereby granted, provided that the above
 * copyright notice and this permission notice appear in all copies.
 *
 * THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 * WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 * MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 * ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 * WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
 * ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
 * OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
 */

const weights = {
    " ": 0, M: 1, N: 0.88, m: 0.76, d: 0.66, h: 0.56, b: 0.56, y: 0.46,
    o: 0.38, n: 0.38, s: 0.30, "+": 0.22, "=": 0.22, ":": 0.18, "-": 0.14,
    "`": 0.08, ".": 0.10, "/": 0.12, "'": 0.06, "█": 1, "▓": 0.75,
    "▒": 0.50, "░": 0.25, "▀": 0.50, "▄": 0.50, "▌": 0.50, "▐": 0.50
}

function weight(glyph) {
    if (glyph in weights)
        return weights[glyph]
    if (/[A-Z]/.test(glyph))
        return 0.80
    if (/[a-z]/.test(glyph))
        return 0.50
    if (/[0-9]/.test(glyph))
        return 0.40
    return glyph.codePointAt(0) < 128 ? 0.15 : 0.50
}

function relief(rows, columns, advance, lineHeight) {
    const heights = rows.map(row => row.map(weight))
    const heightAt = (row, col) => heights[row]?.[col] ?? 0
    let count = 0
    let sum = 0
    let squares = 0
    for (const row of heights) {
        for (const h of row) {
            if (h > 0) {
                count++
                sum += h
                squares += h * h
            }
        }
    }
    if (count === 0 || advance <= 0 || lineHeight <= 0)
        return { points: new Float32Array(0), outline: [] }

    const deviation = Math.sqrt(Math.max(0, squares / count - (sum / count) ** 2))
    const maxDepth = advance * 2.57 * (1 + 2 * Math.max(0, 1 - deviation / 0.25))
    const points = []
    const outline = []
    const offsets = [-1 / 3, 0, 1 / 3]
    for (let row = 0; row < heights.length; row++) {
        let leftEdge = Infinity
        let rightEdge = -Infinity
        let rowDepth = 0
        for (let col = 0; col < heights[row].length; col++) {
            const h = heightAt(row, col)
            if (h <= 0)
                continue
            leftEdge = Math.min(leftEdge, col)
            rightEdge = col + 1
            rowDepth = Math.max(rowDepth, h * maxDepth)
            const left = heightAt(row, col - 1)
            const right = heightAt(row, col + 1)
            const up = heightAt(row - 1, col)
            const down = heightAt(row + 1, col)
            const nx = (right - left) * maxDepth / (2 * advance)
            const ny = (up - down) * maxDepth / (2 * lineHeight)
            const normal = 1 / Math.hypot(nx, ny, 1)
            const layers = left && right && up && down ? 6 : 2
            const glyph = rows[row][col].codePointAt(0)
            for (const v of offsets) {
                for (const u of offsets) {
                    const hX = h + Math.abs(u) * ((u < 0 ? left : right) - h)
                    const neighbor = heightAt(row + Math.sign(v), col + Math.sign(u))
                    const hY = v < 0 ? up : down
                    const hXY = hY + Math.abs(u) * (neighbor - hY)
                    const depth = maxDepth * (hX + Math.abs(v) * (hXY - hX))
                    const x = (col + 0.5 + u - columns / 2) * advance
                    const y = (rows.length / 2 - row - 0.5 - v) * lineHeight
                    for (let layer = 0; layer < layers; layer++) {
                        const facing = 2 * layer / (layers - 1) - 1
                        const length = Math.max(0.4, Math.abs(facing))
                        points.push(x, y, facing * depth, nx * normal, ny * normal, length * Math.sign(facing) * normal, glyph)
                    }
                }
            }
        }
        if (leftEdge < rightEdge) {
            const y = (rows.length / 2 - row) * lineHeight
            for (const edge of [leftEdge, rightEdge]) {
                const x = (edge - columns / 2) * advance
                outline.push([x, y, -rowDepth], [x, y, rowDepth],
                    [x, y - lineHeight, -rowDepth], [x, y - lineHeight, rowDepth])
            }
        }
    }
    return { points: new Float32Array(points), outline: outline }
}

function camera(yaw, pitch, x, y, radius, logoRoom, outline) {
    const sinPitch = Math.sin(pitch)
    const distance = radius * 8
    const view = {
        cosYaw: Math.cos(yaw), sinYaw: Math.sin(yaw),
        cosPitch: Math.cos(pitch), sinPitch: sinPitch,
        x: x, y: y, distance: distance, zoom: 1
    }
    let logoExtent = 1
    for (const point of outline)
        logoExtent = Math.max(logoExtent, Math.abs(project(view, point[0], point[1], point[2]).y - y))
    view.zoom = Math.min(1, logoRoom / logoExtent)
    return view
}

function project(camera, x, y, z) {
    const rotatedZ = x * camera.sinYaw + z * camera.cosYaw
    const depth = rotatedZ * camera.cosPitch - y * camera.sinPitch
    const scale = camera.distance / (camera.distance + depth) * camera.zoom
    return {
        x: camera.x + (x * camera.cosYaw - z * camera.sinYaw) * scale,
        y: camera.y - (y * camera.cosPitch + rotatedZ * camera.sinPitch) * scale,
        depth: depth,
        scale: scale
    }
}

function orbitPlane(tilt, spin, roll) {
    const tx = Math.sin(tilt), cx = Math.cos(tilt)
    const sy = Math.sin(spin), cy = Math.cos(spin)
    const sz = Math.sin(roll), cz = Math.cos(roll)
    return {
        xx: cz * cy, xy: sz, xz: cz * sy,
        zx: tx * sz * cy - cx * sy, zy: -tx * cz, zz: tx * sz * sy + cx * cy
    }
}

function orbit(camera, radius, plane, angle) {
    const x = radius * Math.cos(angle)
    const z = -radius * Math.sin(angle)
    return project(camera, x * plane.xx + z * plane.zx,
        x * plane.xy + z * plane.zy, x * plane.xz + z * plane.zz)
}

function buffer(width, height, advance, lineHeight, originX, originY, logoColumns, logoRows) {
    const minColumns = Math.ceil(width / advance) + 2
    const minRows = Math.ceil(height / lineHeight) + 2
    // Center the sampling cells on the source glyphs when viewed head-on.
    const columns = minColumns + Math.abs(minColumns - logoColumns) % 2
    const rows = minRows + Math.abs(minRows - logoRows) % 2
    return {
        columns: columns, rows: rows,
        x: originX - columns * advance / 2, y: originY - rows * lineHeight / 2,
        advance: advance, lineHeight: lineHeight,
        depth: new Float32Array(columns * rows),
        glyph: new Uint32Array(columns * rows),
        light: new Uint8Array(columns * rows)
    }
}

function hidden(buffer, point, margin) {
    const col = Math.floor((point.x - buffer.x) / buffer.advance)
    const row = Math.floor((point.y - buffer.y) / buffer.lineHeight)
    return col >= 0 && col < buffer.columns && row >= 0 && row < buffer.rows
        && point.depth > buffer.depth[row * buffer.columns + col] + margin
}

function rasterize(buffer, camera, points) {
    const { cosYaw, sinYaw, cosPitch, sinPitch } = camera
    const { columns, rows, advance, lineHeight, depth, light, glyph } = buffer
    depth.fill(Infinity)
    for (let i = 0; i < points.length; i += 7) {
        const x = points[i]
        const y = points[i + 1]
        const z = points[i + 2]
        const rotatedZ = x * sinYaw + z * cosYaw
        const viewZ = rotatedZ * cosPitch - y * sinPitch
        const scale = camera.distance / (camera.distance + viewZ) * camera.zoom
        const col = Math.floor((camera.x + (x * cosYaw - z * sinYaw) * scale - buffer.x) / advance)
        const row = Math.floor((camera.y - (y * cosPitch + rotatedZ * sinPitch) * scale - buffer.y) / lineHeight)
        if (col < 0 || row < 0 || col >= columns || row >= rows)
            continue
        const cell = row * columns + col
        if (viewZ >= depth[cell])
            continue

        const nx = points[i + 3]
        const ny = points[i + 4]
        const nz = points[i + 5]
        const rotatedNz = nx * sinYaw + nz * cosYaw
        const lightX = nx * cosYaw - nz * sinYaw
        const lightY = ny * cosPitch + rotatedNz * sinPitch
        const lightZ = rotatedNz * cosPitch - ny * sinPitch
        const diffuse = Math.max(0, 0.4082 * lightX + 0.8165 * lightY - 0.4082 * lightZ)
        const specular = Math.max(0, 0.2433 * lightX + 0.4865 * lightY - 0.8391 * lightZ) ** 8
        const luminance = 0.08 + 0.62 * diffuse + 0.30 * specular
        depth[cell] = viewZ
        glyph[cell] = points[i + 6]
        light[cell] = Math.round(255 * luminance)
    }
}

function paintLogo(context, buffer, pixelSize, family, primary, shadow, phase, moving) {
    context.font = pixelSize + 'px "' + family + '"'
    context.textAlign = "center"
    context.textBaseline = "middle"
    const { columns, rows, advance, lineHeight, depth, light, glyph } = buffer
    const drift = moving ? pixelSize / 16 : 0
    for (let row = 0; row < rows; row++) {
        for (let col = 0; col < columns; col++) {
            const cell = row * columns + col
            if (depth[cell] === Infinity)
                continue
            context.fillStyle = light[cell] < 95 ? shadow : primary
            context.globalAlpha = 0.57 + 0.43 * light[cell] / 255
            const seed = (col * 7 + row * 11) % 29
            const angle = moving ? phase * (4 + seed % 4) + seed * 2.39996 : 0
            context.fillText(String.fromCodePoint(glyph[cell]), buffer.x + (col + 0.5) * advance + Math.cos(angle) * drift * 0.75,
                buffer.y + (row + 0.5) * lineHeight + Math.sin(angle) * drift)
        }
    }
    context.globalAlpha = 1
}

function paintOrbit(context, buffer, camera, radius, plane, frontColor, rearColor, emphasis, foreground) {
    const segments = 128
    const step = 2 * Math.PI / segments
    context.strokeStyle = foreground ? frontColor : rearColor
    context.lineWidth = 1 + emphasis
    context.beginPath()
    let previous = orbit(camera, radius, plane, 0)
    let connected = false
    for (let i = 1; i <= segments; i++) {
        const point = orbit(camera, radius, plane, step * i)
        const midpoint = {
            x: (previous.x + point.x) / 2,
            y: (previous.y + point.y) / 2,
            depth: (previous.depth + point.depth) / 2
        }
        const visible = (midpoint.depth <= 0) === foreground && !hidden(buffer, midpoint, 1)
        if (visible) {
            if (!connected)
                context.moveTo(previous.x, previous.y)
            context.lineTo(point.x, point.y)
        }
        connected = visible
        previous = point
    }
    context.stroke()
}
