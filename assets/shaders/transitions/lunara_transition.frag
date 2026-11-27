#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float progress;
    float transitionType;
    vec2 origin;
    vec4 params;
    vec4 tint;
    vec2 localSize;
    vec2 outputOffset;
    vec2 axisX;
    vec2 axisY;
};

float cellNoise(vec2 cell) {
    return fract(sin(dot(cell, vec2(12.9898, 78.233)) + params.z) * 43758.5453);
}

void main() {
    if (progress <= 0.0 || progress >= 1.0) {
        fragColor = vec4(step(1.0, progress)) * qt_Opacity;
        return;
    }

    vec2 uv = (outputOffset + axisX * (qt_TexCoord0.x * localSize.x) + axisY * (qt_TexCoord0.y * localSize.y)) / itemSize;
    float alpha;
    if (transitionType < 10.5) {
        vec2 tile = floor(uv * itemSize / max(8.0, itemSize.y / 72.0));
        float arrival = cellNoise(tile);
        alpha = smoothstep(arrival - 0.025, arrival + 0.025, progress);
    } else if (transitionType < 11.5) {
        vec2 tile = uv * itemSize / max(24.0, itemSize.y / 12.0);
        float parity = mod(floor(tile.x) + floor(tile.y), 2.0);
        float across = mix(fract(tile.x), 1.0 - fract(tile.x), parity);
        float along = params.y < 0.5 || params.y > 3.5 ? uv.x
            : params.y < 1.5 ? 1.0 - uv.x : params.y < 2.5 ? uv.y : 1.0 - uv.y;
        float arrival = along * 0.5 + across * 0.5;
        alpha = smoothstep(arrival - 0.018, arrival + 0.018, progress);
    } else {
        vec2 centered = abs(uv - origin) * itemSize;
        vec2 extent = max(origin, 1.0 - origin) * itemSize;
        float distance = (centered.x + centered.y) / (extent.x + extent.y);
        alpha = smoothstep(distance - 0.015, distance + 0.015, progress);
    }
    fragColor = vec4(alpha) * qt_Opacity;
}
