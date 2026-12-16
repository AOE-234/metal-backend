// D8 Complex Showcase — Offscreen rendering (output PPM file)
// Shader paths: compute shader Path A (Slang→DXIL→MSC→metallib), rendering shaders inline MSL
// Scene: 7 PBR spheres (varying roughness/metallic values) + ground + procedural skybox + particle vortex
// The PRIVATE_IMPLEMENTATION macro is defined in metal_cpp_impl.cpp

#include "d8_core.h"

using namespace d8;

// ═══════════════════════════════════════════════════════════════════════
// Main entry point (offscreen rendering → PPM + performance JSON)
// ═══════════════════════════════════════════════════════════════════════
int main()
{
    NS::AutoreleasePool* pool = NS::AutoreleasePool::alloc()->init();

    // ── Initialize rendering context ──
    RenderContext ctx = {};
    if (!SetupRenderContext(ctx))
    {
        pool->drain();
        return 1;
    }

    // Offscreen output texture (shared storage for pixel readback)
    MTL::Texture* compositeTexture = MakeColorTexture(ctx.device,
        MTL::PixelFormatBGRA8Unorm, kWidth, kHeight,
        MTL::TextureUsageRenderTarget | MTL::TextureUsageShaderRead, MTL::StorageModeShared);

    constexpr int kItemCount = static_cast<int>(std::size(kSceneItems));

    // ── Render loop ──
    const auto begin = std::chrono::steady_clock::now();
    std::uint32_t minInstanceCount = kParticleCount;
    std::uint32_t maxInstanceCount = 0;
    std::uint32_t finalInstanceCount = 0;

    std::cout << "D8 particle count: " << kParticleCount << "\n";
    std::cout << "Scene items: " << kItemCount << " PBR spheres + ground + skybox\n";
    std::cout << "Render passes: Shadow → Scene(PBR+Skybox) → Bloom(3pass) → Composite → Particles → HUD\n";
    std::cout << "Sample frame count: " << kSampleFrames << "\n";

    for (std::uint32_t frameIndex = 0; frameIndex < kSampleFrames; ++frameIndex)
    {
        const float time = static_cast<float>(frameIndex) * kDeltaTime;
        RenderFrame(ctx, compositeTexture, time, frameIndex);

        // Collect statistics on particle indirect draw arguments
        const DrawArgs* currentArgs = static_cast<const DrawArgs*>(ctx.indirectArgsBuffer->contents());
        minInstanceCount = std::min(minInstanceCount, currentArgs->instanceCount);
        maxInstanceCount = std::max(maxInstanceCount, currentArgs->instanceCount);
        finalInstanceCount = currentArgs->instanceCount;
    }

    // ── Performance statistics ──
    const auto end = std::chrono::steady_clock::now();
    const double sampleSeconds = std::chrono::duration_cast<std::chrono::duration<double>>(end - begin).count();
    const double avgFrameMs = sampleSeconds * 1000.0 / static_cast<double>(kSampleFrames);
    const double avgFps = static_cast<double>(kSampleFrames) / sampleSeconds;

    // ── Read back the final framebuffer ──
    std::vector<Pixel> pixels(kWidth * kHeight);
    compositeTexture->getBytes(
        pixels.data(),
        static_cast<NS::UInteger>(kWidth * sizeof(Pixel)),
        MTL::Region::Make2D(0, 0, kWidth, kHeight),
        0);

    // ── Write PPM ──
    std::filesystem::create_directories("out");
    if (!WritePpm(std::filesystem::path("out") / "complex_showcase.ppm", pixels))
    {
        std::cerr << "Failed to write D8 rendering output.\n";
        compositeTexture->release();
        CleanupRenderContext(ctx);
        pool->drain();
        return 1;
    }

    // ── Write performance JSON ──
    const std::string deviceName = ctx.device->name()->utf8String();
    const PerfStats stats = {
        .avgFps = avgFps,
        .avgFrameMs = avgFrameMs,
        .sampleSeconds = sampleSeconds,
        .minInstanceCount = minInstanceCount,
        .maxInstanceCount = maxInstanceCount,
        .finalInstanceCount = finalInstanceCount,
    };
    if (!WritePerfJson(std::filesystem::path("out") / "complex_showcase_perf.json", deviceName, stats))
    {
        std::cerr << "Failed to write D8 performance log.\n";
        compositeTexture->release();
        CleanupRenderContext(ctx);
        pool->drain();
        return 1;
    }

    std::cout << "\nD8 Complex Showcase complete: out/complex_showcase.ppm\n";
    std::cout << std::fixed << std::setprecision(2)
              << "Average FPS: " << avgFps
              << ", average frame time: " << avgFrameMs << " ms"
              << ", particle instanceCount range: [" << minInstanceCount << ", " << maxInstanceCount << "]\n";
    std::cout << "Render passes: Shadow → Scene(PBR+Skybox) → Bloom(3pass) → Composite → Particles → HUD\n";
    std::cout << "PBR model: Cook-Torrance GGX, " << kItemCount << " spheres "
              << "(Gold/Chrome/Copper/Plastic/Ceramic/Blue Metal/Green Metal)\n";
    std::cout << "Camera: free orbit (automatic rotation + elevation oscillation)\n";

    // ── Resource cleanup ──
    compositeTexture->release();
    CleanupRenderContext(ctx);
    pool->drain();
    return 0;
}
