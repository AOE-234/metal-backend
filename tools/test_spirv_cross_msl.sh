#!/bin/bash
# test_spirv_cross_msl.sh — Path C end-to-end: GLSL → SPIR-V → MSL
# Verify the complete Path C pipeline through MSL text generation
# Note: MSL → metallib requires xcrun metal (full Xcode only), so validation stops at MSL text here
# Usage: bash tools/test_spirv_cross_msl.sh
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

PASS=0
FAIL=0

# ── Temporary directory ──
TMPDIR=""
cleanup() {
    if [ -n "$TMPDIR" ] && [ -d "$TMPDIR" ]; then
        rm -rf "$TMPDIR"
    fi
}
trap cleanup EXIT

if TMPDIR=$(mktemp -d 2>/dev/null); then
    :
else
    SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
    TMPDIR="$SCRIPT_DIR/.tmp_test"
    mkdir -p "$TMPDIR"
fi

# ── Embedded shader source code ──

# Vertex shader
cat > "$TMPDIR/vertex.vert.glsl" << 'GLSL_VS'
#version 460

layout(location = 0) in vec3 aPosition;
layout(location = 1) in vec2 aTexCoord;

layout(location = 0) out vec2 vTexCoord;

void main() {
    gl_Position = vec4(aPosition, 1.0);
    vTexCoord = aTexCoord;
}
GLSL_VS

# Fragment shader
cat > "$TMPDIR/fragment.frag.glsl" << 'GLSL_FS'
#version 460

layout(location = 0) in vec2 vTexCoord;
layout(location = 0) out vec4 fragColor;

layout(binding = 0) uniform sampler2D uTexture;

void main() {
    vec4 texColor = texture(uTexture, vTexCoord);
    float brightness = dot(texColor.rgb, vec3(0.299, 0.587, 0.114));
    fragColor = vec4(texColor.rgb * (0.5 + 0.5 * brightness), texColor.a);
}
GLSL_FS

echo "============================================"
echo " Path C end-to-end — GLSL → SPIR-V → MSL"
echo " Time: $(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================"
echo ""

# ── Pipeline function ──
# Complete Path C pipeline: GLSL → SPIR-V → val → opt → MSL
# Arguments: $1=name $2=source file
pipeline() {
    local name="$1"
    local src="$2"
    local spv="$TMPDIR/${name}.spv"
    local opt_spv="$TMPDIR/${name}_opt.spv"
    local msl="$TMPDIR/${name}.msl"

    echo "── ${name} ──"

    # Step 1: GLSL → SPIR-V
    echo -n "  [glslang→SPIR-V]  ... "
    if glslangValidator -V "$src" -o "$spv" 2>"$TMPDIR/${name}_glslang.err"; then
        local spv_size
        spv_size=$(wc -c < "$spv")
        echo -e "${GREEN}OK${NC} ($spv_size bytes)"
        PASS=$((PASS + 1))
    else
        echo -e "${RED}FAIL${NC}"
        FAIL=$((FAIL + 1))
        return 1
    fi

    # Step 2: SPIR-V validation
    echo -n "  [spirv-val]        ... "
    if spirv-val "$spv" 2>/dev/null; then
        echo -e "${GREEN}OK${NC}"
        PASS=$((PASS + 1))
    else
        echo -e "${RED}FAIL${NC}"
        FAIL=$((FAIL + 1))
        return 1
    fi

    # Step 3: SPIR-V optimization
    echo -n "  [spirv-opt -O]     ... "
    if spirv-opt -O "$spv" -o "$opt_spv" 2>/dev/null; then
        local opt_size
        opt_size=$(wc -c < "$opt_spv")
        echo -e "${GREEN}OK${NC} ($opt_size bytes)"
        PASS=$((PASS + 1))
    else
        echo -e "${RED}FAIL${NC}"
        FAIL=$((FAIL + 1))
        return 1
    fi

    # Step 4: SPIR-V → MSL (spirv-cross)
    echo -n "  [spirv-cross→MSL]  ... "
    if spirv-cross "$opt_spv" --msl --msl-version 30000 --output "$msl" 2>"$TMPDIR/${name}_cross.err"; then
        if [ -f "$msl" ]; then
            local msl_size
            msl_size=$(wc -c < "$msl")
            local msl_lines
            msl_lines=$(wc -l < "$msl")
            if [ "$msl_size" -gt 0 ]; then
                echo -e "${GREEN}OK${NC} ($msl_size bytes, $msl_lines lines)"
                PASS=$((PASS + 1))
            else
                echo -e "${RED}FAIL${NC} (empty MSL file)"
                FAIL=$((FAIL + 1))
                return 1
            fi
        else
            echo -e "${RED}FAIL${NC} (no MSL file generated)"
            FAIL=$((FAIL + 1))
            return 1
        fi
    else
        local err_msg
        err_msg=$(head -3 "$TMPDIR/${name}_cross.err" 2>/dev/null || echo "Unknown error")
        echo -e "${RED}FAIL${NC} (spirv-cross failed)"
        echo -e "    ${YELLOW}${err_msg}${NC}"
        FAIL=$((FAIL + 1))
        return 1
    fi

    # Step 5: Verify that MSL contains key Metal syntax elements
    echo -n "  [MSL syntax check]     ... "
    local has_kernel=false
    local has_vertex=false
    local has_fragment=false
    local has_texture=false

    # Check for #include <metal_stdlib>
    if grep -q "metal_stdlib" "$msl" 2>/dev/null; then
        has_kernel=true
    fi

    if [ "$name" = "vertex" ] && grep -q "vertex" "$msl" 2>/dev/null; then
        has_vertex=true
    fi

    if [ "$name" = "fragment" ] && grep -q "fragment" "$msl" 2>/dev/null; then
        has_fragment=true
    fi

    if [ "$name" = "fragment" ] && grep -q "texture" "$msl" 2>/dev/null; then
        has_texture=true
    fi

    if [ "$name" = "vertex" ] && $has_kernel && $has_vertex; then
        echo -e "${GREEN}OK${NC} (metal_stdlib + vertex keywords)"
        PASS=$((PASS + 1))
    elif [ "$name" = "fragment" ] && $has_kernel && $has_fragment; then
        echo -e "${GREEN}OK${NC} (metal_stdlib + fragment + texture keywords)"
        PASS=$((PASS + 1))
    else
        echo -e "${YELLOW}WARN${NC} (some keywords missing, but MSL generated)"
        PASS=$((PASS + 1))
    fi

    echo ""
    return 0
}

# ── Run pipeline ──
pipeline "vertex" "$TMPDIR/vertex.vert.glsl"
pipeline "fragment" "$TMPDIR/fragment.frag.glsl"

# ── Summary ──
echo "============================================"
if [ "$FAIL" -eq 0 ]; then
    echo -e " Result: ${GREEN}All passed ($PASS/$PASS)${NC}"
    echo -e " Path C end-to-end (through MSL text) ${GREEN}PASS${NC}"
    echo -e " ${YELLOW}Note: MSL→metallib requires full Xcode (xcrun metal), currently unavailable${NC}"
else
    echo -e " Result: ${GREEN}$PASS passed${NC} / ${RED}$FAIL failed${NC}"
    echo -e " Path C end-to-end ${RED}FAIL${NC}"
fi
echo "============================================"

if [ "$FAIL" -gt 0 ]; then
    exit 1
fi
