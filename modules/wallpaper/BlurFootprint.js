.pragma library

function bands(bounds, size, radius, rotation, left, top, right, bottom) {
    const angle = rotation * Math.PI / 180;
    const cos = Math.cos(angle);
    const sin = Math.sin(angle);
    const centerX = bounds.x + bounds.width / 2;
    const centerY = bounds.y + bounds.height / 2;
    const halfWidth = size.width / 2;
    const halfHeight = size.height / 2;
    function point(x, y) {
        return Qt.point(centerX + x * cos - y * sin, centerY + x * sin + y * cos);
    }
    function corners(x, y) {
        return [point(-x, -y), point(x, -y), point(x, y), point(-x, y)];
    }
    // A rounded rectangle is the union of two strips and four corner disks.
    const innerX = halfWidth - radius;
    const innerY = halfHeight - radius;
    const strips = [corners(halfWidth, innerY), corners(innerX, halfHeight)];
    const disks = radius > 0 ? corners(innerX, innerY) : [];
    const rows = [];
    for (let y = top; y < bottom; y++) {
        const scan = y + 0.5;
        let start = Infinity;
        let end = -Infinity;
        for (const strip of strips) {
            for (let i = 0; i < strip.length; i++) {
                const a = strip[i];
                const b = strip[(i + 1) % strip.length];
                if ((a.y <= scan) !== (b.y <= scan)) {
                    const x = a.x + (b.x - a.x) * (scan - a.y) / (b.y - a.y);
                    start = Math.min(start, x);
                    end = Math.max(end, x);
                }
            }
        }
        for (const disk of disks) {
            const dy = scan - disk.y;
            if (Math.abs(dy) < radius) {
                const span = Math.sqrt(radius * radius - dy * dy);
                start = Math.min(start, disk.x - span);
                end = Math.max(end, disk.x + span);
            }
        }
        const x = Math.max(left, Math.ceil(start - 0.5)) - left;
        const width = Math.min(right, Math.ceil(end - 0.5)) - left - x;
        if (width <= 0)
            continue;
        const previous = rows[rows.length - 1];
        if (previous && previous.x === x && previous.width === width && previous.y + previous.height === y - top)
            rows[rows.length - 1] = Qt.rect(x, previous.y, width, previous.height + 1);
        else
            rows.push(Qt.rect(x, y - top, width, 1));
    }
    return rows;
}
