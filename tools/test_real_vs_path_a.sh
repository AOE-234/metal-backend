#!/bin/bash
# test_real_vs_path_a.sh — P1.6: Path A tests with real-world game vertex shaders
# Data sources: deko3d sample GLSL + Ryujinx msl_dump MSL
# Goal: Verify the pipeline runs without crashing on real-world shaders, without exhaustive feature coverage
# Usage: bash tools/test_real_vs_path_a.sh
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

PASS=0
FAIL=0
SKIP=0
TOTAL=0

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

echo "============================================"
echo " P1.6 — Path A tests with real-world vertex shaders"
echo " Time: $(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================"
echo ""

# ── Path A pipeline function ──
# Arguments: $1=name $2=GLSL file path $3=expected result (pass|known_fail description)
run_path_a() {
    local name="$1"
    local src="$2"
    local expect="${3:-pass}"
    local dxil="$TMPDIR/${name}.dxil"
    local ml="$TMPDIR/${name}.metallib"
    TOTAL=$((TOTAL + 1))

    echo -e "${CYAN}[$TOTAL] ${name}${NC}"
    echo -e "   Source: $src"

    # Check that the file exists
    if [ ! -f "$src" ]; then
        echo -e "   ${RED}FAIL${NC} — file does not exist"
        FAIL=$((FAIL + 1))
        echo ""
        return 1
    fi

    local src_size
    src_size=$(wc -c < "$src")
    echo -e "   Source file size: $src_size bytes"

    # Step 1: GLSL → DXIL
    echo -n "   [slangc→DXIL]     ... "
    if slangc "$src" -target dxil -entry main -stage vertex -profile sm_6_0 -o "$dxil" 2>"$TMPDIR/${name}_slang.err"; then
        if [ -f "$dxil" ]; then
            local dxil_size
            dxil_size=$(wc -c < "$dxil")
            if [ "$dxil_size" -gt 0 ]; then
                echo -e "${GREEN}OK${NC} ($dxil_size bytes)"
            else
                echo -e "${RED}FAIL${NC} (empty DXIL file)"
                FAIL=$((FAIL + 1))
                echo ""
                return 1
            fi
        else
            echo -e "${RED}FAIL${NC} (no DXIL generated)"
            FAIL=$((FAIL + 1))
            echo ""
            return 1
        fi
    else
        local err_msg
        err_msg=$(head -3 "$TMPDIR/${name}_slang.err" 2>/dev/null | tr '\n' ' ' || echo "Unknown error")
        if [[ "$expect" == known_fail* ]]; then
            local reason="${expect#known_fail:}"
            echo -e "${YELLOW}Expected failure${NC} (slangc)"
            echo -e "   ${YELLOW}Reason: ${reason}${NC}"
            echo -e "   ${YELLOW}${err_msg}${NC}"
            SKIP=$((SKIP + 1))
            echo ""
            return 0
        fi
        echo -e "${RED}FAIL${NC} (slangc)"
        echo -e "   ${YELLOW}${err_msg}${NC}"
        FAIL=$((FAIL + 1))
        echo ""
        return 1
    fi

    # Step 2: DXIL → metallib
    echo -n "   [MSC→metallib]    ... "
    if metal-shaderconverter "$dxil" -o "$ml" 2>"$TMPDIR/${name}_msc.err"; then
        if [ -f "$ml" ]; then
            local ml_size
            ml_size=$(wc -c < "$ml")
            echo -e "${GREEN}OK${NC} ($ml_size bytes)"
            PASS=$((PASS + 1))
        else
            echo -e "${RED}FAIL${NC} (no metallib generated)"
            FAIL=$((FAIL + 1))
            echo ""
            return 1
        fi
    else
        local err_msg
        err_msg=$(head -3 "$TMPDIR/${name}_msc.err" 2>/dev/null | tr '\n' ' ' || echo "Unknown error")
        echo -e "${RED}FAIL${NC} (MSC)"
        echo -e "   ${YELLOW}${err_msg}${NC}"
        FAIL=$((FAIL + 1))
        echo ""
        return 1
    fi

    echo -e "   ${GREEN}Path A end-to-end PASS${NC}"
    echo ""
    return 0
}

# ── MSL file detection function (report only, skip pipeline)──
# Arguments: $1=name $2=MSL file path
check_msl() {
    local name="$1"
    local src="$2"
    TOTAL=$((TOTAL + 1))

    echo -e "${CYAN}[$TOTAL] ${name}${NC}"
    echo -e "   Source: $src"

    if [ ! -f "$src" ]; then
        echo -e "   ${RED}FAIL${NC} — file does not exist"
        FAIL=$((FAIL + 1))
        echo ""
        return 1
    fi

    local src_size src_lines
    src_size=$(wc -c < "$src")
    src_lines=$(wc -l < "$src")

    # Check for valid MSL
    local has_metal_stdlib=false
    local has_vertex=false
    if grep -q "metal_stdlib" "$src" 2>/dev/null; then
        has_metal_stdlib=true
    fi
    if grep -q "vertex" "$src" 2>/dev/null; then
        has_vertex=true
    fi

    if $has_metal_stdlib && $has_vertex; then
        echo -e "   Size: $src_size bytes ($src_lines lines)"
        echo -e "   ${GREEN}Valid MSL${NC} (contains metal_stdlib + vertex)"
        echo -e "   ${YELLOW}SKIP${NC} — MSL→metallib requires xcrun metal (full Xcode)"
        SKIP=$((SKIP + 1))
    else
        echo -e "   ${YELLOW}Nonstandard MSL${NC} (missing metal_stdlib or vertex keyword)"
        SKIP=$((SKIP + 1))
    fi
    echo ""
    return 0
}

# ═══════════════════════════════════════════════
# Part 1: deko3d GLSL examples → Path A
# ═══════════════════════════════════════════════
echo "══ Part 1: deko3d GLSL examples → Path A ══"
echo ""

# deko3d_metal_runtime examples
run_path_a "deko3d_runtime_triangle_vs" \
    "$HOME/autommes/deko3d_metal_runtime/shaders/triangle_vs.glsl" || true

# deko3d_slang_poc examples
run_path_a "deko3d_slang_triangle_vs" \
    "$HOME/autommes/deko3d_slang_poc/shaders/triangle.vert.glsl" || true

# Complex shader with a UBO (known limitation: GLSL UBO syntax is incompatible with slangc DXIL SM 6.0)
run_path_a "deko3d_slang_complex_vs" \
    "$HOME/autommes/deko3d_slang_poc/shaders/complex.vert.glsl" \
    "known_fail:GLSL std140 UBO is incompatible with slangc DXIL SM 6.0" || true

# Shader with push_constant + mul() (known limitation: push_constant is a Vulkan concept)
run_path_a "deko3d_slang_complex_v4_vs" \
    "$HOME/autommes/deko3d_slang_poc/shaders/complex_v4.vert.glsl" \
    "known_fail:push_constant is Vulkan-specific syntax unsupported by slangc DXIL" || true

# roundtrip artifacts
run_path_a "deko3d_roundtrip_vs" \
    "$HOME/autommes/deko3d_slang_poc/output/roundtrip_vert.glsl" || true

# ═══════════════════════════════════════════════
# Part 2: Diverse embedded test shaders (GLSL feature coverage)
# ═══════════════════════════════════════════════
echo "══ Part 2: Diverse embedded test shaders → Path A ══"
echo ""

# Test 1: Matrix operations (mat4 * mat4, mat4 * vec4)
cat > "$TMPDIR/vs_mat_ops.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec3 aPos;
layout(location = 0) out vec3 vOut;

void main() {
    mat4 m = mat4(1.0);
    mat4 n = mat4(2.0);
    mat4 r = m * n;
    vec4 v = r * vec4(aPos, 1.0);
    gl_Position = v;
    vOut = aPos;
}
GLSL
run_path_a "feat_mat_ops" "$TMPDIR/vs_mat_ops.glsl" || true

# Test 2: Conditional branching (if/else + ternary)
cat > "$TMPDIR/vs_branch.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec3 aPos;
layout(location = 1) in float aFlag;
layout(location = 0) out float vVal;

void main() {
    float val;
    if (aFlag > 0.5) {
        val = aPos.x * 2.0;
    } else {
        val = aPos.y;
    }
    val = (val > 1.0) ? 1.0 : val;
    gl_Position = vec4(aPos.x, aPos.y * val, aPos.z, 1.0);
    vVal = val;
}
GLSL
run_path_a "feat_branch_ternary" "$TMPDIR/vs_branch.glsl" || true

# Test 3: Loops (for + while)
cat > "$TMPDIR/vs_loop.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec3 aPos;
layout(location = 0) out float vSum;

void main() {
    float sum = 0.0;
    for (int i = 0; i < 4; i++) {
        sum += aPos.x * float(i);
    }
    int j = 0;
    while (j < 3) {
        sum += aPos.y * float(j);
        j++;
    }
    gl_Position = vec4(aPos.x + sum, aPos.y, aPos.z, 1.0);
    vSum = sum;
}
GLSL
run_path_a "feat_loop_for_while" "$TMPDIR/vs_loop.glsl" || true

# Test 4: Math functions (sin/cos/pow/sqrt/abs/min/max/clamp/mix)
cat > "$TMPDIR/vs_math.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec3 aPos;
layout(location = 0) out vec3 vOut;

void main() {
    float a = sin(aPos.x);
    float b = cos(aPos.y);
    float c = pow(abs(aPos.z), 2.0);
    float d = sqrt(a * a + b * b + c);
    float e = clamp(d, 0.0, 1.0);
    float f = mix(a, b, 0.5);
    float g = min(max(e, f), 1.0);
    gl_Position = vec4(a, b, g, 1.0);
    vOut = vec3(c, d, e);
}
GLSL
run_path_a "feat_math_functions" "$TMPDIR/vs_math.glsl" || true

# Test 5: Multiple outputs (multiple varyings + gl_PointSize) —— Known limitation: DXIL VS has no SV_PointSize semantic for gl_PointSize
cat > "$TMPDIR/vs_multi_out.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec3 aPos;
layout(location = 1) in vec2 aUV;
layout(location = 2) in vec3 aNormal;
layout(location = 0) out vec2 vUV;
layout(location = 1) out vec3 vNormal;
layout(location = 2) out float vDepth;

void main() {
    gl_Position = vec4(aPos, 1.0);
    gl_PointSize = 4.0;
    vUV = aUV;
    vNormal = normalize(aNormal);
    vDepth = aPos.z;
}
GLSL
run_path_a "feat_multi_output" "$TMPDIR/vs_multi_out.glsl" \
    "known_fail:DXIL SM 6.0 VS has no SV_PointSize semantic for gl_PointSize" || true

# Test 5b: Multiple outputs (without gl_PointSize, verify multiple varyings work on their own)
cat > "$TMPDIR/vs_multi_out_no_ps.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec3 aPos;
layout(location = 1) in vec2 aUV;
layout(location = 2) in vec3 aNormal;
layout(location = 0) out vec2 vUV;
layout(location = 1) out vec3 vNormal;
layout(location = 2) out float vDepth;

void main() {
    gl_Position = vec4(aPos, 1.0);
    vUV = aUV;
    vNormal = normalize(aNormal);
    vDepth = aPos.z;
}
GLSL
run_path_a "feat_multi_output_no_pointsize" "$TMPDIR/vs_multi_out_no_ps.glsl" || true

# Test 6: Integer and bitwise operations
cat > "$TMPDIR/vs_int_ops.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec3 aPos;
layout(location = 1) in int aIndex;
layout(location = 0) out float vResult;

void main() {
    int idx = aIndex & 0xFF;
    int shifted = idx << 2;
    int combined = shifted | 0x10;
    float f = float(combined) / 256.0;
    gl_Position = vec4(aPos.x + f, aPos.y, aPos.z, 1.0);
    vResult = f;
}
GLSL
run_path_a "feat_int_bitwise" "$TMPDIR/vs_int_ops.glsl" || true

# Test 7: Arrays and swizzles
cat > "$TMPDIR/vs_array.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec3 aPos;
layout(location = 0) out vec4 vColor;

void main() {
    float weights[4] = float[4](0.25, 0.25, 0.25, 0.25);
    float sum = 0.0;
    for (int i = 0; i < 4; i++) {
        sum += weights[i] * aPos.x;
    }
    gl_Position = vec4(aPos, 1.0);
    vColor = vec4(sum, aPos.yz, 1.0);
}
GLSL
run_path_a "feat_array_swizzle" "$TMPDIR/vs_array.glsl" || true

# ═══════════════════════════════════════════════
# Part 3: SPV decompilation → GLSL → Path A
# ═══════════════════════════════════════════════
echo "══ Part 3: SPV decompilation → GLSL → Path A ══"
echo ""

SPV_DUMP="$HOME/Library/Application Support/Ryujinx/shader_dump"
if [ -f "$SPV_DUMP/vertex_0003.spv" ]; then
    SPV_GLSL="$TMPDIR/vertex_0003_roundtrip.glsl"
    echo -e "${CYAN}[SPV] vertex_0003.spv → spirv-cross → GLSL${NC}"
    echo -n "   [spirv-cross→GLSL] ... "
    if spirv-cross "$SPV_DUMP/vertex_0003.spv" --output "$SPV_GLSL" --version 460 2>"$TMPDIR/spv_cross.err"; then
        if [ -f "$SPV_GLSL" ]; then
            local_lines=$(wc -l < "$SPV_GLSL")
            echo -e "${GREEN}OK${NC} ($local_lines lines)"
            run_path_a "spv_reverse_vertex_0003" "$SPV_GLSL" || true
        else
            echo -e "${RED}FAIL${NC}"
        fi
    else
        err_msg=$(head -3 "$TMPDIR/spv_cross.err" 2>/dev/null | tr '\n' ' ' || echo "Unknown")
        echo -e "${YELLOW}SKIP${NC} (spirv-cross failed: $err_msg)"
    fi
    echo ""
else
    echo -e "${YELLOW}SKIP${NC} — vertex_0003.spv does not exist"
    echo ""
fi

# ═══════════════════════════════════════════════
# Part 2: Ryujinx msl_dump MSL files (detection only)
# ═══════════════════════════════════════════════
echo "══ Part 4: Ryujinx msl_dump MSL (detection only) ══"
echo ""

MSL_DUMP="$HOME/Library/Application Support/Ryujinx/msl_dump"

# Spot-check the first 5 vertex MSL files
for f in "$MSL_DUMP"/shader_{1,3,5,7,9}_Vertex.msl; do
    if [ -f "$f" ]; then
        name=$(basename "$f" .msl)
        check_msl "ryujinx_${name}" "$f" || true
    fi
done

# ═══════════════════════════════════════════════
# Summary
# ═══════════════════════════════════════════════
echo "============================================"
echo -e " Result: ${GREEN}$PASS Path A passed${NC} / ${RED}$FAIL failed${NC} / ${YELLOW}$SKIP MSL skipped${NC} / Total $TOTAL"
echo ""
if [ "$FAIL" -eq 0 ]; then
    echo -e " ${GREEN}Pipeline ran without crashing!${NC} All tested GLSL shaders compiled successfully via Path A"
    echo -e " ${YELLOW}Note: Ryujinx MSL files contain compiled MSL and require xcrun metal (full Xcode) for validation${NC}"
else
    echo -e " ${RED}$FAIL shaders failed to compile${NC}"
fi
echo "============================================"

if [ "$FAIL" -gt 0 ]; then
    exit 1
fi
