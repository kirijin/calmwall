#version 440

// Vertex shader for the blur pass. The uniform block MUST be layout-
// identical to blur.frag's — vertex+fragment of one ShaderEffect link
// together, and mismatched block definitions fail to link at runtime
// ("uniform ubuf declared as type buf and type buf").

layout(location = 0) in highp vec4 qt_Vertex;
layout(location = 1) in highp vec2 qt_MultiTexCoord0;

layout(location = 0) out highp vec2 vUv;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 direction;
    float sigma;
} ubuf;

void main()
{
    vUv = qt_MultiTexCoord0;
    gl_Position = ubuf.qt_Matrix * qt_Vertex;
}
