# GAL to Metal quick reference (Phase 3 onward)

> Key mappings between Ryubing IPipeline and the Metal API. Use these when implementing MetalPipeline.

## Core mappings

| GAL IPipeline method group | Metal API |
|----------------------|----------------|
| `SetProgram` | `setRenderPipelineState` / `setComputePipelineState` |
| `SetRenderTargets` | `MTLRenderPassDescriptor` |
| `SetViewports` / `SetScissors` | `setViewport` / `setScissorRect` |
| `SetVertexBuffers` / `SetIndexBuffer` | `setVertexBuffer` / `drawIndexedPrimitives` |
| `SetUniformBuffers` / `SetStorageBuffers` | `setVertexBuffer` / `setFragmentBuffer` |
| `SetTextureAndSampler` | `setFragmentTexture` + `setFragmentSamplerState` |
| `SetImage` | `setFragmentTexture` |
| `SetBlendState` | `MTLRenderPipelineColorAttachment.blending` |
| `SetDepthTest` / `SetStencilTest` | `MTLDepthStencilState` |
| `SetFaceCulling` / `SetFrontFace` | `setCullMode` / `setFrontFacingWinding` |
| `SetPolygonMode` | `setTriangleFillMode` |
| `SetPrimitiveTopology` | Sets the `drawPrimitives` primitiveType |
| `SetDepthBias` | `setDepthBias` / `setDepthSlopeScale` / `setDepthClamp` |
| `SetMultisampleState` | `MTLRenderPipelineDescriptor` sampleCount |
| `Draw` / `DrawIndexed` | `drawPrimitives` / `drawIndexedPrimitives` |
| `DrawIndirect` | `drawPrimitives:indirectBuffer: ` |
| `DispatchCompute` | `dispatchThreadgroups` (MTLComputeCommandEncoder) |
| `ClearRenderTarget*` | `MTLRenderPassDescriptor` loadAction = Clear |
| `CopyBuffer` | `MTLBlitCommandEncoder.copyFromBuffer` |
| `Barrier` / `CommandBufferBarrier` | `MTLFence` / `waitUntilCompleted` |
| `BeginTransformFeedback` | Emulate with a compute shader. Metal has no native transform feedback |
| `TryHostConditionalRendering` | `MTLCounterSampleBuffer` (Metal 3.0+) |

## Interface definitions

The Ryubing source defines all 63 methods here
- `src/Ryujinx.Graphics.GAL/IPipeline.cs`
- Local path — `~/dev/ryubing/src/Ryujinx.Graphics.GAL/IPipeline.cs`

## Phase 3 implementation plan

1. Start with placeholders for every method. Return an empty result or throw NotImplementedException
2. Check that the project compiles
3. Implement the methods in stages during Phases 4 and 5
