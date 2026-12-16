.PHONY: all build build-window run run-window evidence evidence-window clean

SHELL := /bin/bash

CXX := $(shell xcrun --sdk macosx --find clang++)
SDKROOT := $(shell xcrun --sdk macosx --show-sdk-path)
CXXFLAGS := -std=c++17 -Wall -Wextra -Wpedantic -Wno-gnu-anonymous-struct -Wno-nested-anon-types -Wno-c99-extensions -Wno-c++20-designator -stdlib=libc++ -isysroot $(SDKROOT) -I$(SDKROOT)/usr/include/c++/v1 -I/usr/local/include -O2
FRAMEWORKS := -framework Foundation -framework Metal -framework CoreGraphics
CXXFLAGS_WINDOW := -std=c++17 -Wall -Wextra -Wpedantic -Wno-c99-extensions -Wno-c++20-designator -stdlib=libc++ -fobjc-arc -isysroot $(SDKROOT) -I$(SDKROOT)/usr/include/c++/v1 -O2
FRAMEWORKS_WINDOW := -framework Foundation -framework Metal -framework CoreGraphics -framework AppKit -framework QuartzCore

METAL_CPP_DIR ?= $(HOME)/GraphicsExperiments/third_party/metal-cpp

TARGET := build/d4_basic_lighting
SOURCE := src/main.cpp
WINDOW_TARGET := build/d4_basic_lighting_window
WINDOW_SOURCE := src/window_main.mm
EVIDENCE_DIR := $(abspath ../../../docs/evidence)

PPM_OUT := out/basic_lighting.ppm
EVIDENCE_PPM := $(EVIDENCE_DIR)/P2.6-d4-basic-lighting.ppm
EVIDENCE_PNG := $(EVIDENCE_DIR)/P2.6-d4-basic-lighting.png
EVIDENCE_RUN := $(EVIDENCE_DIR)/P2.6-run.txt
EVIDENCE_META := $(EVIDENCE_DIR)/P2.6-meta.json
WINDOW_PPM_OUT := out/basic_lighting_window.ppm
WINDOW_EVIDENCE_PPM := $(EVIDENCE_DIR)/P2.6b-d4-rotating-window.ppm
WINDOW_EVIDENCE_PNG := $(EVIDENCE_DIR)/P2.6b-d4-rotating-window.png
WINDOW_EVIDENCE_RUN := $(EVIDENCE_DIR)/P2.6b-window.txt
WINDOW_EVIDENCE_META := $(EVIDENCE_DIR)/P2.6b-meta.json

all: build

build:
	@mkdir -p build out
	@if [ ! -f "$(METAL_CPP_DIR)/Metal/Metal.hpp" ]; then \
		echo "metal-cpp not found: $(METAL_CPP_DIR)"; \
		echo "Set METAL_CPP_DIR to the directory containing Metal.hpp."; \
		exit 1; \
	fi
	$(CXX) $(CXXFLAGS) -I"$(METAL_CPP_DIR)" $(SOURCE) -o $(TARGET) $(FRAMEWORKS)

build-window:
	@mkdir -p build out
	$(CXX) $(CXXFLAGS_WINDOW) $(WINDOW_SOURCE) -o $(WINDOW_TARGET) $(FRAMEWORKS_WINDOW)

run: build
	./$(TARGET)

run-window: build-window
	./$(WINDOW_TARGET)

evidence: build
	@mkdir -p $(EVIDENCE_DIR)
	@set -o pipefail; ./$(TARGET) 2>&1 | tee $(EVIDENCE_RUN)
	cp $(PPM_OUT) $(EVIDENCE_PPM)
	@python3 -c 'from pathlib import Path; ppm_path = Path("$(EVIDENCE_PPM)"); data = ppm_path.read_bytes(); newline1 = data.find(b"\n"); newline2 = data.find(b"\n", newline1 + 1); newline3 = data.find(b"\n", newline2 + 1); magic = data[:newline1].strip(); pixels = data[newline3 + 1:]; background = bytes((15, 20, 31)); non_background = sum(1 for i in range(0, len(pixels), 3) if pixels[i:i + 3] != background); assert magic == b"P6", "D4 evidence validation failed: PPM magic number is not P6"; assert non_background > 0, "D4 evidence validation failed: image contains only the background color"; print(f"D4 evidence validation passed: {non_background} non-background pixels")'
	sips -s format png $(EVIDENCE_PPM) --out $(EVIDENCE_PNG) >/dev/null 2>&1
	@printf '{\n  "task": "P2.6",\n  "demo": "D4",\n  "scene": "3D cube with Phong lighting (ambient+diffuse+specular), uniform buffer, depth testing, backface culling",\n  "shader_path": "hand-written MSL (compiled from source)",\n  "artifacts": ["docs/evidence/P2.6-d4-basic-lighting.ppm", "docs/evidence/P2.6-d4-basic-lighting.png", "docs/evidence/P2.6-run.txt"],\n  "notes": "Correct D4 implementation: Handwritten MSL replaces Path A to work around the DXIL mul limitation. Includes: uniform buffer (MVP+light+camera), 3D transformation matrices, depth testing (Depth32Float + CompareLess), backface culling (CullModeBack), 3D cube (36 vertices), Phong lighting (ambient/diffuse/specular)."\n}\n' > $(EVIDENCE_META)
	@echo "Validation evidence generated:"
	@echo "  $(EVIDENCE_PPM)"
	@echo "  $(EVIDENCE_PNG)"
	@echo "  $(EVIDENCE_RUN)"
	@echo "  $(EVIDENCE_META)"

evidence-window: build-window
	@mkdir -p $(EVIDENCE_DIR)
	@set -o pipefail; ./$(WINDOW_TARGET) --auto-close-seconds 3 --export-ppm $(WINDOW_PPM_OUT) 2>&1 | tee $(WINDOW_EVIDENCE_RUN)
	cp $(WINDOW_PPM_OUT) $(WINDOW_EVIDENCE_PPM)
	sips -s format png $(WINDOW_EVIDENCE_PPM) --out $(WINDOW_EVIDENCE_PNG) >/dev/null 2>&1
	@printf '{\n  "task": "P2.6b",\n  "demo": "D4Window",\n  "scene": "Real-time windowed preview of a rotating cube to verify continuous 3D transforms, depth testing, and Phong lighting in a local window",\n  "shader_path": "hand-written MSL (compiled from source)",\n  "artifacts": ["docs/evidence/P2.6b-window.txt", "docs/evidence/P2.6b-d4-rotating-window.ppm", "docs/evidence/P2.6b-d4-rotating-window.png"],\n  "notes": "The windowed and offscreen versions share the same cube data, matrix calculations, and lighting shaders. Rendering still uses a single sample, with anti-aliasing deferred to P2.7."\n}\n' > $(WINDOW_EVIDENCE_META)
	@echo "Windowed validation evidence generated:"
	@echo "  $(WINDOW_EVIDENCE_PPM)"
	@echo "  $(WINDOW_EVIDENCE_PNG)"
	@echo "  $(WINDOW_EVIDENCE_RUN)"
	@echo "  $(WINDOW_EVIDENCE_META)"

clean:
	rm -rf build out
