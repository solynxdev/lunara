#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 size;

    float topLeftRadius;
    float topRightRadius;
    float bottomRightRadius;
    float bottomLeftRadius;

    float roundingPower;
    float borderWidth;
    float attachedEdge;
    float edgeJoinDepth;
    float wingExtent;

    vec4 fillColor;
    vec4 strokeColor;
    vec4 sheenColor;
};

const float SMOOTHING_CONSTANT = 0.587;

float getRadius(vec2 p) {
    if (p.x < 0.0) {
        return p.y < 0.0 ? topLeftRadius : bottomLeftRadius;
    }

    return p.y < 0.0 ? topRightRadius : bottomRightRadius;
}

// Corner silhouette for one quadrant.
//
// `radius` is the corner box, the same semantics as Rectangle.radius: it is
// how far the curve reaches in from each edge. It is clamped per axis rather
// than by the smaller dimension, so a thin bar can use a radius larger than
// half its height and still get a long, continuous end curve. On a tall card
// both axes clamp to the same value and this behaves like a normal squircle.
//
// The corner is a superellipse in normalised space:
//     (|qx| / rx)^power + (|qy| / ry)^power = 1
// The distance below is normalised by the analytic gradient, which keeps the
// one-pixel antialiasing smooth even when rx and ry differ a lot.
float shapeAlpha(vec2 pos, vec2 boxSize, vec2 radius, float power) {
    vec2 halfSize = boxSize * 0.5;
    vec2 r = clamp(radius, vec2(0.0), halfSize);

    // Plain box distance, used for square corners (radius 0).
    vec2 boxQ = abs(pos) - halfSize;
    float boxDistance = length(max(boxQ, vec2(0.0))) + min(max(boxQ.x, boxQ.y), 0.0);

    if (r.x < 0.001 || r.y < 0.001)
        return 1.0 - smoothstep(-SMOOTHING_CONSTANT, SMOOTHING_CONSTANT, boxDistance);

    vec2 q = abs(pos) - (halfSize - r);
    float side = min(max(q.x, q.y), 0.0);

    vec2 n = max(q, vec2(0.0)) / r;
    float fn = pow(pow(n.x, power) + pow(n.y, power), 1.0 / power);

    float distance;
    if (fn > 0.0) {
        vec2 unit = n / fn;
        vec2 gradient = vec2(
            pow(unit.x, power - 1.0) / r.x,
            pow(unit.y, power - 1.0) / r.y
        );
        distance = (fn - 1.0) / length(gradient) + side;
    } else {
        // Deep inside the straight section of the shape.
        distance = side - min(r.x, r.y);
    }

    return 1.0 - smoothstep(-SMOOTHING_CONSTANT, SMOOTHING_CONSTANT, distance);
}

void main() {
    vec2 pos = (qt_TexCoord0 - vec2(0.5)) * vec2(size.x + 2.0 * wingExtent, size.y);
    float edgeDistance = (attachedEdge < 0.0 ? 1.0 - qt_TexCoord0.y : qt_TexCoord0.y) * size.y;
    float wingDistance = abs(pos.x) - size.x * 0.5;

    if (wingExtent > 0.0 && wingDistance >= 0.0) {
        vec2 corner = vec2(wingExtent - wingDistance, wingExtent - edgeDistance);
        float edge = length(max(corner, vec2(0.0))) - wingExtent;
        float coverage = smoothstep(-SMOOTHING_CONSTANT, SMOOTHING_CONSTANT, edge)
            * (1.0 - smoothstep(wingExtent, wingExtent + 1.0, edgeDistance));
        fragColor = fillColor * coverage * qt_Opacity;
        return;
    }

    float power = clamp(roundingPower, 1.0, 16.0);
    float border = clamp(borderWidth, 0.0, min(size.x, size.y) * 0.5);

    // Outer silhouette.
    float outerRadius = getRadius(pos);
    float outerAlpha = shapeAlpha(pos, size, vec2(outerRadius), power);

    // Inner silhouette, inset by the border width.
    vec2 innerSize = max(size - vec2(border * 2.0), vec2(1.0));

    float innerRadius = max(outerRadius - border, 0.0);
    float innerAlpha = 0.0;

    if (border < min(size.x, size.y) * 0.5) {
        innerAlpha = shapeAlpha(pos, innerSize, vec2(innerRadius), power);
    }

    innerAlpha = min(innerAlpha, outerAlpha);

    // Qt Quick supplies premultiplied QColor uniforms.
    float borderAlpha = max(outerAlpha - innerAlpha, 0.0);
    if (wingExtent > 0.0 && edgeDistance < wingExtent) {
        float wing = smoothstep(-SMOOTHING_CONSTANT, SMOOTHING_CONSTANT,
            length(vec2(wingExtent - wingDistance, wingExtent - edgeDistance)) - wingExtent);
        outerAlpha = max(outerAlpha, wing);
    }
    float join = abs(attachedEdge) * (1.0 - smoothstep(edgeJoinDepth, edgeJoinDepth + 1.0, edgeDistance));
    innerAlpha += borderAlpha * join;
    borderAlpha *= 1.0 - join;
    float rim = 1.0 - smoothstep(0.0, 0.66, qt_TexCoord0.y);
    float wash = 1.0 - smoothstep(0.0, 0.42, qt_TexCoord0.y);
    float glint = 1.0 - smoothstep(0.03, 0.82, qt_TexCoord0.x);
    vec4 sheen = sheenColor * (wash * (0.22 + 0.36 * glint) * innerAlpha + rim * borderAlpha);
    vec4 material = fillColor * innerAlpha + strokeColor * borderAlpha;
    fragColor = (sheen + material * (1.0 - sheen.a)) * qt_Opacity;
}
