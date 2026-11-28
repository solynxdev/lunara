#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float crossfade;
    float referencesReady;
    mat4 before0;
    mat4 before1;
    mat4 before2;
    mat4 before3;
    mat4 before4;
    mat4 before5;
    mat4 before6;
    mat4 before7;
    mat4 before8;
    mat4 after0;
    mat4 after1;
    mat4 after2;
    mat4 after3;
    mat4 after4;
    mat4 after5;
    mat4 after6;
    mat4 after7;
    mat4 after8;
};

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D revealMask;
layout(binding = 3) uniform sampler2D outgoingImage;
layout(binding = 4) uniform sampler2D incomingImage;

void matchGroup(vec3 color, mat4 after, mat4 before, inout float closest, inout vec3 shift)
{
    for (int i = 0; i < 4; ++i) {
        vec3 offset = color - after[i].rgb;
        float distance = dot(offset, offset);
        if (distance < closest) {
            closest = distance;
            shift = before[i].rgb - after[i].rgb;
        }
    }
}

// Fit a composited pixel to a foreground/background pair and transfer
// its coverage to the old palette.
void matchRamp(vec3 color, vec3 base, vec3 ink, vec3 oldBase, vec3 oldInk,
               inout float closest, inout vec3 shift)
{
    vec3 direction = ink - base;
    float span = dot(direction, direction);
    if (span < 0.00001)
        return;

    float coverage = clamp(dot(color - base, direction) / span, 0.0, 1.0);
    vec3 sampleColor = base + coverage * direction;
    vec3 offset = color - sampleColor;
    float distance = dot(offset, offset);
    if (distance < closest) {
        closest = distance;
        shift = mix(oldBase, oldInk, coverage) - sampleColor;
    }
}

// The Lumen numbers combine the dial, light from a hand, and text. The
// highest halo level is the third vertex, so antialiased text edges also fit.
void matchLumen(vec3 color, vec3 accent, vec3 oldAccent,
                inout float closest, inout vec3 shift)
{
    const float halo = 0.24;
    vec3 base = after3[2].rgb;
    vec3 light = halo * (accent - base);
    vec3 ink = after4[2].rgb - base;
    vec3 offset = color - base;
    float ll = dot(light, light);
    float li = dot(light, ink);
    float ii = dot(ink, ink);
    float determinant = ll * ii - li * li;
    if (determinant < 0.0000002)
        return;

    float il = dot(offset, light);
    float it = dot(offset, ink);
    float l = (ii * il - li * it) / determinant;
    float t = (ll * it - li * il) / determinant;
    if (l < 0.0 || t < 0.0 || l + t > 1.0)
        return;

    vec3 sampleColor = base + l * light + t * ink;
    vec3 error = color - sampleColor;
    float distance = dot(error, error);
    if (distance < closest) {
        closest = distance;
        vec3 oldBase = before3[2].rgb;
        shift = oldBase + l * halo * (oldAccent - oldBase) + t * (before4[2].rgb - oldBase) - sampleColor;
    }
}

void matchBlends(vec3 color, inout float closest, inout vec3 shift)
{
    float roleDistance = closest;
    matchLumen(color, after0[0].rgb, before0[0].rgb, closest, shift);
    matchLumen(color, after1[0].rgb, before1[0].rgb, closest, shift);
    matchLumen(color, after2[0].rgb, before2[0].rgb, closest, shift);
    if (closest < roleDistance && closest <= 0.000036)
        return;

    for (int i = 0; i < 4; ++i) {
        vec3 base = after3[i].rgb;
        vec3 oldBase = before3[i].rgb;
        matchRamp(color, base, after4[2].rgb, oldBase, before4[2].rgb, closest, shift);
        matchRamp(color, base, after4[3].rgb, oldBase, before4[3].rgb, closest, shift);
        matchRamp(color, base, after0[0].rgb, oldBase, before0[0].rgb, closest, shift);
        matchRamp(color, base, after1[0].rgb, oldBase, before1[0].rgb, closest, shift);
        matchRamp(color, base, after2[0].rgb, oldBase, before2[0].rgb, closest, shift);
        matchRamp(color, after3[0].rgb, after7[i].rgb, before3[0].rgb, before7[i].rgb, closest, shift);
    }
    matchRamp(color, after0[2].rgb, after0[3].rgb, before0[2].rgb, before0[3].rgb, closest, shift);
    matchRamp(color, after1[2].rgb, after1[3].rgb, before1[2].rgb, before1[3].rgb, closest, shift);
    matchRamp(color, after2[2].rgb, after2[3].rgb, before2[2].rgb, before2[3].rgb, closest, shift);
    matchRamp(color, after4[1].rgb, after4[2].rgb, before4[1].rgb, before4[2].rgb, closest, shift);
}

void main()
{
    vec4 pixel = texture(source, qt_TexCoord0);
    if (pixel.a <= 0.004) {
        fragColor = pixel * qt_Opacity;
        return;
    }
    float reveal = crossfade >= 0.0 ? crossfade : texture(revealMask, qt_TexCoord0).a;
    if (reveal >= 0.999) {
        fragColor = pixel * qt_Opacity;
        return;
    }

    // Static pixels can use the exact outgoing render. Reconstruct colors
    // from the live sample when a gauge, glyph, or other detail has moved.
    if (referencesReady > 0.5) {
        vec4 incoming = texture(incomingImage, qt_TexCoord0);
        vec4 delta = abs(pixel - incoming);
        if (max(max(delta.r, delta.g), max(delta.b, delta.a)) <= 2.0 / 255.0) {
            vec4 previous = texture(outgoingImage, qt_TexCoord0);
            fragColor = mix(previous, pixel, reveal) * qt_Opacity;
            return;
        }
    }

    vec3 color = pixel.rgb / pixel.a;
    float closest = 1.0;
    vec3 shift = vec3(0.0);
    matchGroup(color, after0, before0, closest, shift);
    matchGroup(color, after1, before1, closest, shift);
    matchGroup(color, after2, before2, closest, shift);
    matchGroup(color, after3, before3, closest, shift);
    matchGroup(color, after4, before4, closest, shift);
    matchGroup(color, after5, before5, closest, shift);
    matchGroup(color, after6, before6, closest, shift);
    matchGroup(color, after7, before7, closest, shift);
    matchGroup(color, after8, before8, closest, shift);
    if (closest > 0.000036)
        matchBlends(color, closest, shift);

    // Allow for premultiplied alpha and quantization while keeping the effect
    // local to pixels close to the generated palette.
    float tolerance = min(0.05, 0.016 / max(0.25, pixel.a));
    float amount = 1.0 - smoothstep(tolerance * tolerance * 0.16, tolerance * tolerance, closest);
    vec3 previous = clamp(color + shift * amount, 0.0, 1.0);
    fragColor = vec4(mix(previous, color, reveal) * pixel.a, pixel.a) * qt_Opacity;
}
