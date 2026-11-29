.pragma library

const cellWidth = 96;
const cellHeight = 48;

function index(ledges, width, height, previous) {
    const columns = Math.ceil(width / cellWidth);
    const rows = Math.ceil(height / cellHeight);
    const cells = [];
    const byId = new Map();
    let topEdge = Infinity;
    let bottomEdge = -Infinity;
    for (const ledge of ledges) {
        const old = previous?.get(ledge.id) ?? ledge;
        const left = Math.min(old.x1, ledge.x1);
        const right = Math.max(old.x2, ledge.x2);
        const top = Math.min(old.y1, old.y2, ledge.y1, ledge.y2);
        const bottom = Math.max(old.y1, old.y2, ledge.y1, ledge.y2);
        if (right < 0 || left > width || bottom < 0 || top > height)
            continue;

        topEdge = Math.min(topEdge, top);
        bottomEdge = Math.max(bottomEdge, bottom);
        const segment = { id: ledge.id, left, right, x1: ledge.x1, x2: ledge.x2, y1: ledge.y1, y2: ledge.y2,
            slope: (ledge.y2 - ledge.y1) / (ledge.x2 - ledge.x1),
            oldX1: old.x1, oldX2: old.x2, oldY1: old.y1,
            oldSlope: (old.y2 - old.y1) / (old.x2 - old.x1) };
        const firstColumn = Math.max(0, Math.floor(left / cellWidth));
        const lastColumn = Math.min(columns - 1, Math.floor(right / cellWidth));
        const firstRow = Math.max(0, Math.floor(top / cellHeight));
        const lastRow = Math.min(rows - 1, Math.floor(bottom / cellHeight));
        for (let row = firstRow; row <= lastRow; row++) {
            for (let column = firstColumn; column <= lastColumn; column++) {
                const key = row * columns + column;
                if (!cells[key])
                    cells[key] = [];
                cells[key].push(segment);
            }
        }
        byId.set(segment.id, segment);
    }
    return { cells, byId, rows, columns, topEdge, bottomEdge };
}

function hit(grid, x, y, nextX, nextY, earlier, swept) {
    const minY = Math.min(y, nextY);
    const maxY = Math.max(y, nextY);
    if (minY > grid.bottomEdge || maxY < grid.topEdge)
        return earlier;
    let best = earlier;
    let time = earlier?.time ?? 2;
    const minX = Math.min(x, nextX);
    const maxX = Math.max(x, nextX);
    const firstColumn = Math.max(0, Math.floor(minX / cellWidth));
    const lastColumn = Math.min(grid.columns - 1, Math.floor(maxX / cellWidth));
    const firstRow = Math.max(0, Math.floor(minY / cellHeight));
    const lastRow = Math.min(grid.rows - 1, Math.floor(maxY / cellHeight));
    for (let row = firstRow; row <= lastRow; row++) {
        for (let column = firstColumn; column <= lastColumn; column++) {
            const candidates = grid.cells[row * grid.columns + column];
            if (!candidates)
                continue;
            for (const ledge of candidates) {
                if (maxX < ledge.left || minX > ledge.right)
                    continue;

                const oldX = swept ? ledge.oldX1 : ledge.x1;
                const oldRight = swept ? ledge.oldX2 : ledge.x2;
                const before = y - (swept ? ledge.oldY1 : ledge.y1) - (x - oldX) * (swept ? ledge.oldSlope : ledge.slope);
                const after = nextY - ledge.y1 - (nextX - ledge.x1) * ledge.slope;
                if (before > 0 || after < 0 || before === after)
                    continue;

                const contact = -before / (after - before);
                if (contact >= time)
                    continue;

                const position = x + (nextX - x) * contact;
                const left = oldX + (ledge.x1 - oldX) * contact;
                const right = oldRight + (ledge.x2 - oldRight) * contact;
                if (position < left || position > right)
                    continue;

                time = contact;
                best = { ledge, time, position: (position - left) / (right - left) };
            }
        }
    }
    return best;
}
