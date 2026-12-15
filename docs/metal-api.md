# Metal API quick reference (Phase 4 onward)

> Common metal-cpp API patterns. Use these when implementing libmetal_bridge.

## Devices and queues

```cpp
NS::SharedPtr<MTL::Device> device = NS::TransferPtr(MTL::CreateSystemDefaultDevice());
NS::SharedPtr<MTL::CommandQueue> queue = NS::TransferPtr(device->newCommandQueue());
```

## Buffers on the M1 unified memory architecture

```cpp
// On M1, Shared and Managed behave alike. Use Private for best performance with GPU-only data
NS::SharedPtr<MTL::Buffer> buf = NS::TransferPtr(
    device->newBuffer(data, size, MTL::ResourceStorageModeShared)
);
```

## Textures

```cpp
MTL::TextureDescriptor* desc = MTL::TextureDescriptor::alloc()->init();
desc->setPixelFormat(MTL::PixelFormatRGBA8Unorm);
desc->setWidth(512); desc->setHeight(512);
desc->setStorageMode(MTL::StorageModePrivate);
desc->setUsage(MTL::TextureUsageShaderRead | MTL::TextureUsageRenderTarget);
NS::SharedPtr<MTL::Texture> tex = NS::TransferPtr(device->newTexture(desc));
```

## Loading shaders from a metallib produced by Path A

```cpp
NS::SharedPtr<MTL::Library> lib = NS::TransferPtr(
    device->newLibrary(dispatch_data_create(metallibData, metallibSize, ...), &error)
);
NS::SharedPtr<MTL::Function> func = NS::TransferPtr(
    lib->newFunction(NS::String::string("vertexMain", NS::UTF8StringEncoding))
);
```

## Render pipelines and drawing

```cpp
MTL::RenderPipelineDescriptor* desc = MTL::RenderPipelineDescriptor::alloc()->init();
desc->setVertexFunction(vertexFunc);
desc->setFragmentFunction(fragmentFunc);
desc->colorAttachments()->object(0)->setPixelFormat(MTL::PixelFormatBGRA8Unorm);
NS::SharedPtr<MTL::RenderPipelineState> pso = NS::TransferPtr(
    device->newRenderPipelineState(desc, &error)
);

encoder->setRenderPipelineState(pso.get());
encoder->setVertexBuffer(vb.get(), 0, 0);
encoder->drawPrimitives(MTL::PrimitiveTypeTriangle, NS::UInteger(0), NS::UInteger(3));
encoder->endEncoding();
cmd->commit();
```

## Key points

- Shared and Managed behave alike on the M1 unified memory architecture
- In metal-cpp, use `NS::SharedPtr` to manage object lifetimes
- `alloc()->init()` objects require manual release or a SharedPtr wrapper
- If a shader fails to load, check the `&error` argument
