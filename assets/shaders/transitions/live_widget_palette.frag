#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float crossfade;
    mat4 before0;
    mat4 before1;
    mat4 before2;
    mat4 before3;
    mat4 before4;
    mat4 before5;
    mat4 before6;
    mat4 before7;
    mat4 after0;
    mat4 after1;
    mat4 after2;
    mat4 after3;
    mat4 after4;
    mat4 after5;
    mat4 after6;
    mat4 after7;
};

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D revealMask;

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

void main()
{
    vec4 pixel = texture(source, qt_TexCoord0);
    float reveal = crossfade >= 0.0 ? crossfade : texture(revealMask, qt_TexCoord0).a;
    if (pixel.a <= 0.004 || reveal >= 0.999) {
        fragColor = pixel * qt_Opacity;
        return;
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

    // Allow for premultiplied alpha and quantization while keeping the effect
    // local to pixels close to the generated palette.
    float tolerance = min(0.05, 0.016 / max(0.25, pixel.a));
    float amount = 1.0 - smoothstep(tolerance * tolerance * 0.16, tolerance * tolerance, closest);
    vec3 previous = clamp(color + shift * amount, 0.0, 1.0);
    fragColor = vec4(mix(previous, color, reveal) * pixel.a, pixel.a) * qt_Opacity;
}
