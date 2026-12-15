# libmetal_bridge — C++ Metal runtime bridging layer

> Phase 4 implementation. This module is a Metal runtime written in C++, exposed to C# calls through the C ABI.

## Module structure (planning)

```
libmetal_bridge/
├── CMakeLists.txt          # CMake build configuration
├── include/
│   └── metal_bridge.h      # C ABI Header file (P/Invoke interface)
├── src/
│   ├── MetalDevice.cpp     # MTLDevice Create, GPU Selection
│   ├── MetalQueue.cpp      # MTLCommandQueue Management
│   ├── MetalBuffer.cpp     # MTLBuffer (Managed/Private/Shared storage mode)
│   ├── MetalTexture.cpp    # MTLTexture + Maxwell→MTLPixelFormat mapping
│   ├── ShaderCompiler.cpp  # Slang API + libmetalirconverter calls + caching
│   ├── CommandMapper.cpp   # Maxwell state → Metal API Translation
│   └── Presenter.cpp       # CAMetalLayer, Chain Exchange Management
└── tests/
    └── test_device.cpp     # Device creation unit test
```

## Technology stack

- **Language**: C++17
- **Metal binding**: [metal-cpp](https://developer.apple.com/metal/cpp/)(Non ObjC/Swift)
- **Compile**: CMake + Apple Clang (CLT SDK)
- **shader compilation**: Slang API + libmetalirconverter (MSC runtime library)

## Key design decisions

- **ADR-001**: Use metal-cpp instead of Swift/ObjC, which makes it easier to interact with Rust/C# FFI
- **ADR-003**: C++/C# mixed architecture, C ABI serves as the bridge boundary
- **Storage mode**: M1 is the UMA architecture, and the behavior of Shared and Managed modes is the same

## Build

```bash
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build
```

## Dependencies

- Xcode Command Line Tools (including macOS SDK and Metal framework)
- metal-cpp header file (download from Apple)
- libmetalirconverter.dylib (installed with metal-shaderconverter 4.0)

## Reference

- [Apple Metal-CPP Documentation](https://developer.apple.com/metal/cpp/)
- [dxmt implementation reference](https://github.com/3Shain/dxmt) — 3Shain/dxmt v0.80
