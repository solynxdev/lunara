.pragma library
.import "SnowCollision.js" as Collision

function spawn(flake, first, width, height, range) {
    flake.sizeFactor = Math.pow(Math.random(), 2);
    flake.size = range.x + flake.sizeFactor * (range.y - range.x);
    flake.x = Math.random() * width;
    flake.y = first || Math.random() < 0.24 ? Math.random() * height : -flake.size;
    flake.speed = 17 + flake.size * 10 + Math.random() * 14;
    flake.drift = 5 + Math.random() * 10;
    flake.phase = Math.random() * Math.PI * 2;
    flake.age = first ? -Math.random() * 2.4 : 0;
    flake.fadeIn = 0.6 + Math.random() * 1.2;
    flake.brightness = 0.42 + Math.random() * 0.43;
    flake.ledgeId = "";
    flake.lastLedge = null;
    flake.expires = null;
    flake.launchVelocity = null;
    flake.sprite.width = flake.size;
    flake.sprite.x = flake.x;
    flake.sprite.y = flake.y;
    flake.sprite.opacity = 0;
}

function resize(flake, range) {
    const size = range.x + flake.sizeFactor * (range.y - range.x);
    const change = size - flake.size;
    flake.size = size;
    flake.speed += change * 10;
    flake.x -= change / 2;
    flake.y -= change;
    flake.sprite.width = size;
    flake.sprite.x = flake.x;
    flake.sprite.y = flake.y;
}

function smooth(t) {
    t = Math.max(0, Math.min(1, t));
    return t * t * (3 - 2 * t);
}

function updateOpacity(flake) {
    const countdown = flake.expires !== null ? flake.expires - flake.age
        : flake.ledgeId ? flake.restDuration - flake.restAge : Infinity;
    const rest = countdown / 1.3;
    flake.sprite.opacity = flake.brightness * smooth(flake.age / flake.fadeIn) * smooth(rest);
}

function placeOn(flake, ledge) {
    const t = flake.restPosition;
    flake.x = ledge.x1 + (ledge.x2 - ledge.x1) * t - flake.size / 2;
    flake.y = ledge.y1 + (ledge.y2 - ledge.y1) * t - flake.size - 1 - flake.phase % 2;
    flake.sprite.x = flake.x;
    flake.sprite.y = flake.y;
}

function kick(flake, ledge, bars, dt, scale) {
    if (!bars?.swept || bars.grid.byId.get(ledge.id) !== ledge)
        return;
    const t = flake.restPosition;
    const oldY = ledge.oldY1 + ledge.oldSlope * (ledge.oldX2 - ledge.oldX1) * t;
    const newY = ledge.y1 + (ledge.y2 - ledge.y1) * t;
    const speed = (oldY - newY) / dt;
    if (speed <= 160 * scale)
        return;
    if (flake.expires === null)
        flake.expires = flake.age + flake.restDuration - flake.restAge;
    flake.launchVelocity = -Math.min(185 * scale, 0.45 * speed);
    flake.lastLedge = null;
    flake.ledgeId = "";
    updateOpacity(flake);
}

function advance(flake, dt, width, height, scale, supports, bars) {
    flake.age += dt;
    if (flake.expires !== null && flake.age >= flake.expires)
        return false;
    const fading = flake.expires !== null && flake.expires - flake.age < 1.3;
    if (flake.age < 0)
        return true;
    if (flake.ledgeId) {
        const ledge = supports?.byId.get(flake.ledgeId) ?? bars?.grid.byId.get(flake.ledgeId);
        if (ledge) {
            flake.restAge += dt;
            if (flake.restAge >= flake.restDuration)
                return false;
            if (fading || flake.age <= flake.fadeIn + dt || flake.restAge > flake.restDuration - 1.3)
                updateOpacity(flake);
            if (ledge !== flake.lastLedge) {
                placeOn(flake, ledge);
                flake.lastLedge = ledge;
                kick(flake, ledge, bars, dt, scale);
            }
            return true;
        }
        flake.ledgeId = "";
        flake.lastLedge = null;
        updateOpacity(flake);
    } else if (fading || flake.age <= flake.fadeIn + dt) {
        updateOpacity(flake);
    }

    const drift = 3 + Math.sin(flake.phase + flake.age * 0.82) * flake.drift;
    const nextX = flake.x + drift * dt;
    const fallSpeed = flake.speed * scale;
    let nextY = flake.y + fallSpeed * dt;
    if (flake.launchVelocity !== null) {
        const velocity = Math.min(fallSpeed, flake.launchVelocity + 440 * scale * dt);
        nextY = flake.y + (velocity + flake.launchVelocity) * 0.5 * dt;
        flake.launchVelocity = velocity < fallSpeed ? velocity : null;
    }
    const radius = flake.size / 2;
    const x = flake.x + radius, x2 = nextX + radius;
    const y = flake.y + flake.size, y2 = nextY + flake.size;
    let hit = supports && y2 >= supports.topEdge && y <= supports.bottomEdge && y2 >= y ? Collision.hit(supports, x, y, x2, y2, null) : null;
    if (bars && Math.max(y, y2) >= bars.grid.topEdge && Math.min(y, y2) <= bars.grid.bottomEdge && (y2 >= y || bars.swept))
        hit = Collision.hit(bars.grid, x, y, x2, y2, hit, bars.swept);
    if (hit) {
        flake.ledgeId = hit.ledge.id;
        flake.restPosition = hit.position;
        flake.restAge = 0;
        flake.restDuration = 4 + Math.random() * 4;
        flake.launchVelocity = null;
        placeOn(flake, hit.ledge);
        flake.lastLedge = hit.ledge;
        kick(flake, hit.ledge, bars, dt, scale);
        return true;
    }

    flake.x = nextX;
    flake.y = nextY;
    flake.sprite.x = nextX;
    flake.sprite.y = nextY;
    return nextX <= width && nextX >= -flake.size && nextY <= height;
}

function step(flakes, idle, dt, width, height, scale, surfaces, bars) {
    for (let i = flakes.length - 1; i >= 0; i--) {
        const flake = flakes[i];
        if (advance(flake, dt, width, height, scale, surfaces, bars))
            continue;
        const last = flakes.pop();
        if (i < flakes.length)
            flakes[i] = last;
        if (idle.length < 24) {
            flake.sprite.visible = false;
            idle.push(flake);
        } else {
            flake.sprite.destroy();
        }
    }
}
