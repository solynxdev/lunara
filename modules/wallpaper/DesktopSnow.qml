pragma ComponentBehavior: Bound
import QtQuick
import "../.."
import "SnowCollision.js" as Collision
import "SnowMotion.js" as Simulation

Item {
    id: root

    property var ledges: []
    property var visualizers: []
    readonly property var support: ledges.length ? Collision.index(ledges, width, height) : null
    property var visualizerFrame: null

    function sampleVisualizers() {
        if (!visualizers.length) {
            visualizerFrame = null;
            return null;
        }

        const previous = visualizerFrame;
        const continuous = previous?.visualizers === visualizers && previous.width === width && previous.height === height;
        if (continuous && visualizers.every((entry, index) => entry.source.currentLevels === previous.levels[index]))
            return previous.still;

        const levels = visualizers.map(entry => entry.source.currentLevels);
        const edges = [];
        for (let index = 0; index < visualizers.length; index++) {
            const entry = visualizers[index];
            const minimumX = entry.axisAligned ? -entry.origin.x / entry.xx : 0;
            const maximumX = entry.axisAligned ? (width - entry.origin.x) / entry.xx : entry.source.width;
            const ox = entry.origin.x, oy = entry.origin.y;
            const xx = entry.xx, xy = entry.xy, yx = entry.yx, yy = entry.yy;
            for (const bar of entry.source.snowBarOutlines(levels[index], minimumX, maximumX, !entry.axisAligned)) {
                const points = bar.points.map(([x, y]) => entry.affine
                    ? ({ x: ox + x * xx + y * xy, y: oy + x * yx + y * yy })
                    : entry.source.mapToItem(entry.target, x, y));
                const count = entry.axisAligned ? points.length - 1 : points.length;
                for (let side = 0; side < count; side++) {
                    const first = points[side];
                    const second = points[(side + 1) % points.length];
                    if (second.x - first.x > 0.01)
                        edges.push({ id: entry.id + "/bar/" + bar.id + "/" + side,
                            x1: first.x, x2: second.x, y1: first.y, y2: second.y });
                }
            }
        }
        const grid = Collision.index(edges, width, height, continuous ? previous.grid.byId : null);
        visualizerFrame = { visualizers, levels, width, height, grid, still: { grid, swept: false } };
        return { grid, swept: continuous };
    }
    readonly property real flightScale: Math.max(1, height / 1080)
    readonly property int spawnRate: Config.snowSpawnRate
    readonly property point sizeRange: Config.snowSizeRange
    property var activeFlakes: []
    property var idleFlakes: []
    property real elapsed: 0
    property real spawnBudget: 0
    property bool seeded: false

    onSizeRangeChanged: {
        for (const flake of activeFlakes)
            Simulation.resize(flake, sizeRange);
    }

    function emitFlake(first) {
        const flake = idleFlakes.pop() ?? { sprite: snowflakeFactory.createObject(root) };
        Simulation.spawn(flake, first, width, height, sizeRange);
        flake.sprite.visible = true;
        activeFlakes.push(flake);
    }

    function step(delta) {
        elapsed += delta;
        if (elapsed < 1 / 65)
            return;

        const dt = Math.min(elapsed, 0.05);
        elapsed = 0;
        Simulation.step(activeFlakes, idleFlakes, dt, width, height, flightScale, support, sampleVisualizers());

        if (!seeded) {
            const count = Math.max(24, Math.min(112, Math.round(width * height / 26000)));
            for (let index = 0; index < count; index++)
                emitFlake(true);
            seeded = true;
        }

        spawnBudget += dt * spawnRate / 60;
        while (spawnBudget >= 1) {
            emitFlake(false);
            spawnBudget -= 1;
        }
    }

    FrameAnimation {
        running: root.visible && root.width > 0 && root.height > 0
        onTriggered: root.step(frameTime)
    }

    Component {
        id: snowflakeFactory
        Image {
            source: "snowflake.svg"
            width: 1
            height: width
            opacity: 0
        }
    }
}
