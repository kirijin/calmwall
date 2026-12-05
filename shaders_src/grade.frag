#version 440

layout(location = 0) in highp vec2 vUv;
layout(location = 0) out highp vec4 fragColor;

layout(binding = 1) uniform highp sampler2D tex;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // hue rotation in radians (slight: max ~0.26)
    float hueShift;
    // brightness multiplier (0.7..1.15)
    float brightness;
} ubuf;

// Standard NTSC YIQ. GLSL mat3 is COLUMN-major: consecutive triplets below
// are COLUMNS (i.e. transposed rows of the row-form matrices). The Q row's
// blue coefficient is +0.3112 — a wrong sign here does not annihilate gray
// and injects false chroma (the "saturation boost" bug). Saturation and
// brightness handled by MultiEffect upstream; overlay is a Rectangle.
const mat3 RGB2YIQ = mat3(
    0.299, 0.5959, 0.2115,
    0.587, -0.2746, -0.5227,
    0.114, -0.3213, 0.3112);
const mat3 YIQ2RGB = mat3(
    1.0, 1.0, 1.0,
    0.9563, -0.2721, -1.1070,
    0.6210, -0.6474, 1.7046);

void main()
{
    vec3 rgb = texture(tex, vUv).rgb;

    // hue rotation toward the scheme family
    vec3 yiq = RGB2YIQ * rgb;
    float a = ubuf.hueShift;
    float c = cos(a), s = sin(a);
    yiq.yz = mat2(c, s, -s, c) * yiq.yz;
    rgb = clamp(YIQ2RGB * yiq, 0.0, 1.0);

    // brightness multiplier
    rgb *= ubuf.brightness;

    // dither: break 8-bit banding on smooth gradients
    float d = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233)))
                    * 43758.5453);
    rgb += (d - 0.5) / 255.0;

    fragColor = vec4(clamp(rgb, 0.0, 1.0), 1.0) * ubuf.qt_Opacity;
}
