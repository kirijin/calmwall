#version 440

// Vertex shader for the grade (hue) pass. The uniform block MUST be
// layout-identical to grade.frag's.

layout(location = 0) in highp vec4 qt_Vertex;
layout(location = 1) in highp vec2 qt_MultiTexCoord0;

layout(location = 0) out highp vec2 vUv;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float hueShift;
    float brightness;
} ubuf;

void main()
{
    vUv = qt_MultiTexCoord0;
    gl_Position = ubuf.qt_Matrix * qt_Vertex;
}
