#version 440

layout(location = 0) in highp vec2 vUv;
layout(location = 0) out highp vec4 fragColor;

layout(binding = 1) uniform highp sampler2D tex;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // saturation multiplier (0.35 = heavy desat, 1.0 = untouched)
    float satMult;
    // hue rotation in radians (slight: max ~0.17)
    float hueShift;
    // brightness multiplier
    float brightness;
    // overlay tint in scheme family
    vec4 overlayColor;
} ubuf;

// BT.601 luma. GLSL mat3 is COLUMN-major: consecutive triplets below are
// COLUMNS. The row-form YIQ matrices are
//   RGB2YIQ = [0.299 0.587 0.114; 0.5959 -0.2746 -0.3213; 0.2115 -0.5227 -0.3112]
//   YIQ2RGB = its inverse
// so each constructor argument group here is a transposed row of those.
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

    // desaturate toward luma
    float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
    rgb = mix(vec3(luma), rgb, ubuf.satMult);

    // hue rotate in YIQ space
    vec3 yiq = RGB2YIQ * rgb;
    float a = ubuf.hueShift;
    float c = cos(a), s = sin(a);
    yiq.yz = mat2(c, s, -s, c) * yiq.yz;
    rgb = YIQ2RGB * yiq;

    // brightness
    rgb *= ubuf.brightness;

    // unifying overlay toward the scheme background family
    rgb = mix(rgb, ubuf.overlayColor.rgb, ubuf.overlayColor.a);

    // dither: break 8-bit banding that strong blur creates on smooth
    // gradients (the "steps in light areas" artifact)
    float d = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233)))
                    * 43758.5453);
    rgb += (d - 0.5) / 255.0;

    fragColor = vec4(clamp(rgb, 0.0, 1.0), 1.0) * ubuf.qt_Opacity;
}
