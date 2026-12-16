#!/bin/bash
# test_glslang_spirv.sh — Path C SPIR-V validation: GLSL → SPIR-V → validation → optimization
# Verify the glslangValidator + SPIRV-Tools SPIR-V pipeline
# Usage: bash tools/test_glslang_spirv.sh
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

# Vertex shader: Pass through position + texture coordinates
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

# Fragment shader: Texture sampling + simple brightness adjustment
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
echo " Path C SPIR-V validation — glslangValidator + SPIRV-Tools"
echo " Time: $(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================"
echo ""

# ── Compilation function ──
# Compile a single shader: GLSL → SPIR-V → validation → optimization
# Arguments: $1=name $2=source file $3=stage(vert/frag)
compile_shader() {
    local name="$1"
    local src="$2"
    local stage="$3"
    local spv="$TMPDIR/${name}.spv"
    local opt_spv="$TMPDIR/${name}_opt.spv"

    echo "── ${name} (${stage}) ──"

    # Step 1: GLSL → SPIR-V (glslangValidator)
    echo -n "  [glslangValidator] ... "
    if glslangValidator -V "$src" -o "$spv" 2>"$TMPDIR/${name}_glslang.err"; then
        if [ -f "$spv" ]; then
            local spv_size
            spv_size=$(wc -c < "$spv")
            if [ "$spv_size" -gt 0 ]; then
                echo -e "${GREEN}OK${NC} ($spv_size bytes)"
                PASS=$((PASS + 1))
            else
                echo -e "${RED}FAIL${NC} (empty SPIR-V file)"
                FAIL=$((FAIL + 1))
                return 1
            fi
        else
            echo -e "${RED}FAIL${NC} (no SPIR-V file generated)"
            FAIL=$((FAIL + 1))
            return 1
        fi
    else
        local err_msg
        err_msg=$(head -5 "$TMPDIR/${name}_glslang.err" 2>/dev/null || echo "Unknown error")
        echo -e "${RED}FAIL${NC} (glslangValidator compilation failed)"
        echo -e "    ${YELLOW}${err_msg}${NC}"
        FAIL=$((FAIL + 1))
        return 1
    fi

    # Step 2: SPIR-V validation (spirv-val)
    echo -n "  [spirv-val]        ... "
    if spirv-val "$spv" 2>"$TMPDIR/${name}_val.err"; then
        echo -e "${GREEN}OK${NC} (validation passed)"
        PASS=$((PASS + 1))
    else
        local err_msg
        err_msg=$(head -3 "$TMPDIR/${name}_val.err" 2>/dev/null || echo "Unknown error")
        echo -e "${RED}FAIL${NC} (SPIR-V validation failed)"
        echo -e "    ${YELLOW}${err_msg}${NC}"
        FAIL=$((FAIL + 1))
        return 1
    fi

    # Step 3: SPIR-V optimization (spirv-opt -O)
    echo -n "  [spirv-opt]        ... "
    if spirv-opt -O "$spv" -o "$opt_spv" 2>"$TMPDIR/${name}_opt.err"; then
        if [ -f "$opt_spv" ]; then
            local opt_size
            opt_size=$(wc -c < "$opt_spv")
            local spv_size
            spv_size=$(wc -c < "$spv")
            echo -e "${GREEN}OK${NC} ($spv_size → $opt_size bytes)"
            PASS=$((PASS + 1))
        else
            echo -e "${RED}FAIL${NC} (no optimized SPIR-V generated)"
            FAIL=$((FAIL + 1))
            return 1
        fi
    else
        local err_msg
        err_msg=$(head -3 "$TMPDIR/${name}_opt.err" 2>/dev/null || echo "Unknown error")
        echo -e "${RED}FAIL${NC} (spirv-opt optimization failed)"
        echo -e "    ${YELLOW}${err_msg}${NC}"
        FAIL=$((FAIL + 1))
        return 1
    fi

    # Step 4: Validate optimized SPIR-V
    echo -n "  [spirv-val opt]    ... "
    if spirv-val "$opt_spv" 2>"$TMPDIR/${name}_val_opt.err"; then
        echo -e "${GREEN}OK${NC} (post-optimization validation passed)"
        PASS=$((PASS + 1))
    else
        local err_msg
        err_msg=$(head -3 "$TMPDIR/${name}_val_opt.err" 2>/dev/null || echo "Unknown error")
        echo -e "${RED}FAIL${NC} (post-optimization SPIR-V validation failed)"
        echo -e "    ${YELLOW}${err_msg}${NC}"
        FAIL=$((FAIL + 1))
        return 1
    fi

    echo ""
    return 0
}

# ── Run compilation ──
compile_shader "vertex" "$TMPDIR/vertex.vert.glsl" "vert"
compile_shader "fragment" "$TMPDIR/fragment.frag.glsl" "frag"

# ── Summary ──
echo "============================================"
if [ "$FAIL" -eq 0 ]; then
    echo -e " Result: ${GREEN}All passed ($PASS/$PASS)${NC}"
    echo -e " Path C SPIR-V validation ${GREEN}PASS${NC}"
else
    echo -e " Result: ${GREEN}$PASS passed${NC} / ${RED}$FAIL failed${NC}"
    echo -e " Path C SPIR-V validation ${RED}FAIL${NC}"
fi
echo "============================================"

if [ "$FAIL" -gt 0 ]; then
    exit 1
fi
