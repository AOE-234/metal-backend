#!/bin/bash
# test_real_fs_path_a.sh — P1.7: Path A tests with real-world game fragment shaders
# Data sources: deko3d fragment GLSL + native Slang fragment samples + Ryujinx Fragment MSL
# Goal: Verify the Path A fragment pipeline runs without crashing, without exhaustive feature coverage
# Usage: bash tools/test_real_fs_path_a.sh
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
echo " P1.7 — Path A tests with real-world fragment shaders"
echo " Time: $(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================"
echo ""

# ── Path A pipeline function ──
# Arguments: $1=name $2=source file path $3=source type(glsl|slang)
run_path_a() {
    local name="$1"
    local src="$2"
    local kind="${3:-glsl}"
    local dxil="$TMPDIR/${name}.dxil"
    local ml="$TMPDIR/${name}.metallib"
    TOTAL=$((TOTAL + 1))

    echo -e "${CYAN}[$TOTAL] ${name}${NC}"
    echo -e "   Source: $src"
    echo -e "   Type: $kind"

    if [ ! -f "$src" ]; then
        echo -e "   ${RED}FAIL${NC} — file does not exist"
        FAIL=$((FAIL + 1))
        echo ""
        return 1
    fi

    local src_size
    src_size=$(wc -c < "$src")
    echo -e "   Source file size: $src_size bytes"

    # The fragment stage requires ps_6_0. With sm_6_0, slangc returns 0 but produces no DXIL for some simple fragment shaders.
    echo -n "   [slangc→DXIL]     ... "
    if slangc "$src" -target dxil -entry main -stage fragment -profile ps_6_0 -o "$dxil" 2>"$TMPDIR/${name}_slang.err"; then
        if [ -s "$dxil" ]; then
            local dxil_size
            dxil_size=$(wc -c < "$dxil")
            echo -e "${GREEN}OK${NC} ($dxil_size bytes)"
            if [ -s "$TMPDIR/${name}_slang.err" ]; then
                local warn_msg
                warn_msg=$(head -1 "$TMPDIR/${name}_slang.err" | tr '\n' ' ')
                echo -e "   ${YELLOW}slangc warning: $warn_msg${NC}"
            fi
        else
            echo -e "${RED}FAIL${NC} (DXIL missing or empty)"
            FAIL=$((FAIL + 1))
            echo ""
            return 1
        fi
    else
        local err_msg
        err_msg=$(head -3 "$TMPDIR/${name}_slang.err" 2>/dev/null | tr '\n' ' ' || echo "Unknown error")
        echo -e "${RED}FAIL${NC} (slangc)"
        echo -e "   ${YELLOW}${err_msg}${NC}"
        FAIL=$((FAIL + 1))
        echo ""
        return 1
    fi

    echo -n "   [MSC→metallib]    ... "
    if metal-shaderconverter "$dxil" -o "$ml" 2>"$TMPDIR/${name}_msc.err"; then
        if [ -s "$ml" ]; then
            local dxil_size ml_size
            dxil_size=$(wc -c < "$dxil")
            ml_size=$(wc -c < "$ml")
            if [ "$ml_size" -gt "$dxil_size" ]; then
                echo -e "${GREEN}OK${NC} ($dxil_size → $ml_size bytes)"
                PASS=$((PASS + 1))
            else
                echo -e "${RED}FAIL${NC} (metallib no larger than DXIL: $ml_size ≤ $dxil_size)"
                FAIL=$((FAIL + 1))
                echo ""
                return 1
            fi
        else
            echo -e "${RED}FAIL${NC} (metallib missing or empty)"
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

# ── MSL file detection function (report only, skip Path A)──
# Arguments: $1=name $2=MSL file path
check_fragment_msl() {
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

    local has_metal_stdlib=false
    local has_fragment=false
    if grep -q "metal_stdlib" "$src" 2>/dev/null; then
        has_metal_stdlib=true
    fi
    if grep -q "fragment" "$src" 2>/dev/null; then
        has_fragment=true
    fi

    if $has_metal_stdlib && $has_fragment; then
        echo -e "   Size: $src_size bytes ($src_lines lines)"
        echo -e "   ${GREEN}Valid MSL${NC} (contains metal_stdlib + fragment)"
        echo -e "   ${YELLOW}SKIP${NC} — MSL→metallib requires xcrun metal (full Xcode)"
        SKIP=$((SKIP + 1))
    else
        echo -e "   ${YELLOW}Nonstandard Fragment MSL${NC} (missing metal_stdlib or fragment keyword)"
        SKIP=$((SKIP + 1))
    fi
    echo ""
    return 0
}

echo "══ Part 1: deko3d GLSL fragment samples → Path A ══"
echo ""

run_path_a "deko3d_runtime_triangle_fs" \
    "$HOME/autommes/deko3d_metal_runtime/shaders/triangle_fs.glsl" "glsl" || true

run_path_a "deko3d_slang_triangle_fs" \
    "$HOME/autommes/deko3d_slang_poc/shaders/triangle.frag.glsl" "glsl" || true

run_path_a "deko3d_roundtrip_fs" \
    "$HOME/autommes/deko3d_slang_poc/output/roundtrip_frag.glsl" "glsl" || true

echo "══ Part 2: Real-world native Slang fragment samples → Path A ══"
echo ""

run_path_a "slang_real_clear_float_fs" \
    "$HOME/autommes/deko3d_slang_poc/test_output/real_ColorClearFFragmentShaderSource.frag.slang" "slang" || true

run_path_a "slang_real_clear_uint_fs" \
    "$HOME/autommes/deko3d_slang_poc/test_output/real_ColorClearUIFragmentShaderSource.frag.slang" "slang" || true

run_path_a "slang_real_texture_fs" \
    "$HOME/autommes/deko3d_slang_poc/test_output/real_deko3d_texture_fsh.glsl.slang" "slang" || true

run_path_a "slang_real_lighting_fs" \
    "$HOME/autommes/deko3d_slang_poc/test_output/real_deko3d_basic_lighting_fsh.glsl.slang" "slang" || true

echo "══ Part 3: Embedded fragment feature coverage → Path A ══"
echo ""

cat > "$TMPDIR/fs_texture_branch.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec2 vUV;
layout(location = 1) in vec4 vColor;
layout(location = 0) out vec4 outColor;
layout(binding = 0) uniform sampler2D uTexture;

void main() {
    vec4 texColor = texture(uTexture, vUV);
    float lum = dot(texColor.rgb, vec3(0.299, 0.587, 0.114));
    vec3 mixedColor = mix(texColor.rgb, vColor.rgb, clamp(lum, 0.0, 1.0));
    outColor = vec4(mixedColor, texColor.a * vColor.a);
}
GLSL
run_path_a "feat_texture_branch" "$TMPDIR/fs_texture_branch.glsl" "glsl" || true

cat > "$TMPDIR/fs_discard.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec2 vUV;
layout(location = 0) out vec4 outColor;

void main() {
    float mask = vUV.x + vUV.y;
    if (mask < 0.25) {
        discard;
    }
    outColor = vec4(mask, 1.0 - mask, 0.5, 1.0);
}
GLSL
run_path_a "feat_discard_alpha_test" "$TMPDIR/fs_discard.glsl" "glsl" || true

cat > "$TMPDIR/fs_mrt.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec3 vNormal;
layout(location = 1) in vec2 vUV;
layout(location = 0) out vec4 outColor0;
layout(location = 1) out vec4 outColor1;
layout(location = 2) out vec4 outColor2;

void main() {
    vec3 n = normalize(vNormal);
    outColor0 = vec4(n * 0.5 + 0.5, 1.0);
    outColor1 = vec4(vUV, 0.0, 1.0);
    outColor2 = vec4(abs(n.z), abs(n.x), abs(n.y), 1.0);
}
GLSL
run_path_a "feat_multi_render_target" "$TMPDIR/fs_mrt.glsl" "glsl" || true

cat > "$TMPDIR/fs_math_loop.glsl" << 'GLSL'
#version 460
layout(location = 0) in vec3 vValue;
layout(location = 0) out vec4 outColor;

void main() {
    float sum = 0.0;
    for (int i = 0; i < 4; i++) {
        sum += sin(vValue.x + float(i)) * 0.25;
    }
    float a = sqrt(abs(vValue.y)) + pow(abs(vValue.z), 2.0);
    float b = min(max(sum + a, 0.0), 1.0);
    outColor = vec4(b, 1.0 - b, clamp(a, 0.0, 1.0), 1.0);
}
GLSL
run_path_a "feat_math_loop" "$TMPDIR/fs_math_loop.glsl" "glsl" || true

echo "══ Part 4: Ryujinx Fragment MSL samples (detection only) ══"
echo ""

MSL_DUMP="$HOME/Library/Application Support/Ryujinx/msl_dump"
for f in "$MSL_DUMP"/shader_{2,4,6,8,10}_Fragment.msl; do
    if [ -f "$f" ]; then
        name=$(basename "$f" .msl)
        check_fragment_msl "ryujinx_${name}" "$f" || true
    fi
done

SHADER_DUMP="$HOME/Library/Application Support/Ryujinx/shader_dump/fragment_0002.metal"
if [ -f "$SHADER_DUMP" ]; then
    check_fragment_msl "ryujinx_shader_dump_fragment_0002" "$SHADER_DUMP" || true
fi

echo "============================================"
echo -e " Result: ${GREEN}$PASS Path A passed${NC} / ${RED}$FAIL failed${NC} / ${YELLOW}$SKIP MSL skipped${NC} / Total $TOTAL"
echo ""
if [ "$FAIL" -eq 0 ]; then
    echo -e " ${GREEN}Pipeline ran without crashing!${NC} All GLSL/Slang fragment samples compiled successfully via Path A"
    echo -e " ${YELLOW}Note: Ryujinx MSL files contain generated MSL. CLT-only environments only support format spot checks${NC}"
else
    echo -e " ${RED}$FAIL fragment shaders failed to compile${NC}"
fi
echo "============================================"

if [ "$FAIL" -gt 0 ]; then
    exit 1
fi
