#version 440

// Vertex shader for the grade pass. The uniform block MUST be layout-
// identical to grade.frag's (see blur.vert note).

layout(location = 0) in highp vec4 qt_Vertex;
layout(location = 1) in highp vec2 qt_MultiTexCoord0;

layout(location = 0) out highp vec2 vUv;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float satMult;
    float hueShift;
    float brightness;
    vec4 overlayColor;
} ubuf;

void main()
{
    vUv = qt_MultiTexCoord0;
    gl_Position = ubuf.qt_Matrix * qt_Vertex;
}
