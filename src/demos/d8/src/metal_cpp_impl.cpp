// metal-cpp / IR runtime symbol generation file
// This file generates PRIVATE_IMPLEMENTATION symbols shared by the offscreen and windowed executables
// IR_RUNTIME_METALCPP is already defined globally via CXXFLAGS
#define NS_PRIVATE_IMPLEMENTATION
#define MTL_PRIVATE_IMPLEMENTATION
#define IR_PRIVATE_IMPLEMENTATION

#include <Foundation/Foundation.hpp>
#include <Metal/Metal.hpp>
#include <metal_irconverter_runtime/metal_irconverter_runtime.h>
