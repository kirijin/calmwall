#version 440

layout(location = 0) in highp vec2 vUv;
layout(location = 0) out highp vec4 fragColor;

layout(binding = 1) uniform highp sampler2D tex;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // blur direction in UV units, e.g. (texelWidth, 0)
    vec2 direction;
    // sigma in texel units (already resolution-adjusted)
    float sigma;
} ubuf;

const int RADIUS = 8;   // 17 taps

void main()
{
    vec2 step2 = ubuf.direction;
    float sigma2 = 2.0 * ubuf.sigma * ubuf.sigma;

    vec4 acc = vec4(0.0);
    float wsum = 0.0;
    for (int i = -RADIUS; i <= RADIUS; ++i) {
        float x = float(i);
        float w = exp(-(x * x) / sigma2);
        acc += texture(tex, vUv + step2 * x) * w;
        wsum += w;
    }
    fragColor = vec4(acc.rgb / wsum, acc.a / wsum) * ubuf.qt_Opacity;
}
