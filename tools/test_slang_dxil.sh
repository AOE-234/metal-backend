#!/bin/bash
# test_slang_dxil.sh — Path A end-to-end validation: GLSL → DXIL → metallib
# Verify the complete Slang compiler + Metal Shader Converter pipeline
# Usage: bash tools/test_slang_dxil.sh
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

# Prefer mktemp, fall back to .tmp_test in the script directory on failure
if TMPDIR=$(mktemp -d 2>/dev/null); then
    :
else
    SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
    TMPDIR="$SCRIPT_DIR/.tmp_test"
    mkdir -p "$TMPDIR"
fi

# ── Embedded shader source code ──

# Vertex shader: Pass through position + texture coordinates
# Note: GLSL 460 UBO syntax is not fully compatible with DXIL SM 6.0, so use simplified syntax here
cat > "$TMPDIR/vertex.glsl" << 'GLSL_VS'
#version 460

layout(location = 0) in vec3 aPosition;
layout(location = 1) in vec2 aTexCoord;

layout(location = 0) out vec2 vTexCoord;

void main() {
    gl_Position = vec4(aPosition, 1.0);
    vTexCoord = aTexCoord;
}
GLSL_VS

# Fragment shader: Texture sampling + simple brightness adjustment
cat > "$TMPDIR/fragment.glsl" << 'GLSL_FS'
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
echo " Path A end-to-end validation — Slang→DXIL→MSC→metallib"
echo " Time: $(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================"
echo ""

# ── Compilation function ──
# Compile a single shader: GLSL → DXIL → metallib
# Arguments: $1=name $2=source file $3=stage(vertex/fragment)
compile_shader() {
    local name="$1"
    local src="$2"
    local stage="$3"
    local dxil="$TMPDIR/${name}.dxil"
    local metallib="$TMPDIR/${name}.metallib"

    echo "── ${name} (${stage}) ──"

    # Step 1: GLSL → DXIL (Slang)
    echo -n "  [Slang→DXIL]    ... "
    if slangc "$src" -target dxil -entry main -stage "$stage" -profile sm_6_0 -o "$dxil" 2>"$TMPDIR/${name}_slang.err"; then
        if [ -f "$dxil" ]; then
            local dxil_size
            dxil_size=$(wc -c < "$dxil")
            if [ "$dxil_size" -gt 0 ]; then
                echo -e "${GREEN}OK${NC} ($dxil_size bytes)"
                PASS=$((PASS + 1))
            else
                echo -e "${RED}FAIL${NC} (empty DXIL file)"
                FAIL=$((FAIL + 1))
                return 1
            fi
        else
            echo -e "${RED}FAIL${NC} (no DXIL file generated)"
            FAIL=$((FAIL + 1))
            return 1
        fi
    else
        local err_msg
        err_msg=$(head -3 "$TMPDIR/${name}_slang.err" 2>/dev/null || echo "Unknown error")
        echo -e "${RED}FAIL${NC} (slangc compilation failed)"
        echo -e "    ${YELLOW}${err_msg}${NC}"
        FAIL=$((FAIL + 1))
        return 1
    fi

    # Step 2: DXIL → metallib (Metal Shader Converter)
    echo -n "  [MSC→metallib]  ... "
    if metal-shaderconverter "$dxil" -o "$metallib" 2>"$TMPDIR/${name}_msc.err"; then
        if [ -f "$metallib" ]; then
            local metal_size
            metal_size=$(wc -c < "$metallib")
            if [ "$metal_size" -gt 0 ]; then
                local dxil_size
                dxil_size=$(wc -c < "$dxil")
                if [ "$metal_size" -gt "$dxil_size" ]; then
                    echo -e "${GREEN}OK${NC} ($dxil_size → $metal_size bytes)"
                    PASS=$((PASS + 1))
                else
                    echo -e "${RED}FAIL${NC} (metallib no larger than DXIL: $metal_size ≤ $dxil_size)"
                    FAIL=$((FAIL + 1))
                    return 1
                fi
            else
                echo -e "${RED}FAIL${NC} (empty metallib file)"
                FAIL=$((FAIL + 1))
                return 1
            fi
        else
            echo -e "${RED}FAIL${NC} (no metallib file generated)"
            FAIL=$((FAIL + 1))
            return 1
        fi
    else
        local err_msg
        err_msg=$(head -3 "$TMPDIR/${name}_msc.err" 2>/dev/null || echo "Unknown error")
        echo -e "${RED}FAIL${NC} (MSC conversion failed)"
        echo -e "    ${YELLOW}${err_msg}${NC}"
        FAIL=$((FAIL + 1))
        return 1
    fi

    echo ""
    return 0
}

# ── Run compilation ──
compile_shader "vertex" "$TMPDIR/vertex.glsl" "vertex"
compile_shader "fragment" "$TMPDIR/fragment.glsl" "fragment"

# ── Summary ──
echo "============================================"
if [ "$FAIL" -eq 0 ]; then
    echo -e " Result: ${GREEN}All passed ($PASS/$PASS)${NC}"
    echo -e " Path A end-to-end validation ${GREEN}PASS${NC}"
else
    echo -e " Result: ${GREEN}$PASS passed${NC} / ${RED}$FAIL failed${NC}"
    echo -e " Path A end-to-end validation ${RED}FAIL${NC}"
fi
echo "============================================"

if [ "$FAIL" -gt 0 ]; then
    exit 1
fi
