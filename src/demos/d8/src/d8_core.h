// D8 Complex Showcase — Shared core code
// Constants, data structures, shader source, 3D math, scene construction, Metal resource factories and pipeline creation, rendering context
#pragma once

#include <Foundation/Foundation.hpp>
#include <Metal/Metal.hpp>
#include <metal_irconverter_runtime/metal_irconverter_runtime.h>

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <random>
#include <sstream>
#include <string>
#include <vector>

namespace d8
{

// ═══════════════════════════════════════════════════════════════════════
// Constants
// ═══════════════════════════════════════════════════════════════════════
inline constexpr std::uint32_t kWidth = 960;
inline constexpr std::uint32_t kHeight = 720;
inline constexpr std::uint32_t kShadowSize = 1024;
inline constexpr std::uint32_t kBloomWidth = 480;
inline constexpr std::uint32_t kBloomHeight = 360;
inline constexpr std::uint32_t kParticleCount = 4096;
inline constexpr std::uint32_t kThreadgroupSize = 64;
inline constexpr std::uint32_t kSampleFrames = 180;
inline constexpr float kDeltaTime = 1.0f / 60.0f;
inline constexpr std::uint32_t kSphereSlices = 48;
inline constexpr std::uint32_t kSphereStacks = 24;
inline constexpr const char* kComputeMetallibPath = "build/d8_particle_update.metallib";

// ═══════════════════════════════════════════════════════════════════════
// Basic data structures
// ═══════════════════════════════════════════════════════════════════════
struct Pixel
{
    std::uint8_t b;
    std::uint8_t g;
    std::uint8_t r;
    std::uint8_t a;
};

struct Float3
{
    float x;
    float y;
    float z;
};

struct alignas(16) Mat4
{
    float m[16] = {};
};

struct Vertex
{
    float position[3];
    float normal[3];
};

// PBR scene uniforms (matching the MSL float4x4 + packed_float3 layout)
struct alignas(16) SceneUniforms
{
    float viewProj[16];          // offset  0: float4x4
    float lightViewProj[16];     // offset 64: float4x4
    float lightDir[3];           // offset 128: packed_float3
    float exposure;              // offset 140
    float cameraPos[3];          // offset 144: packed_float3
    float bloomStrength;         // offset 156
    float sunDir[3];             // offset 160: packed_float3
    float skyIntensity;          // offset 172
    float time;                  // offset 176
    float pad[3];                // offset 180 → 192 bytes total
};

static_assert(sizeof(SceneUniforms) == 192, "SceneUniforms must be 192 bytes");

// Per-object uniforms (matching the MSL float4x4 + float4 layout)
struct alignas(16) ObjectUniforms
{
    float modelMatrix[16];
    float modelViewProj[16];
    float lightMvp[16];
    float normalMatrix[16];
    float baseColor[4];
    float roughness;
    float metallic;
    float specular;
    float pad;
};

static_assert(sizeof(ObjectUniforms) == 288, "ObjectUniforms must be 288 bytes");

// ═══════════════════════════════════════════════════════════════════════
// Particle system structures
// ═══════════════════════════════════════════════════════════════════════
struct alignas(16) Particle
{
    float position[2];
    float velocity[2];
    float color[4];
    float size;
    float age;
    float lifetime;
    float phase;
};

static_assert(sizeof(Particle) == 48, "Particle must be 48 bytes");

struct alignas(16) DrawArgs
{
    std::uint32_t vertexCount;
    std::uint32_t instanceCount;
    std::uint32_t vertexStart;
    std::uint32_t baseInstance;
};

static_assert(sizeof(DrawArgs) == 16, "DrawArgs must be 16 bytes");

struct alignas(16) SimParams
{
    std::uint32_t particleCount;
    float deltaTime;
    float time;
    float aspect;
    std::uint32_t frameIndex;
    float speedScale;
    float drag;
    float verticalLimit;
};

static_assert(sizeof(SimParams) == 32, "SimParams must be 32 bytes");

struct alignas(16) ParticleRenderParams
{
    float aspect;
    float time;
    float intensity;
    float pad;
};

static_assert(sizeof(ParticleRenderParams) == 16, "ParticleRenderParams must be 16 bytes");

struct PerfStats
{
    double avgFps;
    double avgFrameMs;
    double sampleSeconds;
    std::uint32_t minInstanceCount;
    std::uint32_t maxInstanceCount;
    std::uint32_t finalInstanceCount;
};

// ═══════════════════════════════════════════════════════════════════════
// Scene item definitions
// ═══════════════════════════════════════════════════════════════════════
struct SceneItem
{
    Float3 translation;
    Float3 baseColor;
    float roughness;
    float metallic;
    const char* label;     // Material label (for HUD)
};

// 7 PBR spheres arranged in an arc, each with a different material
inline constexpr SceneItem kSceneItems[] = {
    // Position X/Y/Z         Color(RGB)          Roughness  Metallic  Label
    {{-1.80f, -0.30f,  0.60f}, {0.94f, 0.78f, 0.22f}, 0.15f, 1.00f, "A Gold"},         // Gold
    {{-1.20f,  0.10f, -0.20f}, {0.90f, 0.90f, 0.92f}, 0.05f, 1.00f, "B Chrome"},       // Chrome
    {{-0.50f, -0.10f,  0.90f}, {0.88f, 0.45f, 0.22f}, 0.25f, 1.00f, "C Copper"},       // Copper
    {{ 0.10f,  0.20f, -0.60f}, {0.82f, 0.18f, 0.28f}, 0.40f, 0.00f, "D Plastic"},      // Plastic
    {{ 0.70f, -0.05f,  0.40f}, {0.95f, 0.93f, 0.88f}, 0.60f, 0.00f, "E Ceramic"},      // Ceramic
    {{ 1.30f,  0.15f, -0.35f}, {0.38f, 0.58f, 0.88f}, 0.20f, 0.95f, "F Blue Metal"},   // Blue Metal
    {{ 1.80f,  0.35f,  0.55f}, {0.30f, 0.86f, 0.42f}, 0.12f, 0.70f, "G Green Metal"},  // Green Metal
};

// HUD panel data structure
struct HudRect
{
    float x;
    float y;
    float w;
    float h;
    float color[3];
    float alpha;
};

// HUD elements (translucent panel + label bars, with per-rectangle colors)
inline constexpr HudRect kHudElements[] = {
    // Top panel
    {0.015f, 0.015f, 0.32f, 0.10f, {0.06f, 0.10f, 0.22f}, 0.80f},
    // Material label background colors
    {0.015f, 0.85f, 0.52f, 0.12f, {0.04f, 0.06f, 0.14f}, 0.75f},
};

// ═══════════════════════════════════════════════════════════════════════
// Vertex data generation
// ═══════════════════════════════════════════════════════════════════════

// Procedurally generate UV sphere vertices (positions + normals) as a triangle list
inline std::vector<Vertex> BuildSphereVertices()
{
    std::vector<Vertex> vertices;
    vertices.reserve(kSphereSlices * kSphereStacks * 6);

    for (std::uint32_t stack = 0; stack < kSphereStacks; ++stack)
    {
        const float phi1 = static_cast<float>(stack) / static_cast<float>(kSphereStacks) * 3.14159265f;
        const float phi2 = static_cast<float>(stack + 1) / static_cast<float>(kSphereStacks) * 3.14159265f;
        const float sinPhi1 = std::sin(phi1);
        const float cosPhi1 = std::cos(phi1);
        const float sinPhi2 = std::sin(phi2);
        const float cosPhi2 = std::cos(phi2);

        for (std::uint32_t slice = 0; slice < kSphereSlices; ++slice)
        {
            const float theta1 = static_cast<float>(slice) / static_cast<float>(kSphereSlices) * 2.0f * 3.14159265f;
            const float theta2 = static_cast<float>(slice + 1) / static_cast<float>(kSphereSlices) * 2.0f * 3.14159265f;
            const float sinTheta1 = std::sin(theta1);
            const float cosTheta1 = std::cos(theta1);
            const float sinTheta2 = std::sin(theta2);
            const float cosTheta2 = std::cos(theta2);

            // Four vertices
            const Float3 v1 = {sinPhi1 * cosTheta1, cosPhi1, sinPhi1 * sinTheta1};
            const Float3 v2 = {sinPhi1 * cosTheta2, cosPhi1, sinPhi1 * sinTheta2};
            const Float3 v3 = {sinPhi2 * cosTheta2, cosPhi2, sinPhi2 * sinTheta2};
            const Float3 v4 = {sinPhi2 * cosTheta1, cosPhi2, sinPhi2 * sinTheta1};

            // Two triangles (degenerate triangles at the poles collapse to a single point, as expected)
            vertices.push_back({{v1.x, v1.y, v1.z}, {v1.x, v1.y, v1.z}});
            vertices.push_back({{v2.x, v2.y, v2.z}, {v2.x, v2.y, v2.z}});
            vertices.push_back({{v3.x, v3.y, v3.z}, {v3.x, v3.y, v3.z}});

            vertices.push_back({{v1.x, v1.y, v1.z}, {v1.x, v1.y, v1.z}});
            vertices.push_back({{v3.x, v3.y, v3.z}, {v3.x, v3.y, v3.z}});
            vertices.push_back({{v4.x, v4.y, v4.z}, {v4.x, v4.y, v4.z}});
        }
    }
    return vertices;
}

// Ground plane
inline std::vector<Vertex> BuildPlaneVertices()
{
    return {
        {{-8.0f, -1.20f, -8.0f}, {0.0f, 1.0f, 0.0f}},
        {{ 8.0f, -1.20f, -8.0f}, {0.0f, 1.0f, 0.0f}},
        {{ 8.0f, -1.20f,  8.0f}, {0.0f, 1.0f, 0.0f}},
        {{-8.0f, -1.20f, -8.0f}, {0.0f, 1.0f, 0.0f}},
        {{ 8.0f, -1.20f,  8.0f}, {0.0f, 1.0f, 0.0f}},
        {{-8.0f, -1.20f,  8.0f}, {0.0f, 1.0f, 0.0f}},
    };
}

// HUD vertices (position + color, interleaved layout)
inline std::vector<float> BuildHudPositions()
{
    std::vector<float> verts;
    for (const auto& rect : kHudElements)
    {
        const float x0 = rect.x * 2.0f - 1.0f;
        const float y0 = 1.0f - rect.y * 2.0f;
        const float x1 = (rect.x + rect.w) * 2.0f - 1.0f;
        const float y1 = 1.0f - (rect.y + rect.h) * 2.0f;

        // 6 floats per vertex: position.xy + color.rgba
        float v[72] = {
            x0, y0, rect.color[0], rect.color[1], rect.color[2], rect.alpha,
            x1, y0, rect.color[0], rect.color[1], rect.color[2], rect.alpha,
            x1, y1, rect.color[0], rect.color[1], rect.color[2], rect.alpha,
            x0, y0, rect.color[0], rect.color[1], rect.color[2], rect.alpha,
            x1, y1, rect.color[0], rect.color[1], rect.color[2], rect.alpha,
            x0, y1, rect.color[0], rect.color[1], rect.color[2], rect.alpha,
        };
        verts.insert(verts.end(), std::begin(v), std::end(v));
    }
    return verts;
}

// ═══════════════════════════════════════════════════════════════════════
// MSL shader source (all embedded)
// ═══════════════════════════════════════════════════════════════════════
inline const char* kSceneShaderSource = R"(
#include <metal_stdlib>
using namespace metal;

// ── Structures (matching CPU-side layout) ──
struct SceneUniforms
{
    float4x4 viewProj;
    float4x4 lightViewProj;
    packed_float3 lightDir;
    float exposure;
    packed_float3 cameraPos;
    float bloomStrength;
    packed_float3 sunDir;
    float skyIntensity;
    float time;
    float3 pad;
};

struct ObjectUniforms
{
    float4x4 modelMatrix;
    float4x4 modelViewProj;
    float4x4 lightMvp;
    float4x4 normalMatrix;
    float4 baseColor;
    float roughness;
    float metallic;
    float specular;
    float pad;
};

struct VertexIn
{
    float3 position [[attribute(0)]];
    float3 normal [[attribute(1)]];
};

struct ShadowOut
{
    float4 position [[position]];
};

struct SceneOut
{
    float4 position [[position]];
    float3 worldPos;
    float3 worldNormal;
    float4 shadowPos;
};

struct QuadOut
{
    float4 position [[position]];
    float2 uv;
};

// ── Shadow Pass ──
vertex ShadowOut shadowVertex(VertexIn in [[stage_in]],
                              constant ObjectUniforms& object [[buffer(1)]])
{
    ShadowOut out;
    out.position = object.lightMvp * float4(in.position, 1.0);
    return out;
}

// ── Scene Pass ──
vertex SceneOut sceneVertex(VertexIn in [[stage_in]],
                            constant ObjectUniforms& object [[buffer(1)]])
{
    SceneOut out;
    float4 worldPos4 = object.modelMatrix * float4(in.position, 1.0);
    out.position = object.modelViewProj * float4(in.position, 1.0);
    out.worldPos = worldPos4.xyz;
    out.worldNormal = normalize((object.normalMatrix * float4(in.normal, 0.0)).xyz);
    out.shadowPos = object.lightMvp * float4(in.position, 1.0);
    return out;
}

// PBR: GGX distribution function
float GGX_D(float NdotH, float roughness)
{
    float a = roughness * roughness;
    float a2 = a * a;
    float denom = NdotH * NdotH * (a2 - 1.0) + 1.0;
    return a2 / (3.14159265 * denom * denom + 0.00001);
}

// PBR: Smith geometry function (height-correlated, corrected factor of 2 in the denominator)
float Smith_G(float NdotV, float NdotL, float roughness)
{
    float a = roughness * roughness;
    return 1.0 / max(2.0 * NdotL * sqrt(NdotV * NdotV * (1.0 - a) + a)
                   + 2.0 * NdotV * sqrt(NdotL * NdotL * (1.0 - a) + a), 0.00001);
}

// PBR: Schlick Fresnel (f0: dielectric reflectance ≈ 0.04, metals use baseColor)
float3 Schlick_F(float3 f0, float VdotH)
{
    return f0 + (1.0 - f0) * pow(clamp(1.0 - VdotH, 0.0, 1.0), 5.0);
}

fragment float4 sceneFragment(SceneOut in [[stage_in]],
                              constant ObjectUniforms& object [[buffer(0)]],
                              constant SceneUniforms& scene [[buffer(1)]],
                              depth2d<float> shadowTexture [[texture(0)]])
{
    float3 N = normalize(in.worldNormal);
    float3 L = normalize(-scene.lightDir);
    float3 V = normalize(scene.cameraPos - in.worldPos);
    float3 H = normalize(L + V);

    float NdotL = max(dot(N, L), 0.0);
    float NdotV = max(dot(N, V), 0.0);
    float NdotH = max(dot(N, H), 0.0);
    float VdotH = max(dot(V, H), 0.0);

    // ── PBR parameters ──
    float roughness = clamp(object.roughness, 0.04, 1.0);
    float metallic = clamp(object.metallic, 0.0, 1.0);
    float3 albedo = object.baseColor.rgb;

    // Metals use baseColor as F0, dielectrics use 0.04
    float3 f0 = mix(float3(0.04), albedo, metallic);

    // ── Cook-Torrance BRDF ──
    float D = GGX_D(NdotH, roughness);
    float G = Smith_G(NdotV, NdotL, roughness);
    float3 F = Schlick_F(f0, VdotH);

    float3 specular = (D * G * F) / max(4.0 * NdotV * NdotL, 0.0001);

    // Disney-style diffuse reflection (more pronounced for dielectrics)
    float3 kD = (1.0 - F) * (1.0 - metallic);
    float3 diffuse = kD * albedo / 3.14159265;

    // ── Shadow sampling ──
    float3 shadowCoord = in.shadowPos.xyz / in.shadowPos.w;
    float2 shadowUv = shadowCoord.xy * 0.5 + 0.5;
    shadowUv.y = 1.0 - shadowUv.y;
    float shadow = 1.0;
    if (in.shadowPos.w > 0.0 &&
        shadowUv.x >= 0.0 && shadowUv.x <= 1.0 &&
        shadowUv.y >= 0.0 && shadowUv.y <= 1.0 &&
        shadowCoord.z >= 0.0 && shadowCoord.z <= 1.0)
    {
        constexpr sampler compareSampler(coord::normalized, filter::linear,
                                         address::clamp_to_edge, compare_func::less_equal);
        shadow = shadowTexture.sample_compare(compareSampler, shadowUv, shadowCoord.z - 0.0020);
    }

    // ── Direct lighting ──
    float3 directLight = (diffuse + specular) * NdotL * shadow * 3.0;

    // ── Ambient lighting ──
    float3 ambient = albedo * mix(0.03, 0.06, metallic) * scene.skyIntensity;
    float3 rim = pow(1.0 - NdotV, 4.0) * f0 * 0.25 * scene.skyIntensity;

    float3 color = ambient + directLight + rim;
    return float4(color, 1.0);
}

// ── Skybox (procedural, ray-marched) ──
fragment float4 skyFragment(SceneOut in [[stage_in]],
                            constant SceneUniforms& scene [[buffer(1)]])
{
    float3 rayDir = normalize(in.worldPos - scene.cameraPos);

    // Sky gradient: darker at the top, lighter at the bottom
    float height = clamp(rayDir.y * 0.5 + 0.5, 0.0, 1.0);
    float3 skyTop = float3(0.08, 0.12, 0.32);
    float3 skyHorizon = float3(0.62, 0.74, 0.92);
    float3 skyBottom = float3(0.35, 0.45, 0.55);
    float3 skyColor = mix(skyHorizon, skyTop, smoothstep(0.12, 0.40, height));
    skyColor = mix(skyBottom, skyColor, smoothstep(0.0, 0.08, height));

    // Sun halo
    float sunDot = max(dot(rayDir, normalize(-scene.sunDir)), 0.0);
    float sunDisc = smoothstep(0.9997, 0.99996, sunDot);
    float sunGlow = pow(sunDot, 480.0) * 0.35;
    float sunHalo = pow(sunDot, 32.0) * 0.08;

    float3 sunColor = float3(1.0, 0.95, 0.75) * (sunDisc + sunGlow + sunHalo);

    return float4(skyColor + sunColor, 1.0);
}

// ── Fullscreen Quad Vertex ──
vertex QuadOut quadVertex(uint vertexId [[vertex_id]])
{
    float2 positions[3] = {
        float2(-1.0, -1.0),
        float2( 3.0, -1.0),
        float2(-1.0,  3.0),
    };
    QuadOut out;
    out.position = float4(positions[vertexId], 0.0, 1.0);
    out.uv = positions[vertexId] * 0.5 + 0.5;
    return out;
}

// ── Post-processing: highlight extraction (Bloom) ──
fragment float4 brightExtractFragment(QuadOut in [[stage_in]],
                                      texture2d<float> hdrTexture [[texture(0)]],
                                      sampler linearSampler [[sampler(0)]])
{
    float3 color = hdrTexture.sample(linearSampler, in.uv).rgb;
    float luminance = dot(color, float3(0.2126, 0.7152, 0.0722));
    float intensity = smoothstep(1.0, 2.5, luminance);
    return float4(color * intensity, 1.0);
}

// ── Post-processing: horizontal blur ──
fragment float4 blurHorizontalFragment(QuadOut in [[stage_in]],
                                       texture2d<float> inputTexture [[texture(0)]],
                                       sampler linearSampler [[sampler(0)]])
{
    float2 texel = 1.0 / float2(inputTexture.get_width(), inputTexture.get_height());
    float3 color = inputTexture.sample(linearSampler, in.uv).rgb * 0.2941176;
    color += inputTexture.sample(linearSampler, in.uv + float2(texel.x * 1.5, 0.0)).rgb * 0.2352941;
    color += inputTexture.sample(linearSampler, in.uv - float2(texel.x * 1.5, 0.0)).rgb * 0.2352941;
    color += inputTexture.sample(linearSampler, in.uv + float2(texel.x * 3.5, 0.0)).rgb * 0.1176470;
    color += inputTexture.sample(linearSampler, in.uv - float2(texel.x * 3.5, 0.0)).rgb * 0.1176470;
    return float4(color, 1.0);
}

// ── Post-processing: vertical blur ──
fragment float4 blurVerticalFragment(QuadOut in [[stage_in]],
                                     texture2d<float> inputTexture [[texture(0)]],
                                     sampler linearSampler [[sampler(0)]])
{
    float2 texel = 1.0 / float2(inputTexture.get_width(), inputTexture.get_height());
    float3 color = inputTexture.sample(linearSampler, in.uv).rgb * 0.2941176;
    color += inputTexture.sample(linearSampler, in.uv + float2(0.0, texel.y * 1.5)).rgb * 0.2352941;
    color += inputTexture.sample(linearSampler, in.uv - float2(0.0, texel.y * 1.5)).rgb * 0.2352941;
    color += inputTexture.sample(linearSampler, in.uv + float2(0.0, texel.y * 3.5)).rgb * 0.1176470;
    color += inputTexture.sample(linearSampler, in.uv - float2(0.0, texel.y * 3.5)).rgb * 0.1176470;
    return float4(color, 1.0);
}

// ── Post-processing: Tone Mapping + Bloom compositing ──
fragment float4 compositeFragment(QuadOut in [[stage_in]],
                                  constant SceneUniforms& scene [[buffer(0)]],
                                  texture2d<float> hdrTexture [[texture(0)]],
                                  texture2d<float> bloomTexture [[texture(1)]],
                                  sampler linearSampler [[sampler(0)]])
{
    float3 hdr = hdrTexture.sample(linearSampler, in.uv).rgb;
    float3 bloom = bloomTexture.sample(linearSampler, in.uv).rgb * scene.bloomStrength;
    float3 color = hdr * scene.exposure + bloom;
    // Reinhard tone mapping
    float3 mapped = color / (color + 1.0);
    // Gamma correction
    mapped = pow(mapped, float3(1.0 / 2.2));
    return float4(mapped, 1.0);
}
)";

// ── Particle rendering shaders (embedded MSL) ──
inline const char* kParticleShaderSource = R"(
#include <metal_stdlib>
using namespace metal;

struct Particle
{
    float2 position;
    float2 velocity;
    float4 color;
    float size;
    float age;
    float lifetime;
    float phase;
};

struct ParticleRenderParams
{
    float aspect;
    float time;
    float intensity;
    float pad;
};

struct ParticleVertexOut
{
    float4 position [[position]];
    float4 color;
    float2 localUv;
};

vertex ParticleVertexOut particleVertex(uint vertexId [[vertex_id]],
                                        uint instanceId [[instance_id]],
                                        const device Particle* particles [[buffer(0)]],
                                        constant ParticleRenderParams& params [[buffer(1)]])
{
    float2 quad[6] = {
        float2(-1.0, -1.0),
        float2( 1.0, -1.0),
        float2( 1.0,  1.0),
        float2(-1.0, -1.0),
        float2( 1.0,  1.0),
        float2(-1.0,  1.0),
    };

    Particle particle = particles[instanceId];
    float life = clamp(1.0 - particle.age / max(particle.lifetime, 0.001), 0.0, 1.0);
    float pulse = 0.65 + 0.35 * sin(params.time * 3.1 + particle.phase * 2.0);
    float size = particle.size * mix(0.75, 1.35, life) * pulse * params.intensity;

    ParticleVertexOut out;
    out.localUv = quad[vertexId];
    float2 offset = quad[vertexId] * float2(size / params.aspect, size);
    out.position = float4(particle.position + offset, 0.0, 1.0);
    out.color = float4(particle.color.rgb * (0.30 + 0.70 * life) * (0.65 + 0.35 * pulse), life);
    return out;
}

fragment float4 particleFragment(ParticleVertexOut in [[stage_in]])
{
    float radius = length(in.localUv);
    float glow = smoothstep(1.0, 0.0, radius);
    float core = smoothstep(0.40, 0.0, radius);
    float alpha = glow * in.color.a;
    float3 color = in.color.rgb * (0.35 + core * 1.25 + glow * 0.40);
    return float4(color * alpha, alpha);
}
)";

// ── HUD overlay shaders (simplified: position only + fixed translucent color) ──
inline const char* kHudShaderSource = R"(
#include <metal_stdlib>
using namespace metal;

struct HudVertexIn
{
    float2 position [[attribute(0)]];
    float4 color [[attribute(1)]];
};

struct HudVertexOut
{
    float4 position [[position]];
    float4 color;
};

vertex HudVertexOut hudVertex(uint vertexId [[vertex_id]],
                              const device HudVertexIn* vertices [[buffer(0)]])
{
    HudVertexOut out;
    float2 pos = vertices[vertexId].position;
    out.position = float4(pos, 0.0, 1.0);
    out.color = vertices[vertexId].color;
    return out;
}

fragment float4 hudFragment(HudVertexOut in [[stage_in]])
{
    return in.color;
}
)";

// ═══════════════════════════════════════════════════════════════════════
// 3D math utility functions
// ═══════════════════════════════════════════════════════════════════════
inline Float3 Add(const Float3& a, const Float3& b)
{
    return {a.x + b.x, a.y + b.y, a.z + b.z};
}

inline Float3 Sub(const Float3& a, const Float3& b)
{
    return {a.x - b.x, a.y - b.y, a.z - b.z};
}

inline Float3 Scale(const Float3& value, float amount)
{
    return {value.x * amount, value.y * amount, value.z * amount};
}

inline float Dot(const Float3& a, const Float3& b)
{
    return a.x * b.x + a.y * b.y + a.z * b.z;
}

inline Float3 Cross(const Float3& a, const Float3& b)
{
    return {
        a.y * b.z - a.z * b.y,
        a.z * b.x - a.x * b.z,
        a.x * b.y - a.y * b.x,
    };
}

inline Float3 Normalize(const Float3& value)
{
    const float length = std::sqrt(std::max(Dot(value, value), 1.0e-8f));
    return {value.x / length, value.y / length, value.z / length};
}

inline Mat4 Mat4Identity()
{
    Mat4 result;
    result.m[0] = 1.0f;
    result.m[5] = 1.0f;
    result.m[10] = 1.0f;
    result.m[15] = 1.0f;
    return result;
}

inline Mat4 Mat4Mul(const Mat4& a, const Mat4& b)
{
    Mat4 result;
    for (int col = 0; col < 4; ++col)
    {
        for (int row = 0; row < 4; ++row)
        {
            float sum = 0.0f;
            for (int index = 0; index < 4; ++index)
            {
                sum += a.m[index * 4 + row] * b.m[col * 4 + index];
            }
            result.m[col * 4 + row] = sum;
        }
    }
    return result;
}

inline Mat4 Mat4Translate(float x, float y, float z)
{
    Mat4 result = Mat4Identity();
    result.m[12] = x;
    result.m[13] = y;
    result.m[14] = z;
    return result;
}

inline Mat4 Mat4Scale(float x, float y, float z)
{
    Mat4 result = {};
    result.m[0] = x;
    result.m[5] = y;
    result.m[10] = z;
    return result;
}

inline Mat4 Mat4Perspective(float fovY, float aspect, float nearZ, float farZ)
{
    const float tanHalf = std::tan(fovY * 0.5f);
    Mat4 result = {};
    result.m[0] = 1.0f / (aspect * tanHalf);
    result.m[5] = 1.0f / tanHalf;
    result.m[10] = farZ / (nearZ - farZ);
    result.m[11] = -1.0f;
    result.m[14] = (nearZ * farZ) / (nearZ - farZ);
    return result;
}

inline Mat4 Mat4Orthographic(float left, float right, float bottom, float top, float nearZ, float farZ)
{
    Mat4 result = Mat4Identity();
    result.m[0] = 2.0f / (right - left);
    result.m[5] = 2.0f / (top - bottom);
    result.m[10] = 1.0f / (nearZ - farZ);
    result.m[12] = (left + right) / (left - right);
    result.m[13] = (top + bottom) / (bottom - top);
    result.m[14] = nearZ / (nearZ - farZ);
    return result;
}

inline Mat4 Mat4LookAt(Float3 eye, Float3 target, Float3 up)
{
    const Float3 forward = Normalize(Sub(target, eye));
    const Float3 side = Normalize(Cross(forward, up));
    const Float3 trueUp = Cross(side, forward);

    Mat4 result = Mat4Identity();
    result.m[0] = side.x;
    result.m[4] = side.y;
    result.m[8] = side.z;
    result.m[12] = -Dot(side, eye);
    result.m[1] = trueUp.x;
    result.m[5] = trueUp.y;
    result.m[9] = trueUp.z;
    result.m[13] = -Dot(trueUp, eye);
    result.m[2] = -forward.x;
    result.m[6] = -forward.y;
    result.m[10] = -forward.z;
    result.m[14] = Dot(forward, eye);
    return result;
}

inline Mat4 Mat4Transpose(const Mat4& src)
{
    Mat4 result;
    for (int col = 0; col < 4; ++col)
    {
        for (int row = 0; row < 4; ++row)
        {
            result.m[col * 4 + row] = src.m[row * 4 + col];
        }
    }
    return result;
}

inline Mat4 Mat4Inverse(const Mat4& src)
{
    // Use the transpose to invert orthogonal matrices only (model-view normal matrix)
    return Mat4Transpose(src);
}

// ═══════════════════════════════════════════════════════════════════════
// Scene construction functions
// ═══════════════════════════════════════════════════════════════════════

// Free camera (orbit controls)
struct CameraParams
{
    float distance;     // Distance to target
    float azimuth;      // Horizontal angle
    float elevation;    // Elevation angle
    Float3 target;      // Look-at point
};

inline CameraParams BuildCameraParams(float time)
{
    // Slow automatic rotation + vertical oscillation
    CameraParams params;
    params.azimuth = time * 0.22f;
    params.elevation = 0.32f + 0.08f * std::sin(time * 0.15f);
    params.distance = 5.8f + 0.6f * std::sin(time * 0.10f);
    params.target = {0.05f, -0.15f, 0.10f};
    return params;
}

inline Float3 CameraEyePosition(const CameraParams& params)
{
    const float cosEl = std::cos(params.elevation);
    return {
        params.target.x + std::cos(params.azimuth) * cosEl * params.distance,
        params.target.y + std::sin(params.elevation) * params.distance,
        params.target.z + std::sin(params.azimuth) * cosEl * params.distance,
    };
}

inline Mat4 BuildModelMatrix(const SceneItem& item)
{
    return Mat4Mul(
        Mat4Translate(item.translation.x, item.translation.y, item.translation.z),
        Mat4Scale(0.55f, 0.55f, 0.55f));
}

inline SceneUniforms BuildSceneUniforms(float time)
{
    const CameraParams camera = BuildCameraParams(time);
    const Float3 eye = CameraEyePosition(camera);
    const float aspect = static_cast<float>(kWidth) / static_cast<float>(kHeight);

    const Mat4 view = Mat4LookAt(eye, camera.target, {0.0f, 1.0f, 0.0f});
    const Mat4 proj = Mat4Perspective(3.14159f * 0.22f, aspect, 0.1f, 40.0f);

    // Directional light (shines from the upper right to cast visible shadows)
    const Float3 lightDir = Normalize({-0.55f, -0.78f, -0.30f});
    const Float3 lightEye = Add(camera.target, Scale(lightDir, -10.0f));
    const Mat4 lightView = Mat4LookAt(lightEye, camera.target, {0.0f, 1.0f, 0.0f});
    const Mat4 lightProj = Mat4Orthographic(-8.0f, 8.0f, -8.0f, 8.0f, 0.1f, 24.0f);

    SceneUniforms uniforms = {};
    const Mat4 viewProj = Mat4Mul(proj, view);
    const Mat4 lightViewProj = Mat4Mul(lightProj, lightView);
    std::memcpy(uniforms.viewProj, viewProj.m, sizeof(viewProj.m));
    std::memcpy(uniforms.lightViewProj, lightViewProj.m, sizeof(lightViewProj.m));
    uniforms.lightDir[0] = lightDir.x;
    uniforms.lightDir[1] = lightDir.y;
    uniforms.lightDir[2] = lightDir.z;
    uniforms.exposure = 1.05f;
    uniforms.cameraPos[0] = eye.x;
    uniforms.cameraPos[1] = eye.y;
    uniforms.cameraPos[2] = eye.z;
    uniforms.bloomStrength = 0.55f;
    uniforms.sunDir[0] = -lightDir.x;
    uniforms.sunDir[1] = -lightDir.y;
    uniforms.sunDir[2] = -lightDir.z;
    uniforms.skyIntensity = 0.55f;
    uniforms.time = time;
    return uniforms;
}

inline ObjectUniforms BuildObjectUniforms(const SceneItem& item, const SceneUniforms& scene)
{
    ObjectUniforms uniforms = {};
    const Mat4 model = BuildModelMatrix(item);

    Mat4 viewProj = {};
    Mat4 lightViewProj = {};
    std::memcpy(viewProj.m, scene.viewProj, sizeof(viewProj.m));
    std::memcpy(lightViewProj.m, scene.lightViewProj, sizeof(lightViewProj.m));

    const Mat4 mvp = Mat4Mul(viewProj, model);
    const Mat4 lightMvp = Mat4Mul(lightViewProj, model);

    std::memcpy(uniforms.modelMatrix, model.m, sizeof(model.m));
    std::memcpy(uniforms.modelViewProj, mvp.m, sizeof(mvp.m));
    std::memcpy(uniforms.lightMvp, lightMvp.m, sizeof(lightMvp.m));

    // Normal matrix = upper-left 3x3 of (M^-1)^T
    const Mat4 modelInv = Mat4Inverse(model);
    Mat4 normalMat = Mat4Transpose(modelInv);
    std::memcpy(uniforms.normalMatrix, normalMat.m, sizeof(normalMat.m));

    uniforms.baseColor[0] = item.baseColor.x;
    uniforms.baseColor[1] = item.baseColor.y;
    uniforms.baseColor[2] = item.baseColor.z;
    uniforms.baseColor[3] = 1.0f;
    uniforms.roughness = item.roughness;
    uniforms.metallic = item.metallic;
    uniforms.specular = 0.5f;
    uniforms.pad = 0.0f;
    return uniforms;
}

// ═══════════════════════════════════════════════════════════════════════
// Metal resource factory functions
// ═══════════════════════════════════════════════════════════════════════
inline std::string ErrorToString(NS::Error* error)
{
    if (error == nullptr)
    {
        return "Unknown error";
    }
    NS::String* description = error->localizedDescription();
    return description != nullptr ? description->utf8String() : "Unknown error";
}

inline MTL::Buffer* MakeSharedBuffer(MTL::Device* device, const void* bytes, std::size_t size)
{
    return device->newBuffer(bytes, static_cast<NS::UInteger>(size), MTL::ResourceStorageModeShared);
}

// Create an uninitialized shared buffer (preallocate and update contents later via memcpy)
inline MTL::Buffer* MakeSharedBuffer(MTL::Device* device, std::size_t size)
{
    MTL::Buffer* buffer = device->newBuffer(static_cast<NS::UInteger>(size), MTL::ResourceStorageModeShared);
    if (buffer != nullptr)
    {
        std::memset(buffer->contents(), 0, size);
    }
    return buffer;
}

inline MTL::Texture* MakeColorTexture(MTL::Device* device,
                               MTL::PixelFormat pixelFormat,
                               std::uint32_t width,
                               std::uint32_t height,
                               MTL::TextureUsage usage,
                               MTL::StorageMode storageMode)
{
    MTL::TextureDescriptor* descriptor =
        MTL::TextureDescriptor::texture2DDescriptor(pixelFormat, width, height, false);
    descriptor->setUsage(usage);
    descriptor->setStorageMode(storageMode);
    return device->newTexture(descriptor);
}

inline MTL::Texture* MakeDepthTexture(MTL::Device* device,
                               std::uint32_t width,
                               std::uint32_t height,
                               MTL::TextureUsage usage)
{
    MTL::TextureDescriptor* descriptor = MTL::TextureDescriptor::alloc()->init();
    descriptor->setTextureType(MTL::TextureType2D);
    descriptor->setPixelFormat(MTL::PixelFormatDepth32Float);
    descriptor->setWidth(width);
    descriptor->setHeight(height);
    descriptor->setDepth(1);
    descriptor->setMipmapLevelCount(1);
    descriptor->setSampleCount(1);
    descriptor->setUsage(usage);
    descriptor->setStorageMode(MTL::StorageModePrivate);
    return device->newTexture(descriptor);
}

inline MTL::Library* LoadMetallib(MTL::Device* device, const char* path)
{
    NS::Error* error = nullptr;
    NS::String* libraryPath = NS::String::string(path, NS::UTF8StringEncoding);
    MTL::Library* library = device->newLibrary(libraryPath, &error);
    if (library == nullptr)
    {
        std::cerr << "Failed to load metallib " << path << ": " << ErrorToString(error) << "\n";
    }
    return library;
}

inline MTL::VertexDescriptor* CreateVertexDescriptor()
{
    MTL::VertexDescriptor* desc = MTL::VertexDescriptor::alloc()->init();
    desc->attributes()->object(0)->setFormat(MTL::VertexFormatFloat3);
    desc->attributes()->object(0)->setOffset(0);
    desc->attributes()->object(0)->setBufferIndex(0);
    desc->attributes()->object(1)->setFormat(MTL::VertexFormatFloat3);
    desc->attributes()->object(1)->setOffset(sizeof(float) * 3);
    desc->attributes()->object(1)->setBufferIndex(0);
    desc->layouts()->object(0)->setStride(sizeof(Vertex));
    return desc;
}

// ═══════════════════════════════════════════════════════════════════════
// Pipeline construction functions
// ═══════════════════════════════════════════════════════════════════════
inline MTL::RenderPipelineState* BuildShadowPipeline(MTL::Device* device, MTL::Library* library)
{
    NS::Error* error = nullptr;
    MTL::Function* vertexFn = library->newFunction(MTLSTR("shadowVertex"));
    MTL::VertexDescriptor* vertexDesc = CreateVertexDescriptor();

    MTL::RenderPipelineDescriptor* desc = MTL::RenderPipelineDescriptor::alloc()->init();
    desc->setVertexFunction(vertexFn);
    desc->setVertexDescriptor(vertexDesc);
    desc->setDepthAttachmentPixelFormat(MTL::PixelFormatDepth32Float);

    MTL::RenderPipelineState* pipeline = device->newRenderPipelineState(desc, &error);
    if (pipeline == nullptr)
    {
        std::cerr << "Failed to create Shadow pipeline: " << ErrorToString(error) << "\n";
    }
    return pipeline;
}

inline MTL::RenderPipelineState* BuildScenePipeline(MTL::Device* device, MTL::Library* library)
{
    NS::Error* error = nullptr;
    MTL::Function* vertexFn = library->newFunction(MTLSTR("sceneVertex"));
    MTL::Function* fragmentFn = library->newFunction(MTLSTR("sceneFragment"));
    MTL::VertexDescriptor* vertexDesc = CreateVertexDescriptor();

    MTL::RenderPipelineDescriptor* desc = MTL::RenderPipelineDescriptor::alloc()->init();
    desc->setVertexFunction(vertexFn);
    desc->setFragmentFunction(fragmentFn);
    desc->setVertexDescriptor(vertexDesc);
    desc->colorAttachments()->object(0)->setPixelFormat(MTL::PixelFormatRGBA16Float);
    desc->setDepthAttachmentPixelFormat(MTL::PixelFormatDepth32Float);

    MTL::RenderPipelineState* pipeline = device->newRenderPipelineState(desc, &error);
    if (pipeline == nullptr)
    {
        std::cerr << "Failed to create HDR scene pipeline: " << ErrorToString(error) << "\n";
    }
    return pipeline;
}

inline MTL::RenderPipelineState* BuildSkyPipeline(MTL::Device* device, MTL::Library* library)
{
    NS::Error* error = nullptr;
    MTL::Function* vertexFn = library->newFunction(MTLSTR("sceneVertex"));
    MTL::Function* fragmentFn = library->newFunction(MTLSTR("skyFragment"));
    MTL::VertexDescriptor* vertexDesc = CreateVertexDescriptor();

    MTL::RenderPipelineDescriptor* desc = MTL::RenderPipelineDescriptor::alloc()->init();
    desc->setVertexFunction(vertexFn);
    desc->setFragmentFunction(fragmentFn);
    desc->setVertexDescriptor(vertexDesc);
    desc->colorAttachments()->object(0)->setPixelFormat(MTL::PixelFormatRGBA16Float);
    desc->setDepthAttachmentPixelFormat(MTL::PixelFormatDepth32Float);

    MTL::RenderPipelineState* pipeline = device->newRenderPipelineState(desc, &error);
    if (pipeline == nullptr)
    {
        std::cerr << "Failed to create skybox pipeline: " << ErrorToString(error) << "\n";
    }
    return pipeline;
}

inline MTL::RenderPipelineState* BuildFullscreenPipeline(MTL::Device* device,
                                                  MTL::Library* library,
                                                  const char* fragmentName,
                                                  MTL::PixelFormat colorFormat)
{
    NS::Error* error = nullptr;
    MTL::Function* vertexFn = library->newFunction(MTLSTR("quadVertex"));
    NS::String* fragNameNs = NS::String::string(fragmentName, NS::UTF8StringEncoding);
    MTL::Function* fragmentFn = library->newFunction(fragNameNs);

    MTL::RenderPipelineDescriptor* desc = MTL::RenderPipelineDescriptor::alloc()->init();
    desc->setVertexFunction(vertexFn);
    desc->setFragmentFunction(fragmentFn);
    desc->colorAttachments()->object(0)->setPixelFormat(colorFormat);

    MTL::RenderPipelineState* pipeline = device->newRenderPipelineState(desc, &error);
    if (pipeline == nullptr)
    {
        std::cerr << "Failed to create post-processing pipeline " << fragmentName << ": " << ErrorToString(error) << "\n";
    }
    return pipeline;
}

inline MTL::RenderPipelineState* BuildParticlePipeline(MTL::Device* device, MTL::Library* library)
{
    NS::Error* error = nullptr;
    MTL::Function* vertexFn = library->newFunction(MTLSTR("particleVertex"));
    MTL::Function* fragmentFn = library->newFunction(MTLSTR("particleFragment"));

    MTL::RenderPipelineDescriptor* desc = MTL::RenderPipelineDescriptor::alloc()->init();
    desc->setVertexFunction(vertexFn);
    desc->setFragmentFunction(fragmentFn);
    desc->colorAttachments()->object(0)->setPixelFormat(MTL::PixelFormatBGRA8Unorm);
    desc->colorAttachments()->object(0)->setBlendingEnabled(true);
    desc->colorAttachments()->object(0)->setRgbBlendOperation(MTL::BlendOperationAdd);
    desc->colorAttachments()->object(0)->setAlphaBlendOperation(MTL::BlendOperationAdd);
    desc->colorAttachments()->object(0)->setSourceRGBBlendFactor(MTL::BlendFactorOne);
    desc->colorAttachments()->object(0)->setDestinationRGBBlendFactor(MTL::BlendFactorOne);
    desc->colorAttachments()->object(0)->setSourceAlphaBlendFactor(MTL::BlendFactorOne);
    desc->colorAttachments()->object(0)->setDestinationAlphaBlendFactor(MTL::BlendFactorOneMinusSourceAlpha);

    MTL::RenderPipelineState* pipeline = device->newRenderPipelineState(desc, &error);
    if (pipeline == nullptr)
    {
        std::cerr << "Failed to create particle pipeline: " << ErrorToString(error) << "\n";
    }
    return pipeline;
}

inline MTL::RenderPipelineState* BuildHudPipeline(MTL::Device* device, MTL::Library* library)
{
    NS::Error* error = nullptr;
    MTL::Function* vertexFn = library->newFunction(MTLSTR("hudVertex"));
    MTL::Function* fragmentFn = library->newFunction(MTLSTR("hudFragment"));

    // HUD vertex descriptor: interleaved position(float2) + color(float4) layout
    MTL::VertexDescriptor* vertexDesc = MTL::VertexDescriptor::alloc()->init();
    vertexDesc->attributes()->object(0)->setFormat(MTL::VertexFormatFloat2);
    vertexDesc->attributes()->object(0)->setOffset(0);
    vertexDesc->attributes()->object(0)->setBufferIndex(0);
    vertexDesc->attributes()->object(1)->setFormat(MTL::VertexFormatFloat4);
    vertexDesc->attributes()->object(1)->setOffset(sizeof(float) * 2);
    vertexDesc->attributes()->object(1)->setBufferIndex(0);
    vertexDesc->layouts()->object(0)->setStride(sizeof(float) * 6);

    MTL::RenderPipelineDescriptor* desc = MTL::RenderPipelineDescriptor::alloc()->init();
    desc->setVertexFunction(vertexFn);
    desc->setFragmentFunction(fragmentFn);
    desc->setVertexDescriptor(vertexDesc);
    desc->colorAttachments()->object(0)->setPixelFormat(MTL::PixelFormatBGRA8Unorm);
    desc->colorAttachments()->object(0)->setBlendingEnabled(true);
    desc->colorAttachments()->object(0)->setRgbBlendOperation(MTL::BlendOperationAdd);
    desc->colorAttachments()->object(0)->setAlphaBlendOperation(MTL::BlendOperationAdd);
    desc->colorAttachments()->object(0)->setSourceRGBBlendFactor(MTL::BlendFactorSourceAlpha);
    desc->colorAttachments()->object(0)->setDestinationRGBBlendFactor(MTL::BlendFactorOneMinusSourceAlpha);

    MTL::RenderPipelineState* pipeline = device->newRenderPipelineState(desc, &error);
    if (pipeline == nullptr)
    {
        std::cerr << "Failed to create HUD pipeline: " << ErrorToString(error) << "\n";
    }
    return pipeline;
}

inline MTL::ComputePipelineState* BuildComputePipeline(MTL::Device* device, MTL::Library* library)
{
    NS::Error* error = nullptr;
    MTL::Function* function = library->newFunction(MTLSTR("main"));
    if (function == nullptr)
    {
        std::cerr << "Failed to retrieve the main entry point from the compute metallib.\n";
        return nullptr;
    }
    MTL::ComputePipelineState* pipeline = device->newComputePipelineState(function, &error);
    if (pipeline == nullptr)
    {
        std::cerr << "Failed to create ComputePipelineState: " << ErrorToString(error) << "\n";
    }
    return pipeline;
}

inline MTL::DepthStencilState* BuildDepthState(MTL::Device* device, MTL::CompareFunction compare)
{
    MTL::DepthStencilDescriptor* desc = MTL::DepthStencilDescriptor::alloc()->init();
    desc->setDepthCompareFunction(compare);
    desc->setDepthWriteEnabled(true);
    return device->newDepthStencilState(desc);
}

} // namespace d8


namespace d8
{

// ═══════════════════════════════════════════════════════════════════════
// I/O functions
// ═══════════════════════════════════════════════════════════════════════
inline bool WritePpm(const std::filesystem::path& outputPath, const std::vector<Pixel>& pixels)
{
    std::ofstream output(outputPath, std::ios::binary);
    if (!output)
    {
        return false;
    }
    output << "P6\n" << kWidth << " " << kHeight << "\n255\n";
    for (std::uint32_t y = 0; y < kHeight; ++y)
    {
        const std::uint32_t srcY = kHeight - 1 - y;
        for (std::uint32_t x = 0; x < kWidth; ++x)
        {
            const Pixel& pixel = pixels[srcY * kWidth + x];
            output.put(static_cast<char>(pixel.r));
            output.put(static_cast<char>(pixel.g));
            output.put(static_cast<char>(pixel.b));
        }
    }
    return true;
}

inline bool WritePerfJson(const std::filesystem::path& outputPath,
                   const std::string& deviceName,
                   const PerfStats& stats)
{
    std::ofstream output(outputPath);
    if (!output)
    {
        return false;
    }
    output << std::fixed << std::setprecision(4);
    output << "{\n";
    output << "  \"task\": \"P2.10\",\n";
    output << "  \"demo\": \"D8\",\n";
    output << "  \"device\": \"" << deviceName << "\",\n";
    output << "  \"scene\": \"PBR spheres (GGX) + shadow map + procedural skybox + bloom + particles + HUD + free camera\",\n";
    output << "  \"particle_count\": " << kParticleCount << ",\n";
    output << "  \"sample_frames\": " << kSampleFrames << ",\n";
    output << "  \"sample_seconds\": " << stats.sampleSeconds << ",\n";
    output << "  \"avg_fps\": " << stats.avgFps << ",\n";
    output << "  \"avg_frame_ms\": " << stats.avgFrameMs << ",\n";
    output << "  \"render_passes\": [\"shadow\", \"scene(PBR+skybox)\", \"bright_extract\", "
           << "\"blur_h\", \"blur_v\", \"composite\", \"particles\", \"hud\"],\n";
    output << "  \"shader_path\": {\"compute\": \"path-a-metallib\", \"render\": \"handwritten-msl\"},\n";
    output << "  \"pbr_model\": \"Cook-Torrance GGX with Smith geometry and Schlick Fresnel\",\n";
    output << "  \"camera\": \"free orbit (auto-rotate + altitude oscillation)\",\n";
    output << "  \"final_instance_count\": " << stats.finalInstanceCount << "\n";
    output << "}\n";
    return true;
}

// ═══════════════════════════════════════════════════════════════════════
// Particle initialization
// ═══════════════════════════════════════════════════════════════════════
inline std::vector<Particle> BuildInitialParticles()
{
    std::vector<Particle> particles(kParticleCount);
    std::mt19937 rng(20260612u);
    std::uniform_real_distribution<float> unit(0.0f, 1.0f);

    const float aspect = static_cast<float>(kWidth) / static_cast<float>(kHeight);
    for (std::uint32_t index = 0; index < kParticleCount; ++index)
    {
        const float t = static_cast<float>(index) / static_cast<float>(kParticleCount);
        const float angle = t * 6.2831853f * 12.0f + unit(rng) * 0.8f;
        const float radius = 0.18f + 0.95f * std::sqrt(unit(rng));
        const float speed = 0.11f + unit(rng) * 0.13f;

        Particle particle = {};
        particle.position[0] = std::cos(angle) * radius * aspect;
        particle.position[1] = std::sin(angle) * radius;
        particle.velocity[0] = -std::sin(angle) * speed;
        particle.velocity[1] = std::cos(angle) * speed;
        particle.color[0] = 0.25f + 0.75f * unit(rng);
        particle.color[1] = 0.35f + 0.60f * unit(rng);
        particle.color[2] = 0.55f + 0.45f * unit(rng);
        particle.color[3] = 1.0f;
        particle.size = 0.010f + unit(rng) * 0.020f;
        particle.age = unit(rng) * 2.0f;
        particle.lifetime = 1.8f + unit(rng) * 2.8f;
        particle.phase = angle;
        particles[index] = particle;
    }
    return particles;
}

// ═══════════════════════════════════════════════════════════════════════
// Rendering context (resource lifetime management)
// ═══════════════════════════════════════════════════════════════════════
struct RenderContext
{
    MTL::Device* device = nullptr;
    MTL::CommandQueue* commandQueue = nullptr;

    MTL::RenderPipelineState* shadowPipeline = nullptr;
    MTL::RenderPipelineState* scenePipeline = nullptr;
    MTL::RenderPipelineState* skyPipeline = nullptr;
    MTL::RenderPipelineState* brightPipeline = nullptr;
    MTL::RenderPipelineState* blurHPipeline = nullptr;
    MTL::RenderPipelineState* blurVPipeline = nullptr;
    MTL::RenderPipelineState* compositePipeline = nullptr;
    MTL::RenderPipelineState* particlePipeline = nullptr;
    MTL::RenderPipelineState* hudPipeline = nullptr;
    MTL::ComputePipelineState* computePipeline = nullptr;

    MTL::DepthStencilState* shadowDepthState = nullptr;
    MTL::DepthStencilState* sceneDepthState = nullptr;
    MTL::SamplerState* linearSampler = nullptr;

    MTL::Texture* shadowTexture = nullptr;
    MTL::Texture* hdrTexture = nullptr;
    MTL::Texture* hdrDepth = nullptr;
    MTL::Texture* brightTexture = nullptr;
    MTL::Texture* blurPingTexture = nullptr;
    MTL::Texture* blurPongTexture = nullptr;

    MTL::Buffer* sphereBuffer = nullptr;
    MTL::Buffer* planeBuffer = nullptr;
    MTL::Buffer* hudBuffer = nullptr;
    MTL::Buffer* particleBuffer = nullptr;
    MTL::Buffer* indirectArgsBuffer = nullptr;
    MTL::Buffer* simParamsBuffer = nullptr;
    MTL::Buffer* particleRenderParamsBuffer = nullptr;
    MTL::Buffer* sceneBuffer = nullptr;
    MTL::Buffer* groundBuffer = nullptr;
    MTL::Buffer* skyBuffer = nullptr;
    MTL::Buffer* computeArgBuffer = nullptr;
    std::array<MTL::Buffer*, 7> objectBuffers = {};

    std::uint32_t hudVertexCount = 0;

    SimParams simParams = {};
    ParticleRenderParams particleRenderParams = {};
};

// Initialize rendering context: create device, compile shaders, build pipelines, allocate resources
inline bool SetupRenderContext(RenderContext& ctx)
{
    ctx.device = MTL::CreateSystemDefaultDevice();
    if (ctx.device == nullptr)
    {
        std::cerr << "Failed to create MTLDevice.\n";
        return false;
    }
    std::cout << "Device: " << ctx.device->name()->utf8String() << "\n";

    ctx.commandQueue = ctx.device->newCommandQueue();
    if (ctx.commandQueue == nullptr)
    {
        std::cerr << "Failed to create MTLCommandQueue.\n";
        return false;
    }

    // ── Load/compile shaders ──
    MTL::Library* computeLibrary = LoadMetallib(ctx.device, kComputeMetallibPath);
    if (computeLibrary == nullptr) return false;
    std::cout << "Path A compute metallib loaded successfully\n";

    NS::Error* error = nullptr;
    NS::String* sceneSource = NS::String::string(kSceneShaderSource, NS::UTF8StringEncoding);
    MTL::Library* sceneLibrary = ctx.device->newLibrary(sceneSource, nullptr, &error);
    if (sceneLibrary == nullptr)
    {
        std::cerr << "Scene MSL compilation failed: " << ErrorToString(error) << "\n";
        return false;
    }
    std::cout << "Scene shaders (PBR+Skybox+PP) compiled successfully\n";

    NS::String* particleSource = NS::String::string(kParticleShaderSource, NS::UTF8StringEncoding);
    MTL::Library* particleLibrary = ctx.device->newLibrary(particleSource, nullptr, &error);
    if (particleLibrary == nullptr)
    {
        std::cerr << "Particle MSL compilation failed: " << ErrorToString(error) << "\n";
        return false;
    }
    std::cout << "Particle shaders compiled successfully\n";

    NS::String* hudSource = NS::String::string(kHudShaderSource, NS::UTF8StringEncoding);
    MTL::Library* hudLibrary = ctx.device->newLibrary(hudSource, nullptr, &error);
    if (hudLibrary == nullptr)
    {
        std::cerr << "HUD MSL compilation failed: " << ErrorToString(error) << "\n";
        return false;
    }
    std::cout << "HUD shaders compiled successfully\n";

    // ── Pipeline creation ──
    ctx.computePipeline = BuildComputePipeline(ctx.device, computeLibrary);
    ctx.shadowPipeline = BuildShadowPipeline(ctx.device, sceneLibrary);
    ctx.scenePipeline = BuildScenePipeline(ctx.device, sceneLibrary);
    ctx.skyPipeline = BuildSkyPipeline(ctx.device, sceneLibrary);
    ctx.brightPipeline = BuildFullscreenPipeline(ctx.device, sceneLibrary, "brightExtractFragment", MTL::PixelFormatRGBA16Float);
    ctx.blurHPipeline = BuildFullscreenPipeline(ctx.device, sceneLibrary, "blurHorizontalFragment", MTL::PixelFormatRGBA16Float);
    ctx.blurVPipeline = BuildFullscreenPipeline(ctx.device, sceneLibrary, "blurVerticalFragment", MTL::PixelFormatRGBA16Float);
    ctx.compositePipeline = BuildFullscreenPipeline(ctx.device, sceneLibrary, "compositeFragment", MTL::PixelFormatBGRA8Unorm);
    ctx.particlePipeline = BuildParticlePipeline(ctx.device, particleLibrary);
    ctx.hudPipeline = BuildHudPipeline(ctx.device, hudLibrary);

    if (ctx.computePipeline == nullptr || ctx.shadowPipeline == nullptr || ctx.scenePipeline == nullptr ||
        ctx.skyPipeline == nullptr || ctx.brightPipeline == nullptr || ctx.blurHPipeline == nullptr ||
        ctx.blurVPipeline == nullptr || ctx.compositePipeline == nullptr || ctx.particlePipeline == nullptr ||
        ctx.hudPipeline == nullptr)
    {
        std::cerr << "Pipeline creation failed.\n";
        return false;
    }
    std::cout << "All 10 pipelines created successfully\n";

    // ── Depth state ──
    ctx.shadowDepthState = BuildDepthState(ctx.device, MTL::CompareFunctionLessEqual);
    ctx.sceneDepthState = BuildDepthState(ctx.device, MTL::CompareFunctionLess);

    // ── Samplers ──
    MTL::SamplerDescriptor* linearSamplerDesc = MTL::SamplerDescriptor::alloc()->init();
    linearSamplerDesc->setMinFilter(MTL::SamplerMinMagFilterLinear);
    linearSamplerDesc->setMagFilter(MTL::SamplerMinMagFilterLinear);
    linearSamplerDesc->setMipFilter(MTL::SamplerMipFilterNotMipmapped);
    linearSamplerDesc->setSAddressMode(MTL::SamplerAddressModeClampToEdge);
    linearSamplerDesc->setTAddressMode(MTL::SamplerAddressModeClampToEdge);
    ctx.linearSampler = ctx.device->newSamplerState(linearSamplerDesc);
    if (ctx.linearSampler == nullptr)
    {
        std::cerr << "Failed to create sampler.\n";
        return false;
    }

    // ── Geometry data ──
    const std::vector<Vertex> sphereVertices = BuildSphereVertices();
    const std::vector<Vertex> planeVertices = BuildPlaneVertices();
    const std::vector<float> hudPositions = BuildHudPositions();
    ctx.hudVertexCount = static_cast<std::uint32_t>(hudPositions.size() / 6);

    ctx.sphereBuffer = MakeSharedBuffer(ctx.device, sphereVertices.data(), sphereVertices.size() * sizeof(Vertex));
    ctx.planeBuffer = MakeSharedBuffer(ctx.device, planeVertices.data(), planeVertices.size() * sizeof(Vertex));
    ctx.hudBuffer = MakeSharedBuffer(ctx.device, hudPositions.data(), hudPositions.size() * sizeof(float));

    // ── Particle system initialization ──
    std::vector<Particle> initialParticles = BuildInitialParticles();
    DrawArgs initialArgs = {6u, 0u, 0u, 0u};
    ctx.simParams = {
        .particleCount = kParticleCount,
        .deltaTime = kDeltaTime,
        .time = 0.0f,
        .aspect = static_cast<float>(kWidth) / static_cast<float>(kHeight),
        .frameIndex = 0,
        .speedScale = 1.0f,
        .drag = 0.92f,
        .verticalLimit = 1.18f,
    };
    ctx.particleRenderParams = {
        .aspect = static_cast<float>(kWidth) / static_cast<float>(kHeight),
        .time = 0.0f,
        .intensity = 1.0f,
        .pad = 0.0f,
    };

    ctx.particleBuffer = MakeSharedBuffer(ctx.device, initialParticles.data(), initialParticles.size() * sizeof(Particle));
    ctx.indirectArgsBuffer = MakeSharedBuffer(ctx.device, &initialArgs, sizeof(initialArgs));
    ctx.simParamsBuffer = MakeSharedBuffer(ctx.device, &ctx.simParams, sizeof(ctx.simParams));
    ctx.particleRenderParamsBuffer = MakeSharedBuffer(ctx.device, &ctx.particleRenderParams, sizeof(ctx.particleRenderParams));

    // ── Texture creation ──
    ctx.shadowTexture = MakeDepthTexture(ctx.device, kShadowSize, kShadowSize,
        MTL::TextureUsageRenderTarget | MTL::TextureUsageShaderRead);
    ctx.hdrTexture = MakeColorTexture(ctx.device, MTL::PixelFormatRGBA16Float, kWidth, kHeight,
        MTL::TextureUsageRenderTarget | MTL::TextureUsageShaderRead, MTL::StorageModePrivate);
    ctx.hdrDepth = MakeDepthTexture(ctx.device, kWidth, kHeight, MTL::TextureUsageRenderTarget);
    ctx.brightTexture = MakeColorTexture(ctx.device, MTL::PixelFormatRGBA16Float, kBloomWidth, kBloomHeight,
        MTL::TextureUsageRenderTarget | MTL::TextureUsageShaderRead, MTL::StorageModePrivate);
    ctx.blurPingTexture = MakeColorTexture(ctx.device, MTL::PixelFormatRGBA16Float, kBloomWidth, kBloomHeight,
        MTL::TextureUsageRenderTarget | MTL::TextureUsageShaderRead, MTL::StorageModePrivate);
    ctx.blurPongTexture = MakeColorTexture(ctx.device, MTL::PixelFormatRGBA16Float, kBloomWidth, kBloomHeight,
        MTL::TextureUsageRenderTarget | MTL::TextureUsageShaderRead, MTL::StorageModePrivate);

    constexpr int kItemCount = static_cast<int>(std::size(kSceneItems));

    // ── Preallocate per-frame uniform buffers ──
    ctx.sceneBuffer = MakeSharedBuffer(ctx.device, sizeof(SceneUniforms));
    for (int i = 0; i < kItemCount; ++i)
    {
        ctx.objectBuffers[i] = MakeSharedBuffer(ctx.device, sizeof(ObjectUniforms));
    }
    ctx.groundBuffer = MakeSharedBuffer(ctx.device, sizeof(ObjectUniforms));
    ctx.skyBuffer = MakeSharedBuffer(ctx.device, sizeof(ObjectUniforms));

    // Compute argument buffer (created once because its contents remain constant across frames)
    IRBufferView particleBV = {
        .buffer = ctx.particleBuffer, .bufferOffset = 0,
        .bufferSize = static_cast<std::uint64_t>(ctx.particleBuffer->length()),
    };
    IRBufferView indirectArgsBV = {
        .buffer = ctx.indirectArgsBuffer, .bufferOffset = 0,
        .bufferSize = static_cast<std::uint64_t>(ctx.indirectArgsBuffer->length()),
    };
    IRBufferView simParamsBV = {
        .buffer = ctx.simParamsBuffer, .bufferOffset = 0,
        .bufferSize = static_cast<std::uint64_t>(ctx.simParamsBuffer->length()),
    };
    IRDescriptorTableEntry computeEntries[3] = {};
    IRDescriptorTableSetBufferView(&computeEntries[0], &particleBV);
    IRDescriptorTableSetBufferView(&computeEntries[1], &indirectArgsBV);
    IRDescriptorTableSetBufferView(&computeEntries[2], &simParamsBV);
    ctx.computeArgBuffer = MakeSharedBuffer(ctx.device, computeEntries, sizeof(computeEntries));

    // Release temporary libraries no longer needed (pipelines already hold references)
    computeLibrary->release();
    sceneLibrary->release();
    particleLibrary->release();
    hudLibrary->release();

    std::cout << "D8 rendering context initialized\n";
    return true;
}

// Release all resources in the rendering context
inline void CleanupRenderContext(RenderContext& ctx)
{
    ctx.sceneBuffer->release();
    for (auto* buf : ctx.objectBuffers) buf->release();
    ctx.groundBuffer->release();
    ctx.skyBuffer->release();
    ctx.computeArgBuffer->release();
    ctx.sphereBuffer->release();
    ctx.planeBuffer->release();
    ctx.hudBuffer->release();
    ctx.particleBuffer->release();
    ctx.indirectArgsBuffer->release();
    ctx.simParamsBuffer->release();
    ctx.particleRenderParamsBuffer->release();

    ctx.computePipeline->release();
    ctx.shadowPipeline->release();
    ctx.scenePipeline->release();
    ctx.skyPipeline->release();
    ctx.brightPipeline->release();
    ctx.blurHPipeline->release();
    ctx.blurVPipeline->release();
    ctx.compositePipeline->release();
    ctx.particlePipeline->release();
    ctx.hudPipeline->release();

    ctx.shadowTexture->release();
    ctx.hdrTexture->release();
    ctx.hdrDepth->release();
    ctx.brightTexture->release();
    ctx.blurPingTexture->release();
    ctx.blurPongTexture->release();

    ctx.shadowDepthState->release();
    ctx.sceneDepthState->release();
    ctx.linearSampler->release();

    ctx.commandQueue->release();
    ctx.device->release();
}

// ═══════════════════════════════════════════════════════════════════════
// Single-frame rendering (render to targetTexture)
// ═══════════════════════════════════════════════════════════════════════
inline void RenderFrame(RenderContext& ctx, MTL::Texture* targetTexture,
                        float time, std::uint32_t frameIndex,
                        MTL::CommandBuffer* externalCB = nullptr)
{
    constexpr int kItemCount = static_cast<int>(std::size(kSceneItems));
    constexpr int kSphereIndexCount = kSphereSlices * kSphereStacks * 6;
    constexpr int kPlaneIndexCount = 6;

    // Update simulation parameters
    ctx.simParams.time = time;
    ctx.simParams.frameIndex = frameIndex;
    std::memcpy(ctx.simParamsBuffer->contents(), &ctx.simParams, sizeof(ctx.simParams));

    ctx.particleRenderParams.time = time;
    ctx.particleRenderParams.intensity = 1.0f + 0.08f * std::sin(time * 1.7f);
    std::memcpy(ctx.particleRenderParamsBuffer->contents(), &ctx.particleRenderParams, sizeof(ctx.particleRenderParams));

    // Update scene uniforms
    const SceneUniforms sceneUniforms = BuildSceneUniforms(time);
    std::memcpy(ctx.sceneBuffer->contents(), &sceneUniforms, sizeof(sceneUniforms));

    // Update object uniforms
    for (int i = 0; i < kItemCount; ++i)
    {
        const ObjectUniforms obj = BuildObjectUniforms(kSceneItems[i], sceneUniforms);
        std::memcpy(ctx.objectBuffers[i]->contents(), &obj, sizeof(obj));
    }

    // Update ground uniforms
    SceneItem groundItem = {{0.0f, 0.0f, 0.0f}, {0.42f, 0.44f, 0.48f}, 0.85f, 0.0f, nullptr};
    ObjectUniforms groundObj = BuildObjectUniforms(groundItem, sceneUniforms);
    std::memcpy(ctx.groundBuffer->contents(), &groundObj, sizeof(groundObj));

    MTL::CommandBuffer* commandBuffer = externalCB != nullptr ? externalCB : ctx.commandQueue->commandBuffer();
    if (commandBuffer == nullptr) return;

    // ── Pass 0: Compute particle update ──
    {
        MTL::ComputeCommandEncoder* encoder = commandBuffer->computeCommandEncoder();
        encoder->setComputePipelineState(ctx.computePipeline);
        encoder->setBuffer(ctx.computeArgBuffer, 0, kIRArgumentBufferBindPoint);
        encoder->useResource(ctx.particleBuffer, MTL::ResourceUsageRead | MTL::ResourceUsageWrite);
        encoder->useResource(ctx.indirectArgsBuffer, MTL::ResourceUsageRead | MTL::ResourceUsageWrite);
        encoder->dispatchThreadgroups(
            MTL::Size::Make((kParticleCount + kThreadgroupSize - 1) / kThreadgroupSize, 1, 1),
            MTL::Size::Make(kThreadgroupSize, 1, 1));
        encoder->endEncoding();
    }

    // ── Pass 1: Shadow Map ──
    {
        MTL::RenderPassDescriptor* pass = MTL::RenderPassDescriptor::alloc()->init();
        pass->depthAttachment()->setTexture(ctx.shadowTexture);
        pass->depthAttachment()->setLoadAction(MTL::LoadActionClear);
        pass->depthAttachment()->setStoreAction(MTL::StoreActionStore);
        pass->depthAttachment()->setClearDepth(1.0);

        MTL::RenderCommandEncoder* encoder = commandBuffer->renderCommandEncoder(pass);
        encoder->setRenderPipelineState(ctx.shadowPipeline);
        encoder->setDepthStencilState(ctx.shadowDepthState);
        encoder->setCullMode(MTL::CullModeBack);
        encoder->setFrontFacingWinding(MTL::WindingCounterClockwise);

        for (int i = 0; i < kItemCount; ++i)
        {
            encoder->setVertexBuffer(ctx.sphereBuffer, 0, 0);
            encoder->setVertexBuffer(ctx.objectBuffers[i], 0, 1);
            encoder->drawPrimitives(MTL::PrimitiveTypeTriangle, NS::UInteger(0), NS::UInteger(kSphereIndexCount));
        }
        encoder->setVertexBuffer(ctx.planeBuffer, 0, 0);
        encoder->setVertexBuffer(ctx.groundBuffer, 0, 1);
        encoder->drawPrimitives(MTL::PrimitiveTypeTriangle, NS::UInteger(0), NS::UInteger(kPlaneIndexCount));
        encoder->endEncoding();
    }

    // ── Pass 2: HDR scene (PBR spheres + ground + skybox) ──
    {
        MTL::RenderPassDescriptor* pass = MTL::RenderPassDescriptor::alloc()->init();
        pass->colorAttachments()->object(0)->setTexture(ctx.hdrTexture);
        pass->colorAttachments()->object(0)->setLoadAction(MTL::LoadActionClear);
        pass->colorAttachments()->object(0)->setStoreAction(MTL::StoreActionStore);
        pass->colorAttachments()->object(0)->setClearColor(MTL::ClearColor(0.0, 0.0, 0.0, 1.0));
        pass->depthAttachment()->setTexture(ctx.hdrDepth);
        pass->depthAttachment()->setLoadAction(MTL::LoadActionClear);
        pass->depthAttachment()->setStoreAction(MTL::StoreActionDontCare);
        pass->depthAttachment()->setClearDepth(1.0);

        MTL::RenderCommandEncoder* encoder = commandBuffer->renderCommandEncoder(pass);
        encoder->setRenderPipelineState(ctx.scenePipeline);
        encoder->setDepthStencilState(ctx.sceneDepthState);
        encoder->setCullMode(MTL::CullModeBack);
        encoder->setFrontFacingWinding(MTL::WindingCounterClockwise);
        encoder->setFragmentTexture(ctx.shadowTexture, 0);

        for (int i = 0; i < kItemCount; ++i)
        {
            encoder->setVertexBuffer(ctx.sphereBuffer, 0, 0);
            encoder->setVertexBuffer(ctx.objectBuffers[i], 0, 1);
            encoder->setFragmentBuffer(ctx.objectBuffers[i], 0, 0);
            encoder->setFragmentBuffer(ctx.sceneBuffer, 0, 1);
            encoder->drawPrimitives(MTL::PrimitiveTypeTriangle, NS::UInteger(0), NS::UInteger(kSphereIndexCount));
        }
        encoder->setVertexBuffer(ctx.planeBuffer, 0, 0);
        encoder->setVertexBuffer(ctx.groundBuffer, 0, 1);
        encoder->setFragmentBuffer(ctx.groundBuffer, 0, 0);
        encoder->setFragmentBuffer(ctx.sceneBuffer, 0, 1);
        encoder->drawPrimitives(MTL::PrimitiveTypeTriangle, NS::UInteger(0), NS::UInteger(kPlaneIndexCount));

        // Skybox
        encoder->setRenderPipelineState(ctx.skyPipeline);
        encoder->setDepthStencilState(nullptr);
        encoder->setCullMode(MTL::CullModeFront);
        encoder->setVertexBuffer(ctx.sphereBuffer, 0, 0);
        SceneItem skyItem = {{0.0f, 0.0f, 0.0f}, {1.0f, 1.0f, 1.0f}, 0.0f, 0.0f, nullptr};
        ObjectUniforms skyObj = BuildObjectUniforms(skyItem, sceneUniforms);
        float skyScaleMat[16] = {};
        skyScaleMat[0] = 15.0f; skyScaleMat[5] = 15.0f; skyScaleMat[10] = 15.0f; skyScaleMat[15] = 1.0f;
        std::memcpy(skyObj.modelMatrix, skyScaleMat, sizeof(skyScaleMat));
        Mat4 viewProj = {};
        std::memcpy(viewProj.m, sceneUniforms.viewProj, sizeof(viewProj.m));
        Mat4 skyMvp = Mat4Mul(viewProj, {skyScaleMat[0], skyScaleMat[1], skyScaleMat[2], skyScaleMat[3],
                                         skyScaleMat[4], skyScaleMat[5], skyScaleMat[6], skyScaleMat[7],
                                         skyScaleMat[8], skyScaleMat[9], skyScaleMat[10], skyScaleMat[11],
                                         skyScaleMat[12], skyScaleMat[13], skyScaleMat[14], skyScaleMat[15]});
        std::memcpy(skyObj.modelViewProj, skyMvp.m, sizeof(skyMvp.m));
        std::memcpy(ctx.skyBuffer->contents(), &skyObj, sizeof(skyObj));
        encoder->setVertexBuffer(ctx.skyBuffer, 0, 1);
        encoder->setFragmentBuffer(ctx.skyBuffer, 0, 0);
        encoder->setFragmentBuffer(ctx.sceneBuffer, 0, 1);
        encoder->drawPrimitives(MTL::PrimitiveTypeTriangle, NS::UInteger(0), NS::UInteger(kSphereIndexCount));
        encoder->endEncoding();
    }

    // ── Pass 3: Bloom post-processing ──
    auto encodeFullscreen = [&](MTL::Texture* target, MTL::RenderPipelineState* pipeline,
                                MTL::Texture* input0, MTL::Texture* input1, bool bindScene)
    {
        MTL::RenderPassDescriptor* pass = MTL::RenderPassDescriptor::alloc()->init();
        pass->colorAttachments()->object(0)->setTexture(target);
        pass->colorAttachments()->object(0)->setLoadAction(MTL::LoadActionClear);
        pass->colorAttachments()->object(0)->setStoreAction(MTL::StoreActionStore);
        pass->colorAttachments()->object(0)->setClearColor(MTL::ClearColor(0.0, 0.0, 0.0, 1.0));
        MTL::RenderCommandEncoder* encoder = commandBuffer->renderCommandEncoder(pass);
        encoder->setRenderPipelineState(pipeline);
        if (bindScene) encoder->setFragmentBuffer(ctx.sceneBuffer, 0, 0);
        if (input0 != nullptr) encoder->setFragmentTexture(input0, 0);
        if (input1 != nullptr) encoder->setFragmentTexture(input1, 1);
        encoder->setFragmentSamplerState(ctx.linearSampler, 0);
        encoder->drawPrimitives(MTL::PrimitiveTypeTriangle, NS::UInteger(0), NS::UInteger(3));
        encoder->endEncoding();
    };

    encodeFullscreen(ctx.brightTexture, ctx.brightPipeline, ctx.hdrTexture, nullptr, false);
    encodeFullscreen(ctx.blurPingTexture, ctx.blurHPipeline, ctx.brightTexture, nullptr, false);
    encodeFullscreen(ctx.blurPongTexture, ctx.blurVPipeline, ctx.blurPingTexture, nullptr, false);
    encodeFullscreen(targetTexture, ctx.compositePipeline, ctx.hdrTexture, ctx.blurPongTexture, true);

    // ── Pass 4: Particles (additive blending overlay) ──
    {
        MTL::RenderPassDescriptor* pass = MTL::RenderPassDescriptor::alloc()->init();
        pass->colorAttachments()->object(0)->setTexture(targetTexture);
        pass->colorAttachments()->object(0)->setLoadAction(MTL::LoadActionLoad);
        pass->colorAttachments()->object(0)->setStoreAction(MTL::StoreActionStore);

        MTL::RenderCommandEncoder* encoder = commandBuffer->renderCommandEncoder(pass);
        encoder->setRenderPipelineState(ctx.particlePipeline);
        encoder->setCullMode(MTL::CullModeNone);
        encoder->setVertexBuffer(ctx.particleBuffer, 0, 0);
        encoder->setVertexBuffer(ctx.particleRenderParamsBuffer, 0, 1);
        encoder->drawPrimitives(MTL::PrimitiveTypeTriangle, ctx.indirectArgsBuffer, 0);
        encoder->endEncoding();
    }

    // ── Pass 5: HUD overlay ──
    {
        MTL::RenderPassDescriptor* pass = MTL::RenderPassDescriptor::alloc()->init();
        pass->colorAttachments()->object(0)->setTexture(targetTexture);
        pass->colorAttachments()->object(0)->setLoadAction(MTL::LoadActionLoad);
        pass->colorAttachments()->object(0)->setStoreAction(MTL::StoreActionStore);

        MTL::RenderCommandEncoder* encoder = commandBuffer->renderCommandEncoder(pass);
        encoder->setRenderPipelineState(ctx.hudPipeline);
        encoder->setVertexBuffer(ctx.hudBuffer, 0, 0);
        encoder->drawPrimitives(MTL::PrimitiveTypeTriangle, NS::UInteger(0),
                                NS::UInteger(ctx.hudVertexCount));
        encoder->endEncoding();
    }

    if (externalCB == nullptr)
    {
        commandBuffer->commit();
        commandBuffer->waitUntilCompleted();
    }
}

} // namespace d8
