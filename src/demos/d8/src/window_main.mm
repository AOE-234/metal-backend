// D8 Complex Showcase — Real-time windowed display
// Render the PBR scene in real time using NSWindow + CAMetalLayer
// Do not define PRIVATE_IMPLEMENTATION (metal_cpp_impl.o provides the metal-cpp symbols)

#import <AppKit/AppKit.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>

#include "d8_core.h"

#include <chrono>
#include <cstdlib>
#include <iostream>
#include <string>
#include <thread>

using namespace d8;

namespace
{

bool RunWindow(double autoCloseSeconds)
{
    @autoreleasepool
    {
        // ── Initialize rendering context (using metal-cpp) ──
        RenderContext ctx = {};
        if (!SetupRenderContext(ctx))
        {
            return false;
        }

        std::cout << "D8 windowed mode: " << kWidth << "x" << kHeight << "\n";
        std::cout << "Render passes: Shadow → Scene(PBR+Skybox) → Bloom(3pass) → Composite → Particles → HUD\n";

        // ── Create ObjC Metal device reference (reuse the device created by metal-cpp) ──
        id<MTLDevice> objcDevice = (__bridge id<MTLDevice>)ctx.device;
        id<MTLCommandQueue> objcQueue = (__bridge id<MTLCommandQueue>)ctx.commandQueue;

        // ── NSApplication initialization ──
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];

        // ── Create window ──
        const NSRect frame = NSMakeRect(0.0, 0.0,
            static_cast<CGFloat>(kWidth), static_cast<CGFloat>(kHeight));
        NSWindow* window = [[NSWindow alloc] initWithContentRect:frame
                                                      styleMask:(NSWindowStyleMaskTitled |
                                                                 NSWindowStyleMaskClosable |
                                                                 NSWindowStyleMaskMiniaturizable)
                                                        backing:NSBackingStoreBuffered
                                                          defer:NO];
        [window setTitle:@"D8 Complex Showcase — PBR + Shadow + Skybox + Bloom + Particles"];
        [window center];

        NSView* contentView = [[NSView alloc] initWithFrame:frame];
        [contentView setWantsLayer:YES];
        [window setContentView:contentView];

        // ── CAMetalLayer configuration ──
        CAMetalLayer* metalLayer = [CAMetalLayer layer];
        metalLayer.device = objcDevice;
        metalLayer.pixelFormat = MTLPixelFormatBGRA8Unorm;
        metalLayer.framebufferOnly = NO;
        metalLayer.drawableSize = CGSizeMake(kWidth, kHeight);
        metalLayer.frame = contentView.bounds;
        metalLayer.contentsScale = window.backingScaleFactor;
        metalLayer.autoresizingMask = kCALayerWidthSizable | kCALayerHeightSizable;
        [contentView setLayer:metalLayer];

        [window makeKeyAndOrderFront:nil];
        [NSApp activateIgnoringOtherApps:YES];

        std::cout << "Window created, rendering in real time... (close the window or press Ctrl+C to exit)\n";
        if (autoCloseSeconds > 0.0)
        {
            std::cout << "Auto-close: after " << autoCloseSeconds << " seconds\n";
        }

        // ── Render loop ──
        const auto startTime = std::chrono::steady_clock::now();
        std::uint32_t presentedFrames = 0;

        while (true)
        {
            @autoreleasepool
            {
                // Process events
                for (;;)
                {
                    NSEvent* event = [NSApp nextEventMatchingMask:NSEventMaskAny
                                                        untilDate:[NSDate distantPast]
                                                           inMode:NSDefaultRunLoopMode
                                                          dequeue:YES];
                    if (event == nil) break;
                    [NSApp sendEvent:event];
                    [NSApp updateWindows];
                }

                // Check whether the window is visible
                if (![window isVisible]) break;

                // Acquire drawable
                id<CAMetalDrawable> drawable = [metalLayer nextDrawable];
                if (drawable != nil)
                {
                    // Calculate actual elapsed time
                    const auto now = std::chrono::steady_clock::now();
                    const float time = std::chrono::duration<float>(now - startTime).count();

                    // Create a command buffer on the ObjC side and schedule present
                    id<MTLCommandBuffer> objcCB = [objcQueue commandBuffer];
                    [objcCB presentDrawable:drawable];

                    // Cast to a metal-cpp pointer and pass it to RenderFrame
                    MTL::Texture* targetTexture = reinterpret_cast<MTL::Texture*>(
                        (__bridge void*)drawable.texture);
                    MTL::CommandBuffer* cb = reinterpret_cast<MTL::CommandBuffer*>(
                        (__bridge void*)objcCB);

                    // Render one frame (encode all passes into the same cb without automatic commit)
                    RenderFrame(ctx, targetTexture, time, presentedFrames, cb);

                    // Single commit (no wait, nextDrawable handles throttling naturally)
                    [objcCB commit];

                    ++presentedFrames;
                }
            }

            // Check for automatic closure
            if (autoCloseSeconds > 0.0)
            {
                const double elapsed =
                    std::chrono::duration<double>(std::chrono::steady_clock::now() - startTime).count();
                if (elapsed >= autoCloseSeconds) break;
            }
        }

        [window close];

        const auto endTime = std::chrono::steady_clock::now();
        const double totalSeconds = std::chrono::duration<double>(endTime - startTime).count();
        const double avgFps = (totalSeconds > 0.0) ? (presentedFrames / totalSeconds) : 0.0;

        std::cout << "Rendered: " << presentedFrames << " frames"
                  << ", average FPS: " << std::fixed << std::setprecision(1) << avgFps << "\n";
        std::cout << "Window closed\n";

        // ── Resource cleanup ──
        CleanupRenderContext(ctx);
        return presentedFrames > 0;
    }
}

} // namespace

int main(int argc, char** argv)
{
    double autoCloseSeconds = 0.0;

    for (int i = 1; i < argc; ++i)
    {
        const std::string arg = argv[i];
        if (arg == "--auto-close-seconds" && i + 1 < argc)
        {
            autoCloseSeconds = std::stod(argv[++i]);
            continue;
        }
        if (arg == "--help" || arg == "-h")
        {
            std::cout << "Usage: d8_window [--auto-close-seconds seconds]\n";
            std::cout << "  D8 Complex Showcase real-time windowed rendering\n";
            std::cout << "  --auto-close-seconds N  Automatically close the window after N seconds\n";
            return 0;
        }
    }

    if (!RunWindow(autoCloseSeconds))
    {
        return 1;
    }

    return 0;
}
