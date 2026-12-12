// 0f875cb82084eaae, pixel: a material program with a per-pixel item loop
// (five render targets, ten TEXCOORD inputs; the loop walks up to 128
// 144-byte records, sampling a texture per item and accumulating; a second
// countdown loop samples twice per step; one conditional RWTexture2D store
// and one discard). What the items are is not read here; the arithmetic is
// the translation's, which is the console's.
//
// The code: the translation decompiled in two steps (dxil-spirv, then
// SPIRV-Cross), with one change to the SPIR-V between them: dxil-spirv's
// helper for a first-lane read (a ballot of the lanes that are no helpers,
// its lowest bit, a shuffle), which SPIRV-Cross cannot write, is
// OpGroupNonUniformBroadcastFirst, written WaveReadLaneFirst, the
// translation's own operation. Bindings restored as the translation makes
// them (README "Bindings"): user data b0 space0, 16 dwords, of which
// dwords 8, 9 and 10 are read as view tables' bases (through t252) and
// dword 14 as a byte offset into a constant view; t252 and t253 space1;
// one immediate sampler s0; heap views typed as the translation's handles
// (ByteAddressBuffer, Texture2D<float4>, Texture2DArray<float4>,
// RWTexture2D<float4>, SamplerState). The signature is the translation's,
// register for register: SV_Position (0, noperspective, xy w),
// SV_ClipDistance0 (1, linear, unread), TEXCOORD0 to TEXCOORD9 (2 to 11,
// linear; TEXCOORD7 xy w, TEXCOORD8 xy); SV_Target0 to SV_Target3 (xyzw),
// SV_Target4 (xy).
//
// Three changes from the translation, all bit-identical:
// - the view tables are read once. The translation reads t252 36 times for
//   20 distinct (base, offset) pairs over the three uniform table bases;
//   each pair is read once near the top (tbl_*) and every site uses the
//   value. Same reads, same clamps, same slots.
// - constant buffer loads are read once. Pure ByteAddressBuffer loads
//   (heap views and t253 shifts) were grouped by receiver and address
//   after expanding single-assignment locals transitively; the 15
//   distinct loads read at two or more sites (62 sites) are read once
//   near the top (ld_*) and substituted. Every hoisted address derives
//   only from the table values and constants, so it is the same at every
//   site; the reads are pure and clamped, and an out-of-bounds
//   ByteAddressBuffer load returns 0 and cannot fault. The program's one
//   write is the RWTexture2D store, so this assumes that UAV does not
//   alias the SRV buffer addresses read (the title's binding design).
// - the item loop resolves its views once. The loop's table read, shift
//   load and view resolution were loop-invariant and repeated every
//   iteration; they now sit above the loop, with the resolved buffer and
//   sampler named once (loop_bab, loop_sampler). The per-item texture
//   handle stays in the loop; its index comes from the item record.
//
// Visual-comparison round (Drake approved, eyeball gate): the zero-guarded
// multiplies are plain a * b (0 x inf/NaN is NaN again, not 0), and the three
// manual quad-derivative groups are ddx()/ddy(). The QuadReadAcrossX/Y sum
// reductions are not derivatives and stay. fdiv round (Drake approved): the division-by-variable sites are
// rcp() with `precise` dropped on the division's own declaration, except
// two integer-modulo sites (_769, _785) kept exact; downstream `precise`
// declarations still re-impose exact fdiv in DXIL (0 fdiv fast), so the
// approximation waits on a precise round. Kept exact: the first-lane
// broadcasts, the discard and the RWTexture2D store. There are no manual
// F32-to-F16 sequences in this program (no 939524096 marker, no
// legacyF32ToF16; the legacyF16ToF32 unpacks stay) and no waterfall loops
// (no ballot; the first-lane reads are broadcasts).

#include "view_heap_layout.hlsli"

static uint _1986;
static int _2200;

cbuffer UserData : register(b0, space0) { uint4 ud_raw[5]; };
// NVIDIA USER_ZERO (larp shader.rs): rows read at row + a dword the host sets to 0
// (dword 17, Other(266)), so the driver cannot name the row at compile time.
uint4 udz(uint r) { return ud_raw[r + ud_raw[4].y]; }


ByteAddressBuffer _8 : register(t252, space1);   // the tables' lists of view slots
ByteAddressBuffer _9 : register(t253, space1);   // per slot, the raw view's shift
SamplerState _11 : register(s0, space0);          // the one immediate sampler

ByteAddressBuffer heap_bab(uint i) { ByteAddressBuffer r = ResourceDescriptorHeap[i]; return r; }
Texture2D<float4> heap_tex2d(uint i) { Texture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture2DArray<float4> heap_tex2darray(uint i) { Texture2DArray<float4> r = ResourceDescriptorHeap[i]; return r; }
RWTexture2D<float4> heap_rwtex2d(uint i) { RWTexture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
SamplerState heap_sampler(uint i) { SamplerState r = SamplerDescriptorHeap[i]; return r; }

static float4 gl_FragCoord;
static float4 TEXCOORD;
static float4 TEXCOORD_1;
static float4 TEXCOORD_2;
static float4 TEXCOORD_3;
static float4 TEXCOORD_4;
static float4 TEXCOORD_5;
static float4 TEXCOORD_6;
static float4 TEXCOORD_7;
static float4 TEXCOORD_8;
static float4 TEXCOORD_9;
static float4 SV_Target;
static float4 SV_Target_1;
static float4 SV_Target_2;
static float4 SV_Target_3;
static float2 SV_Target_4;

struct SPIRV_Cross_Input
{
    noperspective float4 gl_FragCoord : SV_Position;
    float4 SV_ClipDistance : SV_ClipDistance0;
    float4 TEXCOORD : TEXCOORD0;
    float4 TEXCOORD_1 : TEXCOORD1;
    float4 TEXCOORD_2 : TEXCOORD2;
    float4 TEXCOORD_3 : TEXCOORD3;
    float4 TEXCOORD_4 : TEXCOORD4;
    float4 TEXCOORD_5 : TEXCOORD5;
    float4 TEXCOORD_6 : TEXCOORD6;
    float4 TEXCOORD_7 : TEXCOORD7;
    float4 TEXCOORD_8 : TEXCOORD8;
    float4 TEXCOORD_9 : TEXCOORD9;
};

struct SPIRV_Cross_Output
{
    float4 SV_Target : SV_Target0;
    float4 SV_Target_1 : SV_Target1;
    float4 SV_Target_2 : SV_Target2;
    float4 SV_Target_3 : SV_Target3;
    float2 SV_Target_4 : SV_Target4;
};

uint2 spvTextureSize(Texture2D<float4> Tex, uint Level, out uint Param)
{
    uint2 ret;
    Tex.GetDimensions(Level, ret.x, ret.y, Param);
    return ret;
}

float2 spvUnpackHalf2x16(uint value)
{
    return f16tof32(uint2(value & 0xffff, value >> 16));
}

uint WaveReadFirstLane(uint _16236, bool _16237)
{
    return WaveReadLaneFirst(_16236);
}

void frag_main()
{
    float _2210 = rcp(gl_FragCoord.w);
    uint4 _2213 = udz(2);
    uint _2214 = _2213.y;
    uint4 _2225 = udz(3);
    uint _2226 = _2225.z;
    uint _2227 = _2226 + 4u;
    uint _2228 = _2226 + 8u;
    uint _2229 = _2226 + 12u;
    uint _2230 = _2226 + 16u;
    uint _2231 = _2226 + 20u;
    uint _2232 = _2226 + 24u;
    uint _2233 = _2226 + 28u;
    uint _2234 = _2226 + 32u;
    uint _2235 = _2226 + 36u;
    uint _2236 = _2226 + 40u;
    uint _2237 = _2226 + 44u;
    uint _2238 = _2226 + 48u;
    uint _2239 = _2226 + 52u;
    uint _2240 = _2226 + 56u;
    uint _2241 = _2226 + 60u;
    uint _2242 = _2213.x;
    uint _2665 = _2213.z;
    uint tbl_0 = _8.Load(min((((_2242 + 2752u) >> 5u) << 2u), 2147483584u));
    uint tbl_1 = _8.Load(min((((_2214 + 160u) >> 5u) << 2u), 2147483584u));
    uint tbl_2 = _8.Load(min((((_2214 + 32u) >> 5u) << 2u), 2147483584u));
    uint tbl_3 = _8.Load(min((((_2665 + 32u) >> 5u) << 2u), 2147483584u));
    uint tbl_4 = _8.Load(min((((_2214 + 256u) >> 5u) << 2u), 2147483584u));
    uint tbl_5 = _8.Load(min((((_2214 + 320u) >> 5u) << 2u), 2147483584u));
    uint tbl_6 = _8.Load(min((((_2214 + 224u) >> 5u) << 2u), 2147483584u));
    uint tbl_7 = _8.Load(min((((_2214 + 128u) >> 5u) << 2u), 2147483584u));
    uint tbl_8 = _8.Load(min((((_2214 + 192u) >> 5u) << 2u), 2147483584u));
    uint tbl_9 = _8.Load(min((((_2214 + 64u) >> 5u) << 2u), 2147483584u));
    uint tbl_10 = _8.Load(min(((_2665 >> 5u) << 2u), 2147483584u));
    uint tbl_11 = _8.Load(min((((_2242 + 1760u) >> 5u) << 2u), 2147483584u));
    uint tbl_12 = _8.Load(min((((_2242 + 4704u) >> 5u) << 2u), 2147483584u));
    uint tbl_13 = _8.Load(min((((_2242 + 896u) >> 5u) << 2u), 2147483584u));
    uint tbl_14 = _8.Load(min((((_2242 + 2656u) >> 5u) << 2u), 2147483584u));
    uint tbl_15 = _8.Load(min((((_2242 + 4384u) >> 5u) << 2u), 2147483584u));
    uint tbl_16 = _8.Load(min((((_2242 + 1600u) >> 5u) << 2u), 2147483584u));
    uint tbl_17 = _8.Load(min((((_2242 + 4192u) >> 5u) << 2u), 2147483584u));
    uint tbl_18 = _8.Load(min((((_2242 + 4256u) >> 5u) << 2u), 2147483584u));
    uint tbl_19 = _8.Load(min((((_2242 + 3136u) >> 5u) << 2u), 2147483584u));
    uint ld_0 = _9.Load(min((min((tbl_8), 2097151u) << 2u), 2147483584u));
    uint ld_1 = _9.Load(min((min((tbl_6), 2097151u) << 2u), 2147483584u));
    uint ld_2 = _9.Load(min((min((tbl_7), 2097151u) << 2u), 2147483584u));
    uint ld_3 = heap_bab((min(((((tbl_8) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_8)), NULL_SLOT))).Load(min(((((tbl_8) >> 31u) != 0u) ? ((tbl_8) << 4u) : ld_0), 2147483584u));
    uint ld_4 = heap_bab((min(((((tbl_8) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_8)), NULL_SLOT))).Load(min((((4u + ((((tbl_8) >> 31u) != 0u) ? ((tbl_8) << 4u) : ld_0)) < ((((tbl_8) >> 31u) != 0u) ? ((tbl_8) << 4u) : ld_0)) ? 4u : (4u + ((((tbl_8) >> 31u) != 0u) ? ((tbl_8) << 4u) : ld_0))), 2147483584u));
    uint ld_5 = heap_bab((min(((((tbl_8) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_8)), NULL_SLOT))).Load(min((((8u + ((((tbl_8) >> 31u) != 0u) ? ((tbl_8) << 4u) : ld_0)) < ((((tbl_8) >> 31u) != 0u) ? ((tbl_8) << 4u) : ld_0)) ? 8u : (8u + ((((tbl_8) >> 31u) != 0u) ? ((tbl_8) << 4u) : ld_0))), 2147483584u));
    uint ld_6 = heap_bab((min(((((tbl_3) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_3)), NULL_SLOT))).Load(((min((((((tbl_3) >> 31u) != 0u) ? ((tbl_3) << 4u) : 0u) + 416u), 2147483584u) >> 2u) + 1u) << 2u);
    uint ld_7 = heap_bab((min(((((tbl_3) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_3)), NULL_SLOT))).Load(((min((((((tbl_3) >> 31u) != 0u) ? ((tbl_3) << 4u) : 0u) + 416u), 2147483584u) >> 2u) + 2u) << 2u);
    uint ld_8 = heap_bab((min(((((tbl_3) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_3)), NULL_SLOT))).Load(((min((((((tbl_3) >> 31u) != 0u) ? ((tbl_3) << 4u) : 0u) + 400u), 2147483584u) >> 2u)) << 2u);
    uint ld_9 = heap_bab((min(((((tbl_3) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_3)), NULL_SLOT))).Load(((min((((((tbl_3) >> 31u) != 0u) ? ((tbl_3) << 4u) : 0u) + 400u), 2147483584u) >> 2u) + 1u) << 2u);
    uint ld_10 = heap_bab((min(((((tbl_5) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_5)), NULL_SLOT))).Load((((min(((((tbl_5) >> 31u) != 0u) ? ((tbl_5) << 4u) : 0u), 2147483584u) >> 2u) + 3u) << 2u));
    uint ld_11 = heap_bab((min(((((tbl_5) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_5)), NULL_SLOT))).Load(((min(((((tbl_5) >> 31u) != 0u) ? ((tbl_5) << 4u) : 0u), 2147483584u) >> 2u)) << 2u);
    uint ld_12 = heap_bab((min(((((tbl_5) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_5)), NULL_SLOT))).Load(((min(((((tbl_5) >> 31u) != 0u) ? ((tbl_5) << 4u) : 0u), 2147483584u) >> 2u) + 1u) << 2u);
    uint ld_13 = heap_bab((min(((((tbl_5) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_5)), NULL_SLOT))).Load(((min(((((tbl_5) >> 31u) != 0u) ? ((tbl_5) << 4u) : 0u), 2147483584u) >> 2u) + 2u) << 2u);
    uint ld_14 = heap_bab((min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT))).Load(min((((1520u + ((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : _9.Load(min((min((tbl_11), 2097151u) << 2u), 2147483584u)))) < ((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : _9.Load(min((min((tbl_11), 2097151u) << 2u), 2147483584u)))) ? 1520u : (1520u + ((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : _9.Load(min((min((tbl_11), 2097151u) << 2u), 2147483584u))))), 2147483584u));
    uint _2252 = tbl_0;
    bool _2254 = (_2252 >> 31u) != 0u;
    uint _2257 = min((_2254 ? HEAP_VIEW_SLOT : _2252), NULL_SLOT);
    uint _2269 = _2254 ? (_2252 << 4u) : _9.Load(min((min(_2252, 2097151u) << 2u), 2147483584u));
    uint _2270 = _2226 + _2269;
    uint _2279 = _2227 + _2269;
    uint _2288 = _2228 + _2269;
    uint _2297 = _2229 + _2269;
    uint _2306 = _2230 + _2269;
    uint _2315 = _2231 + _2269;
    uint _2324 = _2232 + _2269;
    uint _2333 = _2233 + _2269;
    uint _2342 = _2234 + _2269;
    uint _2351 = _2235 + _2269;
    uint _2360 = _2236 + _2269;
    uint _2369 = _2237 + _2269;
    uint _2378 = _2238 + _2269;
    uint _2387 = _2239 + _2269;
    uint _2396 = _2240 + _2269;
    uint _2405 = _2241 + _2269;
    uint _2414 = _2226 + 64u;
    uint _2421 = _2414 + _2269;
    float _32 = TEXCOORD_2.y * TEXCOORD_5.z;
    bool _2436 = TEXCOORD_2.y == 0.0f;
    bool _2437 = TEXCOORD_5.z == 0.0f;
    float _33 = TEXCOORD_2.z * TEXCOORD_5.x;
    bool _2440 = TEXCOORD_2.z == 0.0f;
    bool _2441 = TEXCOORD_5.x == 0.0f;
    uint _2452 = tbl_1;
    bool _2454 = (_2452 >> 31u) != 0u;
    uint _2457 = min((_2454 ? HEAP_VIEW_SLOT : _2452), NULL_SLOT);
    uint _2468 = _2454 ? (_2452 << 4u) : _9.Load(min((min(_2452, 2097151u) << 2u), 2147483584u));
    uint _2469 = 68u + _2468;
    float _2476 = asfloat(heap_bab(_2457).Load(min(((_2469 < _2468) ? 68u : _2469), 2147483584u)));
    uint _2477 = 72u + _2468;
    float _2484 = asfloat(heap_bab(_2457).Load(min(((_2477 < _2468) ? 72u : _2477), 2147483584u)));
    uint _2485 = 76u + _2468;
    uint _2493 = 80u + _2468;
    float _34 = TEXCOORD_2.x * TEXCOORD_5.y;
    bool _2505 = TEXCOORD_2.x == 0.0f;
    bool _2506 = TEXCOORD_5.y == 0.0f;
    uint _2517 = tbl_2;
    bool _2519 = (_2517 >> 31u) != 0u;
    uint _2522 = min((_2519 ? HEAP_VIEW_SLOT : _2517), NULL_SLOT);
    uint _2533 = _2519 ? (_2517 << 4u) : _9.Load(min((min(_2517, 2097151u) << 2u), 2147483584u));
    uint _2534 = 48u + _2533;
    uint _2542 = 52u + _2533;
    uint _2550 = 56u + _2533;
    uint _2558 = 28u + _2468;
    uint _2566 = 32u + _2468;
    uint _2574 = 36u + _2468;
    uint _2582 = 40u + _2468;
    uint _2590 = 44u + _2468;
    uint _2598 = 48u + _2468;
    float _35 = (-0.0f) - (_33);
    float _2606 = mad(TEXCOORD_2.x, TEXCOORD_5.z, _35);
    float _36 = (-0.0f) - (_32);
    float _2607 = mad(TEXCOORD_2.z, TEXCOORD_5.y, _36);
    float _37 = TEXCOORD_2.y * TEXCOORD_6.z;
    bool _2608 = TEXCOORD_6.z == 0.0f;
    uint _2611 = 16u + _2468;
    uint _2619 = 20u + _2468;
    uint _2627 = 24u + _2468;
    float _38 = (-0.0f) - (_34);
    float _2637 = mad(TEXCOORD_2.y, TEXCOORD_5.x, _38);
    float _39 = _2607 * TEXCOORD_5.w;
    bool _2639 = TEXCOORD_5.w == 0.0f;
    float _2641 = _39;
    float _40 = _2606 * TEXCOORD_5.w;
    float _2644 = _40;
    float _41 = (-0.0f) - (_37);
    float _2645 = mad(TEXCOORD_2.z, TEXCOORD_6.y, _41);
    float _42 = TEXCOORD_2.z * TEXCOORD_6.x;
    bool _2646 = TEXCOORD_6.x == 0.0f;
    float _43 = TEXCOORD_2.x * TEXCOORD_6.y;
    bool _2649 = TEXCOORD_6.y == 0.0f;
    float _44 = _2637 * TEXCOORD_5.w;
    float _2654 = _44;
    float _45 = _2645 * TEXCOORD_6.w;
    bool _2656 = TEXCOORD_6.w == 0.0f;
    float _2658 = _45;
    float _46 = (-0.0f) - (_42);
    float _2659 = mad(TEXCOORD_2.x, TEXCOORD_6.z, _46);
    float _47 = (-0.0f) - (_43);
    float _2660 = mad(TEXCOORD_2.y, TEXCOORD_6.x, _47);
    uint _2664 = heap_bab(_2257).Load(min(((_2421 < _2269) ? _2414 : _2421), 2147483584u)) << 5u;
    uint _2674 = tbl_3;
    bool _2676 = (_2674 >> 31u) != 0u;
    uint _2679 = _2676 ? (_2674 << 4u) : 0u;
    uint _2680 = min((_2676 ? HEAP_VIEW_SLOT : _2674), NULL_SLOT);
    uint _2685 = min((_2679 + 144u), 2147483584u) >> 2u;
    float2 _2692 = asfloat(uint2(heap_bab(_2680).Load((_2685) << 2u), heap_bab(_2680).Load((_2685 + 1u) << 2u)));
    float _2693 = _2692.x;
    float _2694 = _2692.y;
    uint _2703 = tbl_4;
    bool _2705 = (_2703 >> 31u) != 0u;
    uint _2709 = min((_2705 ? HEAP_VIEW_SLOT : _2703), NULL_SLOT);
    uint _2714 = min(((_2705 ? (_2703 << 4u) : 0u) + 192u), 2147483584u) >> 2u;
    float3 _2724 = asfloat(uint3(heap_bab(_2709).Load((_2714) << 2u), heap_bab(_2709).Load((_2714 + 1u) << 2u), heap_bab(_2709).Load((_2714 + 2u) << 2u)));
    float _2725 = _2724.x;
    float _2726 = _2724.y;
    float _48 = TEXCOORD_2.y * TEXCOORD_9.z;
    bool _2728 = TEXCOORD_9.z == 0.0f;
    precise float _49 = gl_FragCoord.y + gl_FragCoord.y;
    uint _2734 = min((_2679 + 112u), 2147483584u) >> 2u;
    float4 _2747 = asfloat(uint4(heap_bab(_2680).Load((_2734) << 2u), heap_bab(_2680).Load((_2734 + 1u) << 2u), heap_bab(_2680).Load((_2734 + 2u) << 2u), heap_bab(_2680).Load((_2734 + 3u) << 2u)));
    float _2748 = _2747.x;
    float _2751 = _2747.z;
    float _2752 = _2747.w;
    uint _2755 = min((_2679 + 128u), 2147483584u) >> 2u;
    float4 _2768 = asfloat(uint4(heap_bab(_2680).Load((_2755) << 2u), heap_bab(_2680).Load((_2755 + 1u) << 2u), heap_bab(_2680).Load((_2755 + 2u) << 2u), heap_bab(_2680).Load((_2755 + 3u) << 2u)));
    float _50 = _2659 * TEXCOORD_6.w;
    float _2775 = _50;
    float _51 = _2660 * TEXCOORD_6.w;
    float _2778 = _51;
    precise float _52 = gl_FragCoord.x + gl_FragCoord.x;
    float _53 = (-0.0f) - (_48);
    float _2779 = mad(TEXCOORD_2.z, TEXCOORD_9.y, _53);
    precise float _54 = (-0.0f) - _49;
    float _2780 = mad(_54, asfloat(heap_bab(_2457).Load(min(((_2493 < _2468) ? 80u : _2493), 2147483584u))), 1.0f);
    float _2785 = mad(_52, asfloat(heap_bab(_2457).Load(min(((_2485 < _2468) ? 76u : _2485), 2147483584u))), -1.0f);
    float _2790 = mad(asfloat(heap_bab(_2457).Load(min(((_2611 < _2468) ? 16u : _2611), 2147483584u))), _2785, mad(_2780, asfloat(heap_bab(_2457).Load(min(((_2619 < _2468) ? 20u : _2619), 2147483584u))), asfloat(heap_bab(_2457).Load(min(((_2627 < _2468) ? 24u : _2627), 2147483584u)))));
    uint _2791 = heap_bab(_2257).Load(min(((_2324 < _2269) ? _2232 : _2324), 2147483584u)) << 5u;
    uint _2792 = heap_bab(_2257).Load(min(((_2342 < _2269) ? _2234 : _2342), 2147483584u)) << 5u;
    float _2794 = mad(asfloat(heap_bab(_2457).Load(min(((_2582 < _2468) ? 40u : _2582), 2147483584u))), _2785, mad(_2780, asfloat(heap_bab(_2457).Load(min(((_2590 < _2468) ? 44u : _2590), 2147483584u))), asfloat(heap_bab(_2457).Load(min(((_2598 < _2468) ? 48u : _2598), 2147483584u)))));
    float _2795 = mad(asfloat(heap_bab(_2457).Load(min(((_2558 < _2468) ? 28u : _2558), 2147483584u))), _2785, mad(_2780, asfloat(heap_bab(_2457).Load(min(((_2566 < _2468) ? 32u : _2566), 2147483584u))), asfloat(heap_bab(_2457).Load(min(((_2574 < _2468) ? 36u : _2574), 2147483584u)))));
    uint _2797 = min(_2679, 2147483584u) >> 2u;
    float4 _2810 = asfloat(uint4(heap_bab(_2680).Load((_2797) << 2u), heap_bab(_2680).Load((_2797 + 1u) << 2u), heap_bab(_2680).Load((_2797 + 2u) << 2u), heap_bab(_2680).Load((_2797 + 3u) << 2u)));
    uint _2817 = min((_2679 + 16u), 2147483584u) >> 2u;
    float4 _2830 = asfloat(uint4(heap_bab(_2680).Load((_2817) << 2u), heap_bab(_2680).Load((_2817 + 1u) << 2u), heap_bab(_2680).Load((_2817 + 2u) << 2u), heap_bab(_2680).Load((_2817 + 3u) << 2u)));
    uint _2837 = min((_2679 + 32u), 2147483584u) >> 2u;
    float4 _2850 = asfloat(uint4(heap_bab(_2680).Load((_2837) << 2u), heap_bab(_2680).Load((_2837 + 1u) << 2u), heap_bab(_2680).Load((_2837 + 2u) << 2u), heap_bab(_2680).Load((_2837 + 3u) << 2u)));
    uint _2857 = min((_2679 + 48u), 2147483584u) >> 2u;
    float4 _2870 = asfloat(uint4(heap_bab(_2680).Load((_2857) << 2u), heap_bab(_2680).Load((_2857 + 1u) << 2u), heap_bab(_2680).Load((_2857 + 2u) << 2u), heap_bab(_2680).Load((_2857 + 3u) << 2u)));
    float _2871 = _2870.x;
    float _2872 = _2870.y;
    float _2873 = _2870.z;
    float _2874 = _2870.w;
    uint _2877 = asuint(TEXCOORD_4.x);
    uint _2880 = asuint(TEXCOORD_4.y);
    uint _2883 = asuint(TEXCOORD_3.z);
    uint _2886 = asuint(TEXCOORD_3.w);
    float _55 = TEXCOORD_2.z * TEXCOORD_9.x;
    bool _2887 = TEXCOORD_9.x == 0.0f;
    float _56 = _2779 * TEXCOORD_9.w;
    bool _2891 = TEXCOORD_9.w == 0.0f;
    float _2893 = _56;
    precise float _57 = (-0.0f) - _2724.z;
    float _2894 = mad(_2794, _2210, _57);
    uint _2897 = asuint(TEXCOORD_3.x);
    uint _2900 = asuint(TEXCOORD_3.y);
    float _58 = TEXCOORD_2.x * TEXCOORD_9.y;
    bool _2901 = TEXCOORD_9.y == 0.0f;
    float _59 = (-0.0f) - (_55);
    float _2904 = mad(TEXCOORD_2.x, TEXCOORD_9.z, _59);
    precise float _60 = (-0.0f) - _2725;
    float _2905 = mad(_2790, _2210, _60);
    precise float _61 = _2894 - asfloat(heap_bab(_2522).Load(min(((_2550 < _2533) ? 56u : _2550), 2147483584u)));
    precise float _62 = (-0.0f) - _2726;
    float _2906 = mad(_2795, _2210, _62);
    bool _2907 = _2751 == 2.0f;
    bool _2908 = _2748 == 2.0f;
    bool _2909 = _2693 == 2.0f;
    float _63 = (-0.0f) - (_58);
    float _2910 = mad(TEXCOORD_2.y, TEXCOORD_9.x, _63);
    float _64 = _2904 * TEXCOORD_9.w;
    float _2913 = _64;
    precise float _65 = _2795 * _2210;
    bool _2915 = _2210 == 0.0f;
    float _2917 = _65;
    precise float _66 = _2794 * _2210;
    float _2921 = _66;
    precise float _67 = 0.001953125f * _61;
    float _2924 = _67;
    precise float _68 = _2906 - asfloat(heap_bab(_2522).Load(min(((_2542 < _2533) ? 52u : _2542), 2147483584u)));
    precise float _69 = _2905 - asfloat(heap_bab(_2522).Load(min(((_2534 < _2533) ? 48u : _2534), 2147483584u)));
    bool _2926 = _2748 == 1.0f;
    bool _2930 = _2751 == 1.0f;
    bool _2932 = _2693 == 1.0f;
    float _70 = _2910 * TEXCOORD_9.w;
    float _2937 = _70;
    precise float _71 = _2790 * _2210;
    float _2940 = _71;
    uint _2943 = _2930 ? _2897 : (_2907 ? _2883 : _2877);
    uint _2946 = asuint(mad(_2810.x, TEXCOORD_3.x, _2810.z));
    uint _2948 = _2930 ? _2900 : (_2907 ? _2886 : _2880);
    uint _2951 = asuint(mad(_2810.y, TEXCOORD_3.y, _2810.w));
    uint _2953 = asuint(mad(_2830.x, TEXCOORD_3.z, _2830.z));
    uint _2955 = asuint(mad(_2830.y, TEXCOORD_3.w, _2830.w));
    precise float _72 = 0.001953125f * _69;
    bool _2956 = _69 == 0.0f;
    float _2957 = _72;
    float _2959 = mad(-0.001953125f, _68, 1.0f);
    uint _2997;
    if (asuint(_2747.y) != 1065353216u)
    {
        _2997 = 67u;
    }
    else
    {
        _2997 = 64u;
    }
    float4 _3010 = heap_tex2d(min(min(((heap_bab(_2257).Load(min(((_2288 < _2269) ? _2228 : _2288), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(min(_2997, 2047u)), float2(asfloat(_2926 ? _2897 : (_2908 ? _2883 : _2877)), asfloat(_2926 ? _2900 : (_2908 ? _2886 : _2880))));
    float _3011 = _3010.x;
    float _3012 = _3010.y;
    float _3013 = _3010.z;
    uint _3030 = tbl_5;
    bool _3032 = (_3030 >> 31u) != 0u;
    uint _3035 = _3032 ? (_3030 << 4u) : 0u;
    uint _3036 = min((_3032 ? HEAP_VIEW_SLOT : _3030), NULL_SLOT);
    uint _3041 = min((_3035 + 16u), 2147483584u) >> 2u;
    float3 _3051 = asfloat(uint3(heap_bab(_3036).Load((_3041) << 2u), heap_bab(_3036).Load((_3041 + 1u) << 2u), heap_bab(_3036).Load((_3041 + 2u) << 2u)));
    float _3054 = _3051.y;
    bool _3057 = asuint(_3051.z) != 0u;
    float _3059 = asfloat(_3057 ? 1065353216u : 0u);
    precise float _73 = _2872 * _3059;
    bool _3061 = _3059 == 0.0f;
    float _3063 = _73;
    precise float _74 = _2871 * _3059;
    float _3066 = _74;
    precise float _75 = _2874 * _3059;
    float _3069 = _75;
    precise float _76 = _2873 * _3059;
    float _3072 = _76;
    precise float _77 = TEXCOORD.z - _3013;
    precise float _78 = 1.0f - _3011;
    precise float _79 = TEXCOORD.x - _3011;
    precise float _80 = 1.0f - TEXCOORD.x;
    precise float _81 = _78 - _3012;
    precise float _82 = _81 - _3013;
    float _3073 = clamp(_82, 0.0f, 1.0f);
    float _3074 = mad(_77, TEXCOORD.w, _3013);
    float _3076 = mad(_79, TEXCOORD.w, _3011);
    precise float _83 = TEXCOORD.y - _3012;
    precise float _84 = _80 - TEXCOORD.y;
    float _3088 = mad(_83, TEXCOORD.w, _3012);
    precise float _85 = _84 - TEXCOORD.z;
    float _3095 = clamp(((asuint(_3088) & 2147483647u) == 0u) ? _3088 : max(_3088, _3088), 0.0f, 1.0f);
    precise float _86 = clamp(_85, 0.0f, 1.0f) - _3073;
    precise float _87 = _3095 * _3063;
    bool _3097 = _3063 == 0.0f;
    float _3100 = mad(_86, TEXCOORD.w, _3073);
    bool _3110 = 0.00999999977648258209228515625f < mad(clamp(((asuint(_3074) & 2147483647u) == 0u) ? _3074 : max(_3074, _3074), 0.0f, 1.0f), _3072, mad(clamp(((asuint(_3100) & 2147483647u) == 0u) ? _3100 : max(_3100, _3100), 0.0f, 1.0f), _3069, mad(clamp(((asuint(_3076) & 2147483647u) == 0u) ? _3076 : max(_3076, _3076), 0.0f, 1.0f), _3066, _87)));
    bool _3111 = 0.0f < TEXCOORD_8.y;
    float _3114 = asfloat((_3111 && _3057) ? 1065353216u : 0u);
    precise float _88 = _3114 * TEXCOORD_8.y;
    bool _3115 = _3114 == 0.0f;
    float _3118 = _88;
    bool _3122 = _3111 ? (_3110 ? false : (!_3057)) : (!_3110);
    uint _8305;
    uint _8306;
    uint _8307;
    uint _8308;
    uint _8309;
    uint _8310;
    uint _8311;
    uint _8312;
    uint _8313;
    uint _8314;
    uint _8315;
    uint _8316;
    if (_3122)
    {
        _8305 = 0u;
        _8306 = 0u;
        _8307 = 0u;
        _8308 = 0u;
        _8309 = 0u;
        _8310 = 0u;
        _8311 = 0u;
        _8312 = 0u;
        _8313 = 0u;
        _8314 = 0u;
        _8315 = 0u;
        _8316 = asuint(_2924);
    }
    else
    {
        precise float _89 = TEXCOORD_2.y * TEXCOORD_2.y;
        float _90 = _2644 * _2644;
        float _91 = TEXCOORD_5.y * TEXCOORD_5.y;
        precise float _92 = 8.0f * _2959;
        bool _3126 = _2959 == 0.0f;
        precise float _93 = 8.0f * _2957;
        bool _3128 = _2957 == 0.0f;
        float _3129 = _93;
        float _3138 = rsqrt(mad(TEXCOORD_2.z, TEXCOORD_2.z, mad(TEXCOORD_2.x, TEXCOORD_2.x, _89)));
        uint _3139 = 320u + _2533;
        uint _3147 = heap_bab(_2522).Load(min(((_3139 < _2533) ? 320u : _3139), 2147483584u));
        uint _3148 = 324u + _2533;
        uint _3156 = heap_bab(_2522).Load(min(((_3148 < _2533) ? 324u : _3148), 2147483584u));
        float _3157 = rsqrt(mad(_2654, _2654, mad(_2641, _2641, _90)));
        uint _3158 = 340u + _2533;
        uint _3167 = 348u + _2533;
        float _3177 = rsqrt(mad(TEXCOORD_5.z, TEXCOORD_5.z, mad(TEXCOORD_5.x, TEXCOORD_5.x, _91)));
        precise float _94 = _3138 * TEXCOORD_2.z;
        bool _3178 = _3138 == 0.0f;
        float _3180 = _94;
        uint _3181 = asuint(_3180);
        precise float _95 = _3138 * TEXCOORD_2.x;
        float _3183 = _95;
        precise float _96 = _3138 * TEXCOORD_2.y;
        float _3186 = _96;
        float _97 = _3157 * _2641;
        bool _3189 = _3157 == 0.0f;
        bool _3190 = _2641 == 0.0f;
        float _3192 = _97;
        float _98 = _3157 * _2644;
        bool _3194 = _2644 == 0.0f;
        float _3196 = _98;
        float _99 = _3157 * _2654;
        bool _3198 = _2654 == 0.0f;
        float _3200 = _99;
        float _100 = _3177 * TEXCOORD_5.x;
        bool _3202 = _3177 == 0.0f;
        float _3204 = _100;
        float _101 = _3177 * TEXCOORD_5.y;
        float _3206 = _101;
        float _102 = _3177 * TEXCOORD_5.z;
        float _3209 = _102;
        precise float _103 = 0.699999988079071044921875f - abs(_3180);
        bool _3211 = 0.0f < _103;
        uint _5808;
        uint _5809;
        uint _5810;
        uint _5811;
        uint _5812;
        uint _5813;
        uint _5814;
        uint _5815;
        uint _5816;
        uint _5817;
        if (_3211 ? false : true)
        {
            _5808 = 0u;
            _5809 = 0u;
            _5810 = 0u;
            _5811 = 0u;
            _5812 = 0u;
            _5813 = 1065353216u;
            _5814 = 0u;
            _5815 = 0u;
            _5816 = 0u;
            _5817 = 0u;
        }
        else
        {
            float _3217 = log2(abs(_3183));
            float _3218 = asfloat(2147483647u & _3181);
            precise float _104 = 0.300000011920928955078125f + _3218;
            float _3219 = log2(_3218);
            float _3221 = log2(abs(_3186));
            precise float _105 = 12.0f * _3217;
            precise float _106 = 12.0f * _3219;
            float _3226 = exp2(_105);
            precise float _107 = 12.0f * _3221;
            float _3229 = exp2(_106);
            float _3230 = exp2(_107);
            precise float _108 = _3229 * _104;
            float _3234 = _108;
            precise float _109 = _3230 + _3226;
            precise float _110 = _3226 * _103;
            bool _3236 = _103 == 0.0f;
            float _3238 = _110;
            precise float _111 = _3230 * _103;
            float _3241 = _111;
            float _112 = rcp(mad(_109, _103, _3234));
            precise float _113 = _3238 * _112;
            bool _3244 = _112 == 0.0f;
            float _3246 = _113;
            uint _3247 = asuint(_3246);
            precise float _114 = _3241 * _112;
            float _3250 = _114;
            uint _3251 = asuint(_3250);
            precise float _115 = _3234 * _112;
            float _3254 = _115;
            uint _3255 = asuint(_3254);
            bool _3258 = _3111 ? (_3110 || _3057) : _3110;
            bool _3259 = _3211 && _3258;
            bool _3270 = 1u == ((uint((0.25f <= _3250) && _3259) + uint((0.25f <= _3246) && _3259)) + uint((0.25f <= _3254) && _3259));
            uint _3311;
            uint _3312;
            uint _3313;
            if (_3270 ? false : true)
            {
                _3311 = _3255;
                _3312 = _3251;
                _3313 = _3247;
            }
            else
            {
                float _3281 = (((_3247 | _3251) & 2147483647u) == 0u) ? asfloat(_3247 & _3251) : max(_3246, _3250);
                uint _3283 = asuint(_3281);
                float _3289 = (((_3283 | _3255) & 2147483647u) == 0u) ? asfloat(_3283 & _3255) : max(_3281, _3254);
                float _3294 = ((asuint(_3289) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3289);
                bool _3296 = _3294 == _3250;
                bool _3297 = _3294 == _3246;
                bool _3298 = _3270 && _3259;
                bool _3299 = (_3294 == _3254) && _3298;
                bool _3304 = _3296 && _3298;
                bool _3306 = _3297 && _3298;
                _3311 = (_3297 ? _3298 : _3304) ? 0u : (_3299 ? 1065353216u : _3255);
                _3312 = _3306 ? 0u : (_3304 ? 1065353216u : (_3299 ? 0u : _3251));
                _3313 = _3306 ? 1065353216u : ((_3296 ? _3298 : _3299) ? 0u : _3247);
            }
            precise float _116 = (-0.000244140625f) + _2957;
            precise float _117 = (-0.000244140625f) + _2959;
            precise float _118 = 0.000244140625f + _2957;
            precise float _119 = 0.000244140625f + _2959;
            uint _3318 = min(min(((_3156 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
            float4 _3324 = heap_tex2d(_3318).SampleLevel(_11, float2(_116, _117), 1.0f);
            float _3325 = _3324.x;
            float _3326 = _3324.y;
            float _3327 = _3324.z;
            float _3328 = _3324.w;
            float4 _3330 = heap_tex2d(_3318).SampleLevel(_11, float2(_118, _117), 1.0f);
            float _3331 = _3330.x;
            float _3332 = _3330.y;
            float _3333 = _3330.z;
            float _3334 = _3330.w;
            uint _3337 = min(min(((_3147 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
            float4 _3342 = heap_tex2d(_3337).SampleLevel(_11, float2(_118, _117), 0.0f);
            float _3343 = _3342.x;
            float _3344 = _3342.y;
            float _3345 = _3342.z;
            float4 _3347 = heap_tex2d(_3318).SampleLevel(_11, float2(_118, _119), 1.0f);
            float _3348 = _3347.x;
            float _3349 = _3347.y;
            float _3350 = _3347.z;
            float _3351 = _3347.w;
            float4 _3353 = heap_tex2d(_3337).SampleLevel(_11, float2(_118, _119), 0.0f);
            float _3354 = _3353.x;
            float _3355 = _3353.y;
            float _3356 = _3353.z;
            float4 _3358 = heap_tex2d(_3318).SampleLevel(_11, float2(_116, _119), 1.0f);
            float _3359 = _3358.x;
            float _3360 = _3358.y;
            float _3361 = _3358.z;
            float _3362 = _3358.w;
            float4 _3364 = heap_tex2d(_3337).SampleLevel(_11, float2(_116, _119), 0.0f);
            float _3365 = _3364.x;
            float _3366 = _3364.y;
            float _3367 = _3364.z;
            float4 _3369 = heap_tex2d(_3337).SampleLevel(_11, float2(_116, _117), 0.0f);
            float _3370 = _3369.x;
            float _3371 = _3369.y;
            float _3372 = _3369.z;
            precise float _120 = 255.0f * _3325;
            precise float _121 = 255.0f * _3328;
            precise float _122 = 255.0f * _3331;
            precise float _123 = 255.0f * _3332;
            precise float _124 = 1.0f - _3344;
            uint _3381 = uint(_120);
            precise float _125 = 255.0f * _3326;
            uint _3384 = uint(_122);
            precise float _126 = 255.0f * _3327;
            precise float _127 = 255.0f * _3334;
            precise float _128 = 255.0f * _3333;
            precise float _129 = 255.0f * _3348;
            precise float _130 = 255.0f * _3349;
            precise float _131 = 255.0f * _3350;
            uint _3397 = uint(_126);
            precise float _132 = 1.0f - _3355;
            precise float _133 = _3355 - _3366;
            uint _3399 = uint(_125);
            uint _3400 = uint(_123);
            precise float _134 = _124 - _3343;
            precise float _135 = 255.0f * _3351;
            precise float _136 = 255.0f * _3359;
            precise float _137 = 255.0f * _3360;
            precise float _138 = 255.0f * _3361;
            precise float _139 = 255.0f * _3362;
            precise float _140 = 1.0f - _3366;
            precise float _141 = _3343 - _3370;
            uint _3411 = uint(_128);
            precise float _142 = _134 - _3345;
            precise float _143 = _3345 - _3372;
            precise float _144 = _3344 - _3371;
            uint _3416 = uint(_136);
            precise float _145 = _140 - _3365;
            precise float _146 = _132 - _3354;
            precise float _147 = _3354 - _3365;
            precise float _148 = _145 - _3367;
            float _3420 = clamp(_148, 0.0f, 1.0f);
            float _3421 = asfloat(((_3399 == _3400) && _3259) ? 1065353216u : 0u);
            precise float _149 = _146 - _3356;
            precise float _150 = _3356 - _3367;
            precise float _151 = _3366 - _3371;
            float _3427 = asfloat(((_3397 == _3411) && _3259) ? 1065353216u : 0u);
            precise float _152 = _3366 - mad(_3421, _144, _3371);
            precise float _153 = _3365 - _3370;
            float _3429 = asfloat(((_3381 == _3384) && _3259) ? 1065353216u : 0u);
            float _3432 = float(_3381);
            uint _3435 = uint(_137);
            precise float _154 = _3365 - mad(_3429, _141, _3370);
            precise float _155 = _3367 - mad(_3427, _143, _3372);
            precise float _156 = float(_3384) - _3432;
            precise float _157 = _3367 - _3372;
            float _3436 = asfloat(((_3381 == _3416) && _3259) ? 1065353216u : 0u);
            precise float _158 = _3436 * _153;
            float _3442 = float(_3399);
            precise float _159 = (-0.0f) - (_158);
            precise float _160 = _3429 * _141;
            float _3449 = _160;
            precise float _161 = float(_3400) - _3442;
            uint _3452 = uint(_138);
            uint _3454 = uint(_129);
            float _3456 = asfloat(((_3399 == _3435) && _3259) ? 1065353216u : 0u);
            precise float _162 = _3456 * _151;
            uint _3462 = uint(_127);
            uint _3463 = uint(_139);
            precise float _163 = clamp(_149, 0.0f, 1.0f) - _3420;
            precise float _164 = (-0.0f) - (_162);
            precise float _165 = _3421 * _144;
            float _3468 = _165;
            float _3469 = float(_3397);
            precise float _166 = float(_3411) - _3469;
            float _3477 = asfloat(((_3397 == _3452) && _3259) ? 1065353216u : 0u);
            precise float _167 = _3477 * _157;
            float _3482 = frac(mad(2048.0f, _2957, -0.5f));
            float _3484 = (_3482 >= 1.0f) ? 0.999999940395355224609375f : _3482;
            precise float _168 = (-0.0f) - (_167);
            precise float _169 = 1.0f - _3371;
            precise float _170 = _3427 * _143;
            float _3491 = _170;
            float _3493 = float(_3452);
            precise float _171 = _169 - _3370;
            float _3494 = float(_3416);
            precise float _172 = _171 - _3372;
            float _3496 = clamp(_172, 0.0f, 1.0f);
            precise float _173 = float(_3454) - _3494;
            precise float _174 = clamp(_142, 0.0f, 1.0f) - _3496;
            float _3499 = asfloat(((_3416 == _3454) && _3259) ? 1065353216u : 0u);
            uint _3501 = uint(_130);
            precise float _175 = _3484 * _3449;
            bool _3503 = _3484 == 0.0f;
            float _3509 = float(_3435);
            precise float _176 = (-0.0f) - (_175);
            precise float _177 = _3484 * _3491;
            precise float _178 = float(_3501) - _3509;
            float _3516 = asfloat(((_3435 == _3501) && _3259) ? 1065353216u : 0u);
            uint _3519 = uint(_131);
            uint _3520 = _3381 * 128u;
            uint _3529 = tbl_6;
            bool _3531 = (_3529 >> 31u) != 0u;
            uint _3542 = _3531 ? (_3529 << 4u) : ld_1;
            uint _3543 = _3520 + _3542;
            uint _3546 = min((_3531 ? HEAP_VIEW_SLOT : _3529), NULL_SLOT);
            uint _3550 = min(((_3543 < _3542) ? _3520 : _3543), 2147483584u) >> 2u;
            float4 _3563 = asfloat(uint4(heap_bab(_3546).Load((_3550) << 2u), heap_bab(_3546).Load((_3550 + 1u) << 2u), heap_bab(_3546).Load((_3550 + 2u) << 2u), heap_bab(_3546).Load((_3550 + 3u) << 2u)));
            uint _3572 = _3520 + 120u;
            uint _3573 = _3572 + _3542;
            uint _3585 = _3520 + 16u;
            uint _3586 = _3585 + _3542;
            precise float _179 = float(_3519) - _3493;
            float _3596 = asfloat(((_3452 == _3519) && _3259) ? 1065353216u : 0u);
            precise float _180 = _3484 * _3468;
            uint _3602 = uint(_121);
            uint _3603 = uint(_135);
            precise float _181 = (-0.0f) - (_180);
            precise float _182 = (-0.0f) - (_177);
            uint _3607 = _3520 + 32u;
            uint _3608 = _3607 + _3542;
            float _3615 = asfloat(heap_bab(_3546).Load(min(((_3608 < _3542) ? _3607 : _3608), 2147483584u)));
            uint _3616 = _3520 + 36u;
            uint _3617 = _3616 + _3542;
            uint _3625 = _3520 + 40u;
            uint _3626 = _3625 + _3542;
            float _3637 = float(_3463);
            precise float _183 = float(_3603) - _3637;
            float _3645 = asfloat(((_3463 == _3603) && _3259) ? 1065353216u : 0u);
            float _3647 = asfloat(((_3602 == _3462) && _3259) ? 1065353216u : 0u);
            float _3651 = asfloat(_3313);
            precise float _184 = _3420 - mad(_3647, _174, _3496);
            precise float _185 = _3420 - _3496;
            float _3657 = float(_3602);
            precise float _186 = float(_3462) - _3657;
            float _3662 = asfloat(((_3602 == _3463) && _3259) ? 1065353216u : 0u);
            precise float _187 = _3662 * _185;
            float _3667 = frac(mad(2048.0f, _2959, -0.5f));
            float _3669 = (_3667 >= 1.0f) ? 0.999999940395355224609375f : _3667;
            precise float _188 = (-0.0f) - (_187);
            precise float _189 = _3647 * _174;
            float _3675 = _189;
            precise float _190 = _3484 * _3675;
            precise float _191 = (-0.0f) - (_190);
            float _3702 = mad(mad(mad(asfloat(((uint(mad(_3429, _156, _3432)) == uint(mad(_3499, _173, _3494))) && _3259) ? 1065353216u : 0u), mad(_3499, _147, _154), mad(_3429, _141, _159)), _3484, mad(_3436, _153, _176)), _3669, mad(_3484, _3449, _3370));
            float _3704 = mad(mad(mad(asfloat(((uint(mad(_3427, _166, _3469)) == uint(mad(_3596, _179, _3493))) && _3259) ? 1065353216u : 0u), mad(_3596, _150, _155), mad(_3427, _143, _168)), _3484, mad(_3477, _157, _182)), _3669, mad(_3484, _3491, _3372));
            float _3706 = mad(mad(mad(asfloat(((uint(mad(_3421, _161, _3442)) == uint(mad(_3516, _178, _3509))) && _3259) ? 1065353216u : 0u), mad(_3516, _133, _152), mad(_3421, _144, _164)), _3484, mad(_3456, _151, _181)), _3669, mad(_3484, _3468, _3371));
            float _3707 = mad(mad(mad(asfloat(((uint(mad(_3647, _186, _3657)) == uint(mad(_3645, _183, _3637))) && _3259) ? 1065353216u : 0u), mad(_3645, _163, _184), mad(_3647, _174, _188)), _3484, mad(_3662, _185, _191)), _3669, mad(_3484, _3675, _3496));
            uint _3708 = heap_bab(_3546).Load(min(((_3573 < _3542) ? _3572 : _3573), 2147483584u)) << 5u;
            bool _3710 = (1.0f == asfloat(heap_bab(_3546).Load(min(((_3586 < _3542) ? _3585 : _3586), 2147483584u)))) && _3259;
            float _3717 = mad(asfloat(_3710 ? asuint(_3563.x) : 1115684864u), _2957, asfloat(_3710 ? asuint(_3563.z) : 0u));
            float _3718 = asfloat(_3710 ? asuint(_3563.y) : 1115684864u);
            float _3719 = asfloat(_3710 ? asuint(_3563.w) : 0u);
            float _3720 = mad(_3718, _2924, _3719);
            bool _3721 = ((0.0f < _3651) || (0.0f > _3651)) ? false : true;
            uint _3751;
            uint _3752;
            uint _3753;
            if (_3721)
            {
                _3751 = 0u;
                _3752 = 0u;
                _3753 = 0u;
            }
            else
            {
                float4 _3733 = heap_tex2d(NonUniformResourceIndex(min(min((_3708 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_3718, _2959, _3719), _3720));
                float _3734 = _3733.y;
                float _3735 = _3733.z;
                float _3736 = _3733.w;
                float _195 = _3734 * _3651;
                bool _3739 = _3651 == 0.0f;
                precise float _196 = _3735 * _3651;
                precise float _197 = _3736 * _3651;
                _3751 = asuint(_196);
                _3752 = asuint(_197);
                _3753 = asuint(_195);
            }
            float _3754 = asfloat(_3312);
            bool _3758 = ((0.0f < _3754) || (0.0f > _3754)) ? false : true;
            uint _3783;
            uint _3784;
            uint _3785;
            if (_3758)
            {
                _3783 = _3751;
                _3784 = _3752;
                _3785 = _3753;
            }
            else
            {
                float4 _3769 = heap_tex2d(NonUniformResourceIndex(min(min((_3708 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_3717, _3720));
                _3783 = asuint(mad(_3769.z, _3754, asfloat(_3751)));
                _3784 = asuint(mad(_3769.w, _3754, asfloat(_3752)));
                _3785 = asuint(mad(_3769.y, _3754, asfloat(_3753)));
            }
            float _3786 = asfloat(_3783);
            precise float _201 = _3786 - asfloat(heap_bab(_3546).Load(min(((_3617 < _3542) ? _3616 : _3617), 2147483584u)));
            precise float _202 = _201 * _3615;
            float _3790 = _202;
            uint _3791 = asuint(_3790);
            float _3798 = (((1008981770u | _3791) & 2147483647u) == 0u) ? asfloat(1008981770u & _3791) : max(0.00999999977648258209228515625f, _3790);
            uint _3799 = _3399 * 128u;
            uint _3800 = _3799 + 16u;
            uint _3801 = _3800 + _3542;
            uint _3809 = _3799 + _3542;
            uint _3813 = min(((_3809 < _3542) ? _3799 : _3809), 2147483584u) >> 2u;
            float4 _3826 = asfloat(uint4(heap_bab(_3546).Load((_3813) << 2u), heap_bab(_3546).Load((_3813 + 1u) << 2u), heap_bab(_3546).Load((_3813 + 2u) << 2u), heap_bab(_3546).Load((_3813 + 3u) << 2u)));
            uint _3835 = _3799 + 120u;
            uint _3836 = _3835 + _3542;
            uint _3845 = _3799 + 32u;
            uint _3846 = _3845 + _3542;
            float _3853 = asfloat(heap_bab(_3546).Load(min(((_3846 < _3542) ? _3845 : _3846), 2147483584u)));
            uint _3854 = _3799 + 36u;
            uint _3855 = _3854 + _3542;
            uint _3863 = _3799 + 40u;
            uint _3864 = _3863 + _3542;
            uint _3873 = heap_bab(_3546).Load(min(((_3836 < _3542) ? _3835 : _3836), 2147483584u)) << 5u;
            bool _3874 = (1.0f == asfloat(heap_bab(_3546).Load(min(((_3801 < _3542) ? _3800 : _3801), 2147483584u)))) && _3259;
            float _3881 = mad(asfloat(_3874 ? asuint(_3826.x) : 1115684864u), _2957, asfloat(_3874 ? asuint(_3826.z) : 0u));
            float _3882 = asfloat(_3874 ? asuint(_3826.y) : 1115684864u);
            float _3883 = asfloat(_3874 ? asuint(_3826.w) : 0u);
            float _3884 = mad(_3882, _2924, _3883);
            uint _3914;
            uint _3915;
            uint _3916;
            if (_3721)
            {
                _3914 = 0u;
                _3915 = 0u;
                _3916 = 0u;
            }
            else
            {
                float4 _3896 = heap_tex2d(NonUniformResourceIndex(min(min((_3873 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_3882, _2959, _3883), _3884));
                float _3897 = _3896.y;
                float _3898 = _3896.z;
                float _3899 = _3896.w;
                float _206 = _3897 * _3651;
                bool _3902 = _3651 == 0.0f;
                precise float _207 = _3898 * _3651;
                precise float _208 = _3899 * _3651;
                _3914 = asuint(_207);
                _3915 = asuint(_208);
                _3916 = asuint(_206);
            }
            uint _3941;
            uint _3942;
            uint _3943;
            if (_3758)
            {
                _3941 = _3914;
                _3942 = _3915;
                _3943 = _3916;
            }
            else
            {
                float4 _3927 = heap_tex2d(NonUniformResourceIndex(min(min((_3873 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_3881, _3884));
                _3941 = asuint(mad(_3927.z, _3754, asfloat(_3914)));
                _3942 = asuint(mad(_3927.w, _3754, asfloat(_3915)));
                _3943 = asuint(mad(_3927.y, _3754, asfloat(_3916)));
            }
            float _3944 = asfloat(_3941);
            precise float _212 = _3944 - asfloat(heap_bab(_3546).Load(min(((_3855 < _3542) ? _3854 : _3855), 2147483584u)));
            precise float _213 = _212 * _3853;
            float _3948 = _213;
            uint _3949 = asuint(_3948);
            uint _3950 = _3397 * 128u;
            uint _3951 = _3950 + 16u;
            uint _3952 = _3951 + _3542;
            uint _3960 = _3950 + _3542;
            uint _3964 = min(((_3960 < _3542) ? _3950 : _3960), 2147483584u) >> 2u;
            float4 _3977 = asfloat(uint4(heap_bab(_3546).Load((_3964) << 2u), heap_bab(_3546).Load((_3964 + 1u) << 2u), heap_bab(_3546).Load((_3964 + 2u) << 2u), heap_bab(_3546).Load((_3964 + 3u) << 2u)));
            uint _3986 = _3950 + 120u;
            uint _3987 = _3986 + _3542;
            uint _3996 = _3950 + 32u;
            uint _3997 = _3996 + _3542;
            float _4004 = asfloat(heap_bab(_3546).Load(min(((_3997 < _3542) ? _3996 : _3997), 2147483584u)));
            uint _4005 = _3950 + 36u;
            uint _4006 = _4005 + _3542;
            uint _4014 = _3950 + 40u;
            uint _4015 = _4014 + _3542;
            bool _4024 = (1.0f == asfloat(heap_bab(_3546).Load(min(((_3952 < _3542) ? _3951 : _3952), 2147483584u)))) && _3259;
            float _4035 = (((1008981770u | _3949) & 2147483647u) == 0u) ? asfloat(1008981770u & _3949) : max(0.00999999977648258209228515625f, _3948);
            uint _4036 = heap_bab(_3546).Load(min(((_3987 < _3542) ? _3986 : _3987), 2147483584u)) << 5u;
            float _4037 = asfloat(_4024 ? asuint(_3977.y) : 1115684864u);
            float _4038 = asfloat(_4024 ? asuint(_3977.w) : 0u);
            float _4039 = mad(_4037, _2924, _4038);
            float _4042 = mad(asfloat(_4024 ? asuint(_3977.x) : 1115684864u), _2957, asfloat(_4024 ? asuint(_3977.z) : 0u));
            uint _4072;
            uint _4073;
            uint _4074;
            if (_3721)
            {
                _4072 = 0u;
                _4073 = 0u;
                _4074 = 0u;
            }
            else
            {
                float4 _4054 = heap_tex2d(NonUniformResourceIndex(min(min((_4036 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_4037, _2959, _4038), _4039));
                float _4055 = _4054.y;
                float _4056 = _4054.z;
                float _4057 = _4054.w;
                float _217 = _4055 * _3651;
                bool _4060 = _3651 == 0.0f;
                precise float _218 = _4056 * _3651;
                precise float _219 = _4057 * _3651;
                _4072 = asuint(_218);
                _4073 = asuint(_219);
                _4074 = asuint(_217);
            }
            uint _4099;
            uint _4100;
            uint _4101;
            if (_3758)
            {
                _4099 = _4072;
                _4100 = _4073;
                _4101 = _4074;
            }
            else
            {
                float4 _4085 = heap_tex2d(NonUniformResourceIndex(min(min((_4036 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_4042, _4039));
                _4099 = asuint(mad(_4085.z, _3754, asfloat(_4072)));
                _4100 = asuint(mad(_4085.w, _3754, asfloat(_4073)));
                _4101 = asuint(mad(_4085.y, _3754, asfloat(_4074)));
            }
            float _4102 = asfloat(_4099);
            precise float _223 = _4102 - asfloat(heap_bab(_3546).Load(min(((_4006 < _3542) ? _4005 : _4006), 2147483584u)));
            precise float _224 = _223 * _4004;
            float _4106 = _224;
            uint _4107 = asuint(_4106);
            float _4114 = (((1008981770u | _4107) & 2147483647u) == 0u) ? asfloat(1008981770u & _4107) : max(0.00999999977648258209228515625f, _4106);
            uint _4115 = _3602 * 128u;
            uint _4116 = _4115 + 16u;
            uint _4117 = _4116 + _3542;
            uint _4125 = _4115 + _3542;
            uint _4129 = min(((_4125 < _3542) ? _4115 : _4125), 2147483584u) >> 2u;
            float4 _4142 = asfloat(uint4(heap_bab(_3546).Load((_4129) << 2u), heap_bab(_3546).Load((_4129 + 1u) << 2u), heap_bab(_3546).Load((_4129 + 2u) << 2u), heap_bab(_3546).Load((_4129 + 3u) << 2u)));
            uint _4151 = _4115 + 120u;
            uint _4152 = _4151 + _3542;
            uint _4161 = _4115 + 32u;
            uint _4162 = _4161 + _3542;
            float _4169 = asfloat(heap_bab(_3546).Load(min(((_4162 < _3542) ? _4161 : _4162), 2147483584u)));
            uint _4170 = _4115 + 36u;
            uint _4171 = _4170 + _3542;
            uint _4179 = _4115 + 40u;
            uint _4180 = _4179 + _3542;
            float _4187 = asfloat(heap_bab(_3546).Load(min(((_4180 < _3542) ? _4179 : _4180), 2147483584u)));
            uint _4189 = heap_bab(_3546).Load(min(((_4152 < _3542) ? _4151 : _4152), 2147483584u)) << 5u;
            bool _4190 = (1.0f == asfloat(heap_bab(_3546).Load(min(((_4117 < _3542) ? _4116 : _4117), 2147483584u)))) && _3259;
            float _4197 = mad(asfloat(_4190 ? asuint(_4142.x) : 1115684864u), _2957, asfloat(_4190 ? asuint(_4142.z) : 0u));
            float _4198 = asfloat(_4190 ? asuint(_4142.y) : 1115684864u);
            float _4199 = asfloat(_4190 ? asuint(_4142.w) : 0u);
            float _4200 = mad(_4198, _2924, _4199);
            uint _4230;
            uint _4231;
            uint _4232;
            if (_3721)
            {
                _4230 = 0u;
                _4231 = 0u;
                _4232 = 0u;
            }
            else
            {
                float4 _4212 = heap_tex2d(NonUniformResourceIndex(min(min((_4189 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_4198, _2959, _4199), _4200));
                float _4213 = _4212.y;
                float _4214 = _4212.z;
                float _4215 = _4212.w;
                float _228 = _4213 * _3651;
                bool _4218 = _3651 == 0.0f;
                precise float _229 = _4214 * _3651;
                precise float _230 = _4215 * _3651;
                _4230 = asuint(_229);
                _4231 = asuint(_230);
                _4232 = asuint(_228);
            }
            uint _4257;
            uint _4258;
            uint _4259;
            if (_3758)
            {
                _4257 = _4230;
                _4258 = _4231;
                _4259 = _4232;
            }
            else
            {
                float4 _4243 = heap_tex2d(NonUniformResourceIndex(min(min((_4189 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_4197, _4200));
                _4257 = asuint(mad(_4243.z, _3754, asfloat(_4230)));
                _4258 = asuint(mad(_4243.w, _3754, asfloat(_4231)));
                _4259 = asuint(mad(_4243.y, _3754, asfloat(_4232)));
            }
            float _4260 = asfloat(_4257);
            precise float _234 = _4260 - asfloat(heap_bab(_3546).Load(min(((_4171 < _3542) ? _4170 : _4171), 2147483584u)));
            precise float _235 = _3798 * _3702;
            float _4265 = clamp(_235, 0.0f, 1.0f);
            uint _4266 = asuint(_4265);
            precise float _236 = _4035 * _3706;
            float _4271 = clamp(_236, 0.0f, 1.0f);
            uint _4272 = asuint(_4271);
            precise float _237 = _4114 * _3704;
            float _4277 = clamp(_237, 0.0f, 1.0f);
            uint _4278 = asuint(_4277);
            precise float _238 = (-0.20000000298023223876953125f) + asfloat(heap_bab(_3546).Load(min(((_3626 < _3542) ? _3625 : _3626), 2147483584u)));
            precise float _239 = (-0.20000000298023223876953125f) + asfloat(heap_bab(_3546).Load(min(((_3864 < _3542) ? _3863 : _3864), 2147483584u)));
            precise float _240 = (-0.20000000298023223876953125f) + asfloat(heap_bab(_3546).Load(min(((_4015 < _3542) ? _4014 : _4015), 2147483584u)));
            precise float _241 = (-0.20000000298023223876953125f) + _4187;
            precise float _242 = 1.75438594818115234375f * _238;
            precise float _243 = 1.75438594818115234375f * _239;
            uint _4285 = 332u + _2533;
            uint _4294 = 336u + _2533;
            float _4308 = asfloat(reversebits(60u));
            float _4311 = mad(-19.0f, clamp(_242, 0.0f, 1.0f), 20.0f);
            float _4312 = mad(-19.0f, clamp(_243, 0.0f, 1.0f), 20.0f);
            uint _4318 = min(64u, 2047u);
            float4 _4323 = heap_tex2d(min(min(((heap_bab(_2522).Load(min(((_4285 < _2533) ? 332u : _4285), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_4318), float2(mad(0.984375f, _2957, _4308), mad(0.984375f, _2959, _4308)));
            float _4324 = _4323.x;
            float _4325 = _4323.y;
            float _4326 = _4323.z;
            float4 _4334 = heap_tex2d(min(min(((heap_bab(_2522).Load(min(((_4294 < _2533) ? 336u : _4294), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_4318), float2(mad(0.9921875f, _2957, 0.00390625f), mad(0.9921875f, _2959, 0.00390625f)));
            float _4335 = _4334.x;
            float _4336 = _4334.y;
            float _4337 = _4334.z;
            precise float _244 = _234 * _4169;
            float _4341 = _244;
            uint _4342 = asuint(_4341);
            float _4349 = (((1008981770u | _4342) & 2147483647u) == 0u) ? asfloat(1008981770u & _4342) : max(0.00999999977648258209228515625f, _4341);
            precise float _245 = _4349 * _3707;
            float _4354 = clamp(_245, 0.0f, 1.0f);
            uint _4355 = asuint(_4354);
            float _4362 = (((_4266 | _4272) & 2147483647u) == 0u) ? asfloat(_4266 & _4272) : max(_4265, _4271);
            uint _4364 = asuint(_4362);
            float _4370 = (((_4364 | _4278) & 2147483647u) == 0u) ? asfloat(_4364 & _4278) : max(_4362, _4277);
            uint _4371 = asuint(_4370);
            float _246 = rcp(((((_4371 | _4355) & 2147483647u) == 0u) ? asfloat(_4371 & _4355) : max(_4370, _4354)));
            precise float _247 = _4265 * _246;
            bool _4380 = _246 == 0.0f;
            precise float _248 = _4271 * _246;
            precise float _249 = _4277 * _246;
            precise float _250 = _4354 * _246;
            precise float _251 = 1.75438594818115234375f * _240;
            precise float _252 = 1.75438594818115234375f * _241;
            float _4398 = log2(_247);
            float _4399 = mad(-19.0f, clamp(_251, 0.0f, 1.0f), 20.0f);
            float _4400 = mad(-19.0f, clamp(_252, 0.0f, 1.0f), 20.0f);
            float _4401 = log2(_248);
            float _4402 = log2(_249);
            precise float _253 = _4398 * _4311;
            float _4407 = log2(_250);
            precise float _254 = _4401 * _4312;
            precise float _255 = _4402 * _4399;
            precise float _256 = _4407 * _4400;
            precise float _257 = (-0.001000000047497451305389404296875f) + exp2(_253);
            precise float _258 = (-0.001000000047497451305389404296875f) + exp2(_254);
            precise float _259 = (-0.001000000047497451305389404296875f) + exp2(_255);
            precise float _260 = _257 + _258;
            precise float _261 = (-0.001000000047497451305389404296875f) + exp2(_256);
            precise float _262 = _259 + _261;
            precise float _263 = _260 + _262;
            float _264 = rcp(_263);
            precise float _265 = _257 * _264;
            bool _4425 = _264 == 0.0f;
            float _4428 = clamp(_265, 0.0f, 1.0f);
            precise float _266 = _258 * _264;
            float _4432 = clamp(_266, 0.0f, 1.0f);
            precise float _267 = _259 * _264;
            float _4436 = clamp(_267, 0.0f, 1.0f);
            precise float _268 = _261 * _264;
            float _4440 = clamp(_268, 0.0f, 1.0f);
            bool _4441 = 0.040449999272823333740234375f < _4324;
            bool _4442 = _4441 && _3258;
            float _269 = 0.054999999701976776123046875f + _4324;
            float _4443 = _4442 ? _269 : _261;
            float _270 = 0.947867333889007568359375f * _4443;
            float _4448 = _4442 ? log2(_4442 ? (_270) : _261) : _261;
            float _271 = 2.400000095367431640625f * _4448;
            float _4451 = _4442 ? (_271) : _261;
            float _272 = 0.077399380505084991455078125f * _4324;
            float _4457 = (_4441 ? false : _3258) ? (_272) : (_4442 ? exp2(_4451) : _4187);
            bool _4458 = 0.040449999272823333740234375f < _4325;
            bool _4459 = _4458 && _3258;
            float _273 = 0.054999999701976776123046875f + _4325;
            float _4460 = _4459 ? _273 : _4451;
            float _274 = 0.947867333889007568359375f * _4460;
            float _4465 = _4459 ? log2(_4459 ? (_274) : _4451) : _4451;
            float _275 = 2.400000095367431640625f * _4465;
            float _4468 = _4459 ? (_275) : _4451;
            float _276 = 0.077399380505084991455078125f * _4325;
            float _4474 = (_4458 ? false : _3258) ? (_276) : (_4459 ? exp2(_4468) : _4169);
            bool _4475 = 0.040449999272823333740234375f < _4326;
            bool _4476 = _4475 && _3258;
            float _277 = 0.054999999701976776123046875f + _4326;
            float _4477 = _4476 ? _277 : _4468;
            float _278 = 0.947867333889007568359375f * _4477;
            float _4482 = _4476 ? log2(_4476 ? (_278) : _4468) : _4468;
            float _279 = 2.400000095367431640625f * _4482;
            float _280 = 0.077399380505084991455078125f * _4326;
            float _4491 = (_4475 ? false : _3258) ? (_280) : (_4476 ? exp2(_4476 ? (_279) : _4468) : _4114);
            bool _4492 = 0.0f < _4428;
            uint _4817;
            uint _4818;
            uint _4819;
            uint _4820;
            uint _4821;
            uint _4822;
            uint _4823;
            uint _4824;
            uint _4825;
            if (_4492 ? false : true)
            {
                _4817 = 0u;
                _4818 = 0u;
                _4819 = 0u;
                _4820 = 0u;
                _4821 = 0u;
                _4822 = 0u;
                _4823 = 0u;
                _4824 = 0u;
                _4825 = 0u;
            }
            else
            {
                uint _4497 = _3520 + 52u;
                uint _4498 = _4497 + _3542;
                float _4505 = asfloat(heap_bab(_3546).Load(min(((_4498 < _3542) ? _4497 : _4498), 2147483584u)));
                uint _4506 = _3520 + 112u;
                uint _4507 = _4506 + _3542;
                uint _4516 = _3520 + 20u;
                uint _4517 = _4516 + _3542;
                float _4524 = asfloat(heap_bab(_3546).Load(min(((_4517 < _3542) ? _4516 : _4517), 2147483584u)));
                uint _4525 = _3520 + 24u;
                uint _4526 = _4525 + _3542;
                float _4533 = asfloat(heap_bab(_3546).Load(min(((_4526 < _3542) ? _4525 : _4526), 2147483584u)));
                uint _4534 = _3520 + 28u;
                uint _4535 = _4534 + _3542;
                float _4542 = asfloat(heap_bab(_3546).Load(min(((_4535 < _3542) ? _4534 : _4535), 2147483584u)));
                uint _4543 = _3520 + 44u;
                uint _4544 = _4543 + _3542;
                float _4551 = asfloat(heap_bab(_3546).Load(min(((_4544 < _3542) ? _4543 : _4544), 2147483584u)));
                uint _4552 = _3520 + 48u;
                uint _4553 = _4552 + _3542;
                float _4560 = asfloat(heap_bab(_3546).Load(min(((_4553 < _3542) ? _4552 : _4553), 2147483584u)));
                uint _4561 = _3520 + 116u;
                uint _4562 = _4561 + _3542;
                uint _4571 = heap_bab(_3546).Load(min(((_4507 < _3542) ? _4506 : _4507), 2147483584u)) << 5u;
                uint _4601;
                uint _4602;
                uint _4603;
                if (_3721)
                {
                    _4601 = 0u;
                    _4602 = 0u;
                    _4603 = 0u;
                }
                else
                {
                    float4 _4583 = heap_tex2d(NonUniformResourceIndex(min(min((_4571 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_3718, _2959, _3719), _3720));
                    float _4584 = _4583.x;
                    float _4585 = _4583.y;
                    float _4586 = _4583.z;
                    float _284 = _4584 * _3651;
                    bool _4589 = _3651 == 0.0f;
                    float _285 = _4585 * _3651;
                    float _286 = _4586 * _3651;
                    _4601 = asuint(_286);
                    _4602 = asuint(_285);
                    _4603 = asuint(_284);
                }
                uint _4628;
                uint _4629;
                uint _4630;
                if (_3758)
                {
                    _4628 = _4601;
                    _4629 = _4602;
                    _4630 = _4603;
                }
                else
                {
                    float4 _4614 = heap_tex2d(NonUniformResourceIndex(min(min((_4571 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_3717, _3720));
                    _4628 = asuint(mad(_4614.z, _3754, asfloat(_4601)));
                    _4629 = asuint(mad(_4614.y, _3754, asfloat(_4602)));
                    _4630 = asuint(mad(_4614.x, _3754, asfloat(_4603)));
                }
                float _4631 = asfloat(_4629);
                float _290 = 0.7153999805450439453125f * _4631;
                float _4635 = asfloat(_3784);
                float _291 = 1.0f - _4635;
                float _292 = _4505 * _4474;
                bool _4637 = _4505 == 0.0f;
                float _293 = _4505 * _4457;
                float _4644 = asfloat(_4630);
                float _294 = _4505 * _4491;
                bool _4649 = _4492 && _3259;
                float _295 = _4524 * _4635;
                bool _4653 = _4635 == 0.0f;
                float _4655 = _295;
                float _4656 = asfloat(_4628);
                float _4657 = mad(0.07209999859333038330078125f, _4656, mad(0.2125000059604644775390625f, _4644, _290));
                float _4658 = asfloat(((0.0f < _4524) && _4649) ? asuint(_291) : _3784);
                float _296 = _4560 * _4658;
                float _4662 = _296;
                float _297 = (-0.0f) - _4631;
                float _298 = (-0.0f) - _4644;
                float _299 = (-0.0f) - _4656;
                float _4666 = mad(mad(_292, _4657, _297), _4662, _4631);
                float _4667 = mad(mad(_293, _4657, _298), _4662, _4644);
                float _4668 = mad(mad(_294, _4657, _299), _4662, _4656);
                float _300 = _4533 * _4335;
                bool _4669 = _4533 == 0.0f;
                float _301 = _4533 * _4336;
                float _302 = 0.7153999805450439453125f * _4666;
                float _303 = _4533 * _4337;
                float _4682 = mad(0.07209999859333038330078125f, _4668, mad(0.2125000059604644775390625f, _4667, _302));
                float _304 = (-0.0f) - _4667;
                float _305 = (-0.0f) - _4666;
                float _306 = (-0.0f) - _4668;
                float _4686 = mad(mad(_300, _4682, _304), _4655, _4667);
                float _4687 = mad(mad(_301, _4682, _305), _4655, _4666);
                float _4688 = mad(mad(_303, _4682, _306), _4655, _4668);
                uint _4689 = heap_bab(_3546).Load(min(((_4562 < _3542) ? _4561 : _4562), 2147483584u)) << 5u;
                float _307 = _4686 * _4428;
                bool _4691 = _4428 == 0.0f;
                float _308 = _4687 * _4428;
                float _309 = _4688 * _4428;
                uint _4727;
                uint _4728;
                if (_3721)
                {
                    _4727 = 0u;
                    _4728 = 0u;
                }
                else
                {
                    float4 _4714 = heap_tex2d(NonUniformResourceIndex(min(min((_4689 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_3718, _2959, _3719), _3720));
                    float _4715 = _4714.x;
                    float _4716 = _4714.y;
                    float _313 = _4715 * _3651;
                    bool _4719 = _3651 == 0.0f;
                    float _314 = _4716 * _3651;
                    _4727 = asuint(_314);
                    _4728 = asuint(_313);
                }
                uint _4749;
                uint _4750;
                if (_3758)
                {
                    _4749 = _4727;
                    _4750 = _4728;
                }
                else
                {
                    float4 _4739 = heap_tex2d(NonUniformResourceIndex(min(min((_4689 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_3717, _3720));
                    _4749 = asuint(mad(_4739.y, _3754, asfloat(_4727)));
                    _4750 = asuint(mad(_4739.x, _3754, asfloat(_4728)));
                }
                float _4752 = mad(asfloat(_4749), 2.0f, -1.0f);
                float _4755 = mad(asfloat(_4750), 2.0f, -1.0f);
                float _318 = (-0.0f) - _4752;
                float _319 = _4755 * _4542;
                bool _4762 = _4542 == 0.0f;
                float _320 = _4752 * _4542;
                float _321 = (-0.0f) - _4755;
                float _4770 = mad(_321, _4755, mad(_318, _4752, 1.0f));
                uint _4771 = asuint(_4770);
                bool _4772 = ((1.0f < _4542) || (1.0f > _4542)) && _4649;
                precise float _322 = _4428 * _4635;
                float _4776 = _322;
                float _4785 = mad(asfloat(_4772 ? asuint(_319) : asuint(_4755)), 0.5f, 0.5f);
                float _4787 = mad(asfloat(_4772 ? asuint(_320) : asuint(_4752)), 0.5f, 0.5f);
                precise float _323 = _4776 * _4551;
                float _4793 = asfloat(_3785);
                float _324 = _4428 * _4793;
                float _325 = _4785 * _4428;
                float _326 = _4787 * _4428;
                float _4807 = mad(sqrt((((953267991u | _4771) & 2147483647u) == 0u) ? asfloat(953267991u & _4771) : max(9.9999997473787516355514526367188e-05f, _4770)), 0.5f, 0.5f);
                float _327 = _4807 * _4428;
                precise float _328 = _4428 * _3786;
                _4817 = asuint(_323);
                _4818 = asuint(_309);
                _4819 = asuint(_308);
                _4820 = asuint(_307);
                _4821 = asuint(_324);
                _4822 = asuint(_325);
                _4823 = asuint(_326);
                _4824 = asuint(_328);
                _4825 = asuint(_327);
            }
            bool _4826 = 0.0f < _4432;
            uint _5141;
            uint _5142;
            uint _5143;
            uint _5144;
            uint _5145;
            uint _5146;
            uint _5147;
            uint _5148;
            uint _5149;
            if (_4826 ? false : true)
            {
                _5141 = _4817;
                _5142 = _4818;
                _5143 = _4819;
                _5144 = _4820;
                _5145 = _4821;
                _5146 = _4822;
                _5147 = _4823;
                _5148 = _4824;
                _5149 = _4825;
            }
            else
            {
                uint _4831 = _3799 + 52u;
                uint _4832 = _4831 + _3542;
                float _4839 = asfloat(heap_bab(_3546).Load(min(((_4832 < _3542) ? _4831 : _4832), 2147483584u)));
                uint _4840 = _3799 + 112u;
                uint _4841 = _4840 + _3542;
                uint _4850 = _3799 + 20u;
                uint _4851 = _4850 + _3542;
                float _4858 = asfloat(heap_bab(_3546).Load(min(((_4851 < _3542) ? _4850 : _4851), 2147483584u)));
                uint _4859 = _3799 + 24u;
                uint _4860 = _4859 + _3542;
                float _4867 = asfloat(heap_bab(_3546).Load(min(((_4860 < _3542) ? _4859 : _4860), 2147483584u)));
                uint _4868 = _3799 + 28u;
                uint _4869 = _4868 + _3542;
                float _4876 = asfloat(heap_bab(_3546).Load(min(((_4869 < _3542) ? _4868 : _4869), 2147483584u)));
                uint _4877 = _3799 + 44u;
                uint _4878 = _4877 + _3542;
                uint _4886 = _3799 + 48u;
                uint _4887 = _4886 + _3542;
                float _4894 = asfloat(heap_bab(_3546).Load(min(((_4887 < _3542) ? _4886 : _4887), 2147483584u)));
                uint _4895 = _3799 + 116u;
                uint _4896 = _4895 + _3542;
                uint _4905 = heap_bab(_3546).Load(min(((_4841 < _3542) ? _4840 : _4841), 2147483584u)) << 5u;
                uint _4935;
                uint _4936;
                uint _4937;
                if (_3721)
                {
                    _4935 = 0u;
                    _4936 = 0u;
                    _4937 = 0u;
                }
                else
                {
                    float4 _4917 = heap_tex2d(NonUniformResourceIndex(min(min((_4905 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_3882, _2959, _3883), _3884));
                    float _4918 = _4917.x;
                    float _4919 = _4917.y;
                    float _4920 = _4917.z;
                    float _332 = _4918 * _3651;
                    bool _4923 = _3651 == 0.0f;
                    float _333 = _4919 * _3651;
                    float _334 = _4920 * _3651;
                    _4935 = asuint(_334);
                    _4936 = asuint(_333);
                    _4937 = asuint(_332);
                }
                uint _4962;
                uint _4963;
                uint _4964;
                if (_3758)
                {
                    _4962 = _4935;
                    _4963 = _4936;
                    _4964 = _4937;
                }
                else
                {
                    float4 _4948 = heap_tex2d(NonUniformResourceIndex(min(min((_4905 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_3881, _3884));
                    _4962 = asuint(mad(_4948.z, _3754, asfloat(_4935)));
                    _4963 = asuint(mad(_4948.y, _3754, asfloat(_4936)));
                    _4964 = asuint(mad(_4948.x, _3754, asfloat(_4937)));
                }
                float _4965 = asfloat(_4963);
                float _338 = 0.7153999805450439453125f * _4965;
                float _4969 = asfloat(_3942);
                float _339 = 1.0f - _4969;
                float _340 = _4839 * _4474;
                bool _4971 = _4839 == 0.0f;
                float _341 = _4839 * _4457;
                float _4978 = asfloat(_4964);
                float _342 = _4839 * _4491;
                bool _4983 = _4826 && _3259;
                float _343 = _4858 * _4969;
                bool _4987 = _4969 == 0.0f;
                float _4989 = _343;
                uint _4990 = heap_bab(_3546).Load(min(((_4896 < _3542) ? _4895 : _4896), 2147483584u)) << 5u;
                float _4991 = asfloat(_4962);
                float _4992 = mad(0.07209999859333038330078125f, _4991, mad(0.2125000059604644775390625f, _4978, _338));
                float _4993 = asfloat(((0.0f < _4858) && _4983) ? asuint(_339) : _3942);
                float _344 = _4894 * _4993;
                float _4997 = _344;
                float _345 = (-0.0f) - _4965;
                float _346 = (-0.0f) - _4978;
                float _347 = (-0.0f) - _4991;
                float _5001 = mad(mad(_340, _4992, _345), _4997, _4965);
                float _5002 = mad(mad(_341, _4992, _346), _4997, _4978);
                float _5003 = mad(mad(_342, _4992, _347), _4997, _4991);
                float _348 = _4867 * _4335;
                bool _5004 = _4867 == 0.0f;
                float _349 = _4867 * _4336;
                float _350 = 0.7153999805450439453125f * _5001;
                float _351 = _4867 * _4337;
                float _5017 = mad(0.07209999859333038330078125f, _5003, mad(0.2125000059604644775390625f, _5002, _350));
                float _352 = (-0.0f) - _5002;
                float _353 = (-0.0f) - _5001;
                float _354 = (-0.0f) - _5003;
                uint _5057;
                uint _5058;
                if (_3721)
                {
                    _5057 = 0u;
                    _5058 = 0u;
                }
                else
                {
                    float4 _5044 = heap_tex2d(NonUniformResourceIndex(min(min((_4990 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_3882, _2959, _3883), _3884));
                    float _5045 = _5044.x;
                    float _5046 = _5044.y;
                    float _358 = _5045 * _3651;
                    bool _5049 = _3651 == 0.0f;
                    float _359 = _5046 * _3651;
                    _5057 = asuint(_359);
                    _5058 = asuint(_358);
                }
                uint _5079;
                uint _5080;
                if (_3758)
                {
                    _5079 = _5057;
                    _5080 = _5058;
                }
                else
                {
                    float4 _5069 = heap_tex2d(NonUniformResourceIndex(min(min((_4990 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_3881, _3884));
                    _5079 = asuint(mad(_5069.y, _3754, asfloat(_5057)));
                    _5080 = asuint(mad(_5069.x, _3754, asfloat(_5058)));
                }
                float _5082 = mad(asfloat(_5079), 2.0f, -1.0f);
                float _5085 = mad(asfloat(_5080), 2.0f, -1.0f);
                precise float _363 = _4432 * _4969;
                float _364 = (-0.0f) - _5082;
                float _365 = _5082 * _4876;
                bool _5099 = _4876 == 0.0f;
                float _366 = _5085 * _4876;
                float _367 = (-0.0f) - _5085;
                float _5113 = mad(_367, _5085, mad(_364, _5082, 1.0f));
                uint _5114 = asuint(_5113);
                bool _5115 = ((1.0f < _4876) || (1.0f > _4876)) && _4983;
                _5141 = asuint(mad(_363, asfloat(heap_bab(_3546).Load(min(((_4878 < _3542) ? _4877 : _4878), 2147483584u))), asfloat(_4817)));
                _5142 = asuint(mad(mad(mad(_351, _5017, _354), _4989, _5003), _4432, asfloat(_4818)));
                _5143 = asuint(mad(mad(mad(_349, _5017, _353), _4989, _5001), _4432, asfloat(_4819)));
                _5144 = asuint(mad(mad(mad(_348, _5017, _352), _4989, _5002), _4432, asfloat(_4820)));
                _5145 = asuint(mad(_4432, asfloat(_3943), asfloat(_4821)));
                _5146 = asuint(mad(mad(asfloat(_5115 ? asuint(_366) : asuint(_5085)), 0.5f, 0.5f), _4432, asfloat(_4822)));
                _5147 = asuint(mad(mad(asfloat(_5115 ? asuint(_365) : asuint(_5082)), 0.5f, 0.5f), _4432, asfloat(_4823)));
                _5148 = asuint(mad(_4432, _3944, asfloat(_4824)));
                _5149 = asuint(mad(mad(sqrt((((953267991u | _5114) & 2147483647u) == 0u) ? asfloat(953267991u & _5114) : max(9.9999997473787516355514526367188e-05f, _5113)), 0.5f, 0.5f), _4432, asfloat(_4825)));
            }
            bool _5150 = 0.0f < _4436;
            uint _5465;
            uint _5466;
            uint _5467;
            uint _5468;
            uint _5469;
            uint _5470;
            uint _5471;
            uint _5472;
            uint _5473;
            if (_5150 ? false : true)
            {
                _5465 = _5141;
                _5466 = _5142;
                _5467 = _5143;
                _5468 = _5144;
                _5469 = _5145;
                _5470 = _5146;
                _5471 = _5147;
                _5472 = _5148;
                _5473 = _5149;
            }
            else
            {
                uint _5155 = _3950 + 52u;
                uint _5156 = _5155 + _3542;
                float _5163 = asfloat(heap_bab(_3546).Load(min(((_5156 < _3542) ? _5155 : _5156), 2147483584u)));
                uint _5164 = _3950 + 112u;
                uint _5165 = _5164 + _3542;
                uint _5174 = _3950 + 20u;
                uint _5175 = _5174 + _3542;
                float _5182 = asfloat(heap_bab(_3546).Load(min(((_5175 < _3542) ? _5174 : _5175), 2147483584u)));
                uint _5183 = _3950 + 24u;
                uint _5184 = _5183 + _3542;
                float _5191 = asfloat(heap_bab(_3546).Load(min(((_5184 < _3542) ? _5183 : _5184), 2147483584u)));
                uint _5192 = _3950 + 28u;
                uint _5193 = _5192 + _3542;
                float _5200 = asfloat(heap_bab(_3546).Load(min(((_5193 < _3542) ? _5192 : _5193), 2147483584u)));
                uint _5201 = _3950 + 44u;
                uint _5202 = _5201 + _3542;
                uint _5210 = _3950 + 48u;
                uint _5211 = _5210 + _3542;
                float _5218 = asfloat(heap_bab(_3546).Load(min(((_5211 < _3542) ? _5210 : _5211), 2147483584u)));
                uint _5219 = _3950 + 116u;
                uint _5220 = _5219 + _3542;
                uint _5229 = heap_bab(_3546).Load(min(((_5165 < _3542) ? _5164 : _5165), 2147483584u)) << 5u;
                uint _5259;
                uint _5260;
                uint _5261;
                if (_3721)
                {
                    _5259 = 0u;
                    _5260 = 0u;
                    _5261 = 0u;
                }
                else
                {
                    float4 _5241 = heap_tex2d(NonUniformResourceIndex(min(min((_5229 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_4037, _2959, _4038), _4039));
                    float _5242 = _5241.x;
                    float _5243 = _5241.y;
                    float _5244 = _5241.z;
                    float _371 = _5242 * _3651;
                    bool _5247 = _3651 == 0.0f;
                    float _372 = _5243 * _3651;
                    float _373 = _5244 * _3651;
                    _5259 = asuint(_373);
                    _5260 = asuint(_372);
                    _5261 = asuint(_371);
                }
                uint _5286;
                uint _5287;
                uint _5288;
                if (_3758)
                {
                    _5286 = _5259;
                    _5287 = _5260;
                    _5288 = _5261;
                }
                else
                {
                    float4 _5272 = heap_tex2d(NonUniformResourceIndex(min(min((_5229 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_4042, _4039));
                    _5286 = asuint(mad(_5272.z, _3754, asfloat(_5259)));
                    _5287 = asuint(mad(_5272.y, _3754, asfloat(_5260)));
                    _5288 = asuint(mad(_5272.x, _3754, asfloat(_5261)));
                }
                float _5289 = asfloat(_5287);
                float _377 = 0.7153999805450439453125f * _5289;
                float _5293 = asfloat(_4100);
                float _378 = 1.0f - _5293;
                float _379 = _5163 * _4474;
                bool _5295 = _5163 == 0.0f;
                float _380 = _5163 * _4457;
                float _5302 = asfloat(_5288);
                float _381 = _5163 * _4491;
                bool _5307 = _5150 && _3259;
                float _382 = _5182 * _5293;
                bool _5311 = _5293 == 0.0f;
                float _5313 = _382;
                uint _5314 = heap_bab(_3546).Load(min(((_5220 < _3542) ? _5219 : _5220), 2147483584u)) << 5u;
                float _5315 = asfloat(_5286);
                float _5316 = mad(0.07209999859333038330078125f, _5315, mad(0.2125000059604644775390625f, _5302, _377));
                float _5317 = asfloat(((0.0f < _5182) && _5307) ? asuint(_378) : _4100);
                float _383 = _5218 * _5317;
                float _5321 = _383;
                float _384 = (-0.0f) - _5289;
                float _385 = (-0.0f) - _5302;
                float _386 = (-0.0f) - _5315;
                float _5325 = mad(mad(_379, _5316, _384), _5321, _5289);
                float _5326 = mad(mad(_380, _5316, _385), _5321, _5302);
                float _5327 = mad(mad(_381, _5316, _386), _5321, _5315);
                float _387 = _5191 * _4335;
                bool _5328 = _5191 == 0.0f;
                float _388 = _5191 * _4336;
                float _389 = 0.7153999805450439453125f * _5325;
                float _390 = _5191 * _4337;
                float _5341 = mad(0.07209999859333038330078125f, _5327, mad(0.2125000059604644775390625f, _5326, _389));
                float _391 = (-0.0f) - _5326;
                float _392 = (-0.0f) - _5325;
                float _393 = (-0.0f) - _5327;
                uint _5381;
                uint _5382;
                if (_3721)
                {
                    _5381 = 0u;
                    _5382 = 0u;
                }
                else
                {
                    float4 _5368 = heap_tex2d(NonUniformResourceIndex(min(min((_5314 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_4037, _2959, _4038), _4039));
                    float _5369 = _5368.x;
                    float _5370 = _5368.y;
                    float _397 = _5369 * _3651;
                    bool _5373 = _3651 == 0.0f;
                    float _398 = _5370 * _3651;
                    _5381 = asuint(_398);
                    _5382 = asuint(_397);
                }
                uint _5403;
                uint _5404;
                if (_3758)
                {
                    _5403 = _5381;
                    _5404 = _5382;
                }
                else
                {
                    float4 _5393 = heap_tex2d(NonUniformResourceIndex(min(min((_5314 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_4042, _4039));
                    _5403 = asuint(mad(_5393.y, _3754, asfloat(_5381)));
                    _5404 = asuint(mad(_5393.x, _3754, asfloat(_5382)));
                }
                float _5406 = mad(asfloat(_5403), 2.0f, -1.0f);
                float _5409 = mad(asfloat(_5404), 2.0f, -1.0f);
                precise float _402 = _4436 * _5293;
                float _403 = (-0.0f) - _5406;
                float _404 = _5406 * _5200;
                bool _5423 = _5200 == 0.0f;
                float _405 = _5409 * _5200;
                float _406 = (-0.0f) - _5409;
                float _5437 = mad(_406, _5409, mad(_403, _5406, 1.0f));
                uint _5438 = asuint(_5437);
                bool _5439 = ((1.0f < _5200) || (1.0f > _5200)) && _5307;
                _5465 = asuint(mad(_402, asfloat(heap_bab(_3546).Load(min(((_5202 < _3542) ? _5201 : _5202), 2147483584u))), asfloat(_5141)));
                _5466 = asuint(mad(mad(mad(_390, _5341, _393), _5313, _5327), _4436, asfloat(_5142)));
                _5467 = asuint(mad(mad(mad(_388, _5341, _392), _5313, _5325), _4436, asfloat(_5143)));
                _5468 = asuint(mad(mad(mad(_387, _5341, _391), _5313, _5326), _4436, asfloat(_5144)));
                _5469 = asuint(mad(_4436, asfloat(_4101), asfloat(_5145)));
                _5470 = asuint(mad(mad(asfloat(_5439 ? asuint(_405) : asuint(_5409)), 0.5f, 0.5f), _4436, asfloat(_5146)));
                _5471 = asuint(mad(mad(asfloat(_5439 ? asuint(_404) : asuint(_5406)), 0.5f, 0.5f), _4436, asfloat(_5147)));
                _5472 = asuint(mad(_4436, _4102, asfloat(_5148)));
                _5473 = asuint(mad(mad(sqrt((((953267991u | _5438) & 2147483647u) == 0u) ? asfloat(953267991u & _5438) : max(9.9999997473787516355514526367188e-05f, _5437)), 0.5f, 0.5f), _4436, asfloat(_5149)));
            }
            bool _5474 = 0.0f < _4440;
            uint _5789;
            uint _5790;
            uint _5791;
            uint _5792;
            uint _5793;
            uint _5794;
            uint _5795;
            uint _5796;
            uint _5797;
            if (_5474 ? false : true)
            {
                _5789 = _5465;
                _5790 = _5466;
                _5791 = _5467;
                _5792 = _5468;
                _5793 = _5469;
                _5794 = _5470;
                _5795 = _5471;
                _5796 = _5472;
                _5797 = _5473;
            }
            else
            {
                uint _5479 = _4115 + 52u;
                uint _5480 = _5479 + _3542;
                float _5487 = asfloat(heap_bab(_3546).Load(min(((_5480 < _3542) ? _5479 : _5480), 2147483584u)));
                uint _5488 = _4115 + 112u;
                uint _5489 = _5488 + _3542;
                uint _5498 = _4115 + 20u;
                uint _5499 = _5498 + _3542;
                float _5506 = asfloat(heap_bab(_3546).Load(min(((_5499 < _3542) ? _5498 : _5499), 2147483584u)));
                uint _5507 = _4115 + 24u;
                uint _5508 = _5507 + _3542;
                float _5515 = asfloat(heap_bab(_3546).Load(min(((_5508 < _3542) ? _5507 : _5508), 2147483584u)));
                uint _5516 = _4115 + 28u;
                uint _5517 = _5516 + _3542;
                float _5524 = asfloat(heap_bab(_3546).Load(min(((_5517 < _3542) ? _5516 : _5517), 2147483584u)));
                uint _5525 = _4115 + 44u;
                uint _5526 = _5525 + _3542;
                uint _5534 = _4115 + 48u;
                uint _5535 = _5534 + _3542;
                float _5542 = asfloat(heap_bab(_3546).Load(min(((_5535 < _3542) ? _5534 : _5535), 2147483584u)));
                uint _5543 = _4115 + 116u;
                uint _5544 = _5543 + _3542;
                uint _5553 = heap_bab(_3546).Load(min(((_5489 < _3542) ? _5488 : _5489), 2147483584u)) << 5u;
                uint _5583;
                uint _5584;
                uint _5585;
                if (_3721)
                {
                    _5583 = 0u;
                    _5584 = 0u;
                    _5585 = 0u;
                }
                else
                {
                    float4 _5565 = heap_tex2d(NonUniformResourceIndex(min(min((_5553 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_4198, _2959, _4199), _4200));
                    float _5566 = _5565.x;
                    float _5567 = _5565.y;
                    float _5568 = _5565.z;
                    float _410 = _5566 * _3651;
                    bool _5571 = _3651 == 0.0f;
                    float _411 = _5567 * _3651;
                    float _412 = _5568 * _3651;
                    _5583 = asuint(_412);
                    _5584 = asuint(_411);
                    _5585 = asuint(_410);
                }
                uint _5610;
                uint _5611;
                uint _5612;
                if (_3758)
                {
                    _5610 = _5583;
                    _5611 = _5584;
                    _5612 = _5585;
                }
                else
                {
                    float4 _5596 = heap_tex2d(NonUniformResourceIndex(min(min((_5553 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_4197, _4200));
                    _5610 = asuint(mad(_5596.z, _3754, asfloat(_5583)));
                    _5611 = asuint(mad(_5596.y, _3754, asfloat(_5584)));
                    _5612 = asuint(mad(_5596.x, _3754, asfloat(_5585)));
                }
                float _5613 = asfloat(_5611);
                float _416 = 0.7153999805450439453125f * _5613;
                float _5617 = asfloat(_4258);
                float _417 = 1.0f - _5617;
                float _418 = _5487 * _4474;
                bool _5619 = _5487 == 0.0f;
                float _419 = _5487 * _4457;
                float _5626 = asfloat(_5612);
                float _420 = _5487 * _4491;
                bool _5631 = _5474 && _3259;
                float _421 = _5506 * _5617;
                bool _5635 = _5617 == 0.0f;
                float _5637 = _421;
                uint _5638 = heap_bab(_3546).Load(min(((_5544 < _3542) ? _5543 : _5544), 2147483584u)) << 5u;
                float _5639 = asfloat(_5610);
                float _5640 = mad(0.07209999859333038330078125f, _5639, mad(0.2125000059604644775390625f, _5626, _416));
                float _5641 = asfloat(((0.0f < _5506) && _5631) ? asuint(_417) : _4258);
                float _422 = _5542 * _5641;
                float _5645 = _422;
                float _423 = (-0.0f) - _5613;
                float _424 = (-0.0f) - _5626;
                float _425 = (-0.0f) - _5639;
                float _5649 = mad(mad(_418, _5640, _423), _5645, _5613);
                float _5650 = mad(mad(_419, _5640, _424), _5645, _5626);
                float _5651 = mad(mad(_420, _5640, _425), _5645, _5639);
                float _426 = _5515 * _4335;
                bool _5652 = _5515 == 0.0f;
                float _427 = _5515 * _4336;
                float _428 = 0.7153999805450439453125f * _5649;
                float _429 = _5515 * _4337;
                float _5665 = mad(0.07209999859333038330078125f, _5651, mad(0.2125000059604644775390625f, _5650, _428));
                float _430 = (-0.0f) - _5650;
                float _431 = (-0.0f) - _5649;
                float _432 = (-0.0f) - _5651;
                uint _5705;
                uint _5706;
                if (_3721)
                {
                    _5705 = 0u;
                    _5706 = 0u;
                }
                else
                {
                    float4 _5692 = heap_tex2d(NonUniformResourceIndex(min(min((_5638 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(mad(_4198, _2959, _4199), _4200));
                    float _5693 = _5692.x;
                    float _5694 = _5692.y;
                    float _436 = _5693 * _3651;
                    bool _5697 = _3651 == 0.0f;
                    float _437 = _5694 * _3651;
                    _5705 = asuint(_437);
                    _5706 = asuint(_436);
                }
                uint _5727;
                uint _5728;
                if (_3758)
                {
                    _5727 = _5705;
                    _5728 = _5706;
                }
                else
                {
                    float4 _5717 = heap_tex2d(NonUniformResourceIndex(min(min((_5638 >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(67u, 2047u))), float2(_4197, _4200));
                    _5727 = asuint(mad(_5717.y, _3754, asfloat(_5705)));
                    _5728 = asuint(mad(_5717.x, _3754, asfloat(_5706)));
                }
                float _5730 = mad(asfloat(_5727), 2.0f, -1.0f);
                float _5733 = mad(asfloat(_5728), 2.0f, -1.0f);
                float _441 = (-0.0f) - _5730;
                float _442 = _5730 * _5524;
                bool _5747 = _5524 == 0.0f;
                float _443 = _5733 * _5524;
                float _444 = (-0.0f) - _5733;
                float _5755 = mad(_444, _5733, mad(_441, _5730, 1.0f));
                uint _5756 = asuint(_5755);
                bool _5757 = ((1.0f < _5524) || (1.0f > _5524)) && _5631;
                precise float _445 = _4440 * _5617;
                _5789 = asuint(mad(_445, asfloat(heap_bab(_3546).Load(min(((_5526 < _3542) ? _5525 : _5526), 2147483584u))), asfloat(_5465)));
                _5790 = asuint(mad(mad(mad(_429, _5665, _432), _5637, _5651), _4440, asfloat(_5466)));
                _5791 = asuint(mad(mad(mad(_427, _5665, _431), _5637, _5649), _4440, asfloat(_5467)));
                _5792 = asuint(mad(mad(mad(_426, _5665, _430), _5637, _5650), _4440, asfloat(_5468)));
                _5793 = asuint(mad(_4440, asfloat(_4259), asfloat(_5469)));
                _5794 = asuint(mad(mad(asfloat(_5757 ? asuint(_443) : asuint(_5733)), 0.5f, 0.5f), _4440, asfloat(_5470)));
                _5795 = asuint(mad(mad(asfloat(_5757 ? asuint(_442) : asuint(_5730)), 0.5f, 0.5f), _4440, asfloat(_5471)));
                _5796 = asuint(mad(_4440, _4260, asfloat(_5472)));
                _5797 = asuint(mad(mad(sqrt((((953267991u | _5756) & 2147483647u) == 0u) ? asfloat(953267991u & _5756) : max(9.9999997473787516355514526367188e-05f, _5755)), 0.5f, 0.5f), _4440, asfloat(_5473)));
            }
            float _5798 = asfloat(_3311);
            float _446 = asfloat(_5797) + _5798;
            _5808 = _5789;
            _5809 = _5790;
            _5810 = _5791;
            _5811 = _5792;
            _5812 = _5793;
            _5813 = _3311;
            _5814 = asuint(_446);
            _5815 = asuint(mad(0.5f, _5798, asfloat(_5794)));
            _5816 = asuint(mad(0.5f, _5798, asfloat(_5795)));
            _5817 = _5796;
        }
        float _5818 = mad(-0.015625f, _68, 1.0f);
        precise float _447 = 0.015625f * _69;
        float _5819 = _447;
        float _5820 = frac(_5818);
        float _5822 = (_5820 >= 1.0f) ? 0.999999940395355224609375f : _5820;
        uint _5824 = ((uint(int(_92)) << 3u) + uint(int(_3129))) * 4u;
        uint _5833 = tbl_7;
        bool _5835 = (_5833 >> 31u) != 0u;
        uint _5846 = _5835 ? (_5833 << 4u) : ld_2;
        uint _5847 = _5824 + _5846;
        uint _5858 = heap_bab(min((_5835 ? HEAP_VIEW_SLOT : _5833), NULL_SLOT)).Load(min(((_5847 < _5846) ? _5824 : _5847), 2147483584u));
        uint _5860 = (_5858 << 24u) >> 24u;
        bool _5862 = _5860 == 255u;
        float _5863 = float(int(_5860 << 8u));
        precise float _448 = _5863 * _5818;
        bool _5864 = _5863 == 0.0f;
        uint _5868 = asuint(_448);
        precise float _449 = _5863 * _5819;
        uint _5872 = asuint(_449);
        uint _5877 = QuadReadLaneAt(_5872, 2u);
        precise float _450 = ddx(_448);
        precise float _451 = ddy(_448);
        precise float _452 = ddy(_449);
        precise float _453 = ddx(_449);
        precise float _454 = _450 * _450;
        precise float _455 = _451 * _451;
        float _5885 = mad(_453, _453, _454);
        uint _5886 = asuint(_5885);
        float _5887 = mad(_452, _452, _455);
        uint _5888 = asuint(_5887);
        uint _5890 = _5886 | _5888;
        bool _5892 = (_5890 & 2147483647u) == 0u;
        float _5900 = log2(_5892 ? asfloat(_5886 & _5888) : max(_5885, _5887));
        precise float _456 = _5900 - log2(_5892 ? asfloat(_5890) : min(_5885, _5887));
        precise float _457 = _456 * 0.5f;
        uint _5903 = 1073741824u | asuint(_457);
        precise float _458 = _3054 - (((_5903 & 2147483647u) == 0u) ? asfloat(_5903) : min(2.0f, _457));
        float _5908 = mad(0.5f, _5900, _458);
        float _5914 = ((asuint(_5908) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5908);
        precise float _459 = (-8.0f) + log2(_5863);
        uint _5918 = (_5858 >> 8u) & 4095u;
        float _5919 = float(int(uint(int(_5914))));
        precise float _460 = (-0.0f) - floor(_5819);
        float _5920 = mad(0.015625f, _69, _460);
        uint _5921 = _5858 >> 20u;
        precise float _461 = 1.0f + _5919;
        precise float _462 = _5914 - _5919;
        float _5923 = clamp(_462, 0.0f, 1.0f);
        uint _5965;
        uint _5966;
        uint _5967;
        uint _5968;
        uint _5969;
        if ((_5919 >= _459) || _5862)
        {
            _5965 = _5886;
            _5966 = _5877;
            _5967 = 15u;
            _5968 = 15u;
            _5969 = 15u;
        }
        else
        {
            uint _5928 = uint(_5919);
            uint _5929 = 31u & _5928;
            float _5936 = float(int(_5860 >> (_5929 & 31u)));
            uint _5948 = uint(int(mad(_5936, _5920, float(int(_5921 >> _5929)))));
            uint _5959 = asuint(heap_tex2d(min(min(((uint4(_1986, _1986, _1986, ld_10).w << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Load(int3(uint2(_5948, uint(int(mad(_5936, _5822, float(int(_5918 >> _5929)))))), _5928)).x);
            _5965 = _5959;
            _5966 = _5948;
            _5967 = (_5959 >> 4u) & 63u;
            _5968 = 15u & _5959;
            _5969 = (_5959 >> 10u) & 63u;
        }
        uint _6013;
        uint _6014;
        uint _6015;
        uint _6016;
        uint _6017;
        if ((_461 >= _459) || _5862)
        {
            _6013 = asuint(_459);
            _6014 = _5965;
            _6015 = 15u;
            _6016 = 15u;
            _6017 = 15u;
        }
        else
        {
            uint _5975 = uint(_461);
            uint _5976 = 31u & _5975;
            float _5983 = float(int(_5860 >> (_5976 & 31u)));
            uint _6007 = asuint(heap_tex2d(min(min(((uint4(_1986, _1986, _1986, ld_10).w << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Load(int3(uint2(uint(int(mad(_5983, _5920, float(int(_5921 >> _5976))))), uint(int(mad(_5983, _5822, float(int(_5918 >> _5976)))))), _5975)).x);
            _6013 = _5975;
            _6014 = asuint(_5983);
            _6015 = (_6007 >> 4u) & 63u;
            _6016 = (_6007 >> 10u) & 63u;
            _6017 = 15u & _6007;
        }
        bool _6019 = 15u == _5968;
        bool _6021 = _3111 ? (_3110 || _3057) : _3110;
        bool _6027 = 15u == _6017;
        float _6029 = asfloat(((15u != _5968) && _6021) ? 1065353216u : 0u);
        float _463 = asfloat(((15u != _6017) && _6021) ? 1065353216u : 0u) - _6029;
        float _6031 = mad(_463, _5923, _6029);
        uint _6245;
        uint _6246;
        uint _6247;
        uint _6248;
        uint _6249;
        uint _6250;
        uint _6251;
        uint _6252;
        uint _6253;
        uint _6254;
        if (_6027 ? false : (_6019 ? false : true))
        {
            _6245 = _3181;
            _6246 = asuint(_3183);
            _6247 = asuint(_3192);
            _6248 = asuint(_3196);
            _6249 = asuint(_3206);
            _6250 = asuint(_3129);
            _6251 = asuint(_463);
            _6252 = _6013;
            _6253 = _6014;
            _6254 = _5966;
        }
        else
        {
            precise float _464 = 1.0f - _2959;
            precise float _465 = 8.0f * _464;
            uint _6043 = 360u + _2533;
            uint _6051 = heap_bab(_2522).Load(min(((_6043 < _2533) ? 360u : _6043), 2147483584u));
            uint _6053 = (4294967292u & (uint(_465) << 1u)) + (uint(_3129) >> 1u);
            uint _6057 = ((_6051 < _6053) ? _6051 : _6053) << 2u;
            uint _6058 = 64u + _6057;
            uint _6059 = _6058 + _2533;
            uint _6068 = 128u + _6057;
            uint _6069 = _6068 + _2533;
            uint _6078 = 192u + _6057;
            uint _6079 = _6078 + _2533;
            uint _6088 = 256u + _6057;
            uint _6089 = _6088 + _2533;
            uint _6097 = heap_bab(_2522).Load(min(((_6089 < _2533) ? _6088 : _6089), 2147483584u));
            uint _6109;
            uint _6110;
            if (_6051 == 0u)
            {
                _6109 = asuint(_2957);
                _6110 = asuint(_2959);
            }
            else
            {
                precise float _466 = 4.0f * _2957;
                precise float _467 = 4.0f * _2959;
                precise float _468 = (-0.0f) - floor(_466);
                precise float _469 = (-0.0f) - floor(_467);
                _6109 = asuint(mad(_2957, 4.0f, _468));
                _6110 = asuint(mad(_2959, 4.0f, _469));
            }
            uint _6117 = min(78u, 2047u);
            float _6120 = asfloat(_6109);
            float _6121 = asfloat(_6110);
            float4 _6123 = heap_tex2d(NonUniformResourceIndex(min(min(((heap_bab(_2522).Load(min(((_6059 < _2533) ? _6058 : _6059), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(_6117)), float2(_6120, _6121));
            float4 _6134 = heap_tex2d(NonUniformResourceIndex(min(min(((heap_bab(_2522).Load(min(((_6069 < _2533) ? _6068 : _6069), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(_6117)), float2(_6120, _6121));
            float4 _6143 = heap_tex2d(NonUniformResourceIndex(min(min(((heap_bab(_2522).Load(min(((_6079 < _2533) ? _6078 : _6079), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(_6117)), float2(_6120, _6121));
            uint _6163;
            uint _6164;
            if ((0u != _6097) ? false : true)
            {
                _6163 = asuint(_6134.z);
                _6164 = asuint(_6143.z);
            }
            else
            {
                _6163 = asuint(heap_tex2d(NonUniformResourceIndex(min(min(((_6097 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(_6117)), float2(_6120, _6121)).y);
                _6164 = asuint(_6143.x);
            }
            float _482 = _3206 * _3206;
            float _483 = _3196 * _3196;
            float _484 = _3186 * _3186;
            float _6165 = mad(_6134.y, 2.0f, -1.0f);
            float _6166 = mad(_6134.x, 2.0f, -1.0f);
            float _485 = (-0.0f) - _6165;
            float _486 = (-0.0f) - _6166;
            float _6174 = mad(_486, _6166, mad(_485, _6165, 1.0f));
            uint _6175 = asuint(_6174);
            float _6176 = rsqrt(mad(_3209, _3209, mad(_3204, _3204, _482)));
            float _6184 = rsqrt(mad(_3200, _3200, mad(_3192, _3192, _483)));
            float _6185 = rsqrt(mad(_3180, _3180, mad(_3183, _3183, _484)));
            float _487 = _6176 * _3206;
            bool _6186 = _6176 == 0.0f;
            float _6189 = _487;
            float _488 = _6176 * _3204;
            float _489 = _6176 * _3209;
            float _490 = _6184 * _3196;
            bool _6196 = _6184 == 0.0f;
            float _6199 = _490;
            float _491 = _6165 * _6189;
            bool _6200 = _6165 == 0.0f;
            float _6204 = sqrt((((953267991u | _6175) & 2147483647u) == 0u) ? asfloat(953267991u & _6175) : max(9.9999997473787516355514526367188e-05f, _6174));
            float _492 = _6184 * _3192;
            float _493 = _6184 * _3200;
            float _494 = _6185 * _3186;
            bool _6211 = _6185 == 0.0f;
            float _6214 = _494;
            float _495 = _6165 * _6199;
            float _496 = _6185 * _3183;
            float _497 = _6185 * _3180;
            float _498 = _6165 * _6214;
            float _499 = 1.0f - _6143.y;
            _6245 = asuint(_499);
            _6246 = uint(_6027 ? (_6019 ? false : _6021) : (_6019 && _6021));
            _6247 = asuint(mad(mad(_6204, _497, mad(_6166, _496, _498)), 0.5f, 0.5f));
            _6248 = asuint(mad(mad(_6204, _493, mad(_6166, _492, _495)), 0.5f, 0.5f));
            _6249 = asuint(mad(mad(_6204, _489, mad(_6166, _488, _491)), 0.5f, 0.5f));
            _6250 = asuint(_6123.x);
            _6251 = asuint(_6123.y);
            _6252 = asuint(_6123.z);
            _6253 = _6163;
            _6254 = _6164;
        }
        uint _6259;
        uint _6260;
        uint _6261;
        uint _6262;
        uint _6263;
        uint _6264;
        uint _6265;
        uint _6266;
        uint _6267;
        uint _6268;
        if (_6027 || _6019)
        {
            _6259 = _6245;
            _6260 = _6246;
            _6261 = _6247;
            _6262 = _6248;
            _6263 = _6249;
            _6264 = _6250;
            _6265 = _6251;
            _6266 = _6252;
            _6267 = _6253;
            _6268 = _6254;
        }
        else
        {
            _6259 = 0u;
            _6260 = 1u;
            _6261 = 0u;
            _6262 = 0u;
            _6263 = 0u;
            _6264 = 0u;
            _6265 = 0u;
            _6266 = 0u;
            _6267 = 0u;
            _6268 = 0u;
        }
        uint _6593;
        uint _6594;
        uint _6595;
        uint _6596;
        uint _6597;
        uint _6598;
        uint _6599;
        uint _6600;
        uint _6601;
        if ((0u != _6260) ? false : true)
        {
            _6593 = _6259;
            _6594 = _6261;
            _6595 = _6262;
            _6596 = _6263;
            _6597 = _6264;
            _6598 = _6265;
            _6599 = _6266;
            _6600 = _6267;
            _6601 = _6268;
        }
        else
        {
            uint _6406;
            uint _6407;
            uint _6408;
            uint _6409;
            uint _6410;
            uint _6411;
            uint _6412;
            uint _6413;
            uint _6414;
            if (_6019)
            {
                _6406 = _6264;
                _6407 = _6265;
                _6408 = _6266;
                _6409 = _6261;
                _6410 = _6263;
                _6411 = _6262;
                _6412 = _6267;
                _6413 = _6259;
                _6414 = _6268;
            }
            else
            {
                float _6283 = float(_5860 >> (_5968 & 31u));
                precise float _500 = 0.01515151560306549072265625f + float(_5969 & 255u);
                precise float _501 = 0.01515151560306549072265625f + float(_5967 & 255u);
                precise float _502 = _6283 * _5920;
                bool _6284 = _6283 == 0.0f;
                precise float _503 = _6283 * _5822;
                uint _6294 = min(_3035, 2147483584u) >> 2u;
                float3 _6304 = asfloat(uint3(ld_11, ld_12, ld_13));
                precise float _504 = (-0.0f) - float(int(uint(int(_502))));
                precise float _505 = (-0.0f) - float(int(uint(int(_503))));
                float _6315 = mad(0.96969699859619140625f, mad(_6283, _5920, _504), _500);
                float _6316 = mad(0.96969699859619140625f, mad(_6283, _5822, _505), _501);
                uint _6321 = min(min(((asuint(_6304.x) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
                uint _6324_dummy_parameter;
                uint _6325;
                spvTextureSize(heap_tex2d(_6321), 0u, _6325);
                uint4 _6326 = uint4(spvTextureSize(heap_tex2d(_6321), 0u, _6324_dummy_parameter), _1986, _6325);
                uint _6330 = _6326.x - 1u;
                uint _6337 = ((_6330 >> 2u) & 16383u) | ((_6326.y - 1u) << 14u);
                uint _6350 = (((2415923116u | ((_6326.w - 1u) << 16u)) >> 12u) & 15u) & 31u;
                float _506 = rcp(float((((_6337 >> 14u) & 65535u) + 1u) >> _6350));
                float _507 = rcp(float((((((_6330 << 30u) >> 30u) | (_6337 << 2u)) & 65535u) + 1u) >> _6350));
                precise float _508 = 264.0f * _506;
                float _6357 = _508;
                precise float _509 = 264.0f * _507;
                float _6359 = _509;
                precise float _510 = _6357 * _6316;
                float _6363 = _510;
                precise float _511 = _6359 * _6315;
                float _6367 = _511;
                uint _6368 = min(78u, 2047u);
                float4 _6373 = heap_tex2d(_6321).SampleLevel(heap_sampler(_6368), float2(_6367, _6363), _5919);
                float4 _6387 = heap_tex2d(min(min(((asuint(_6304.y) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).SampleLevel(heap_sampler(_6368), float2(_6367, _6363), _5919);
                float4 _6401 = heap_tex2d(min(min(((asuint(_6304.z) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).SampleLevel(heap_sampler(_6368), float2(_6367, _6363), _5919);
                _6406 = asuint(_6373.x);
                _6407 = asuint(_6373.y);
                _6408 = asuint(_6373.z);
                _6409 = 1065353216u;
                _6410 = asuint(_6387.x);
                _6411 = asuint(_6387.y);
                _6412 = asuint(_6387.z);
                _6413 = asuint(_6401.y);
                _6414 = asuint(_6401.z);
            }
            uint _6547;
            uint _6548;
            uint _6549;
            uint _6550;
            uint _6551;
            uint _6552;
            uint _6553;
            uint _6554;
            uint _6555;
            if (_6027)
            {
                _6547 = _6259;
                _6548 = _6261;
                _6549 = _6262;
                _6550 = _6263;
                _6551 = _6264;
                _6552 = _6265;
                _6553 = _6266;
                _6554 = _6267;
                _6555 = _6268;
            }
            else
            {
                float _6424 = float(_5860 >> (_6017 & 31u));
                precise float _512 = 0.01515151560306549072265625f + float(_6016 & 255u);
                precise float _513 = 0.01515151560306549072265625f + float(_6015 & 255u);
                precise float _514 = _6424 * _5920;
                bool _6425 = _6424 == 0.0f;
                precise float _515 = _6424 * _5822;
                uint _6435 = min(_3035, 2147483584u) >> 2u;
                float3 _6445 = asfloat(uint3(ld_11, ld_12, ld_13));
                precise float _516 = (-0.0f) - float(int(uint(int(_514))));
                precise float _517 = (-0.0f) - float(int(uint(int(_515))));
                float _6456 = mad(0.96969699859619140625f, mad(_6424, _5920, _516), _512);
                float _6457 = mad(0.96969699859619140625f, mad(_6424, _5822, _517), _513);
                uint _6461 = min(min(((asuint(_6445.x) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
                uint _6464_dummy_parameter;
                uint _6465;
                spvTextureSize(heap_tex2d(_6461), 0u, _6465);
                uint4 _6466 = uint4(spvTextureSize(heap_tex2d(_6461), 0u, _6464_dummy_parameter), _1986, _6465);
                uint _6470 = _6466.x - 1u;
                uint _6477 = ((_6470 >> 2u) & 16383u) | ((_6466.y - 1u) << 14u);
                uint _6490 = (((2415923116u | ((_6466.w - 1u) << 16u)) >> 12u) & 15u) & 31u;
                float _518 = rcp(float((((_6477 >> 14u) & 65535u) + 1u) >> _6490));
                float _519 = rcp(float((((((_6470 << 30u) >> 30u) | (_6477 << 2u)) & 65535u) + 1u) >> _6490));
                precise float _520 = 264.0f * _518;
                float _6498 = _520;
                precise float _521 = 264.0f * _519;
                float _6500 = _521;
                precise float _522 = _6498 * _6457;
                float _6504 = _522;
                precise float _523 = _6500 * _6456;
                float _6508 = _523;
                uint _6514 = min(78u, 2047u);
                float4 _6519 = heap_tex2d(min(min(((asuint(_6445.z) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).SampleLevel(heap_sampler(_6514), float2(_6508, _6504), _461);
                float4 _6531 = heap_tex2d(min(min(((asuint(_6445.y) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).SampleLevel(heap_sampler(_6514), float2(_6508, _6504), _461);
                float4 _6540 = heap_tex2d(_6461).SampleLevel(heap_sampler(_6514), float2(_6508, _6504), _461);
                _6547 = asuint(_6519.y);
                _6548 = 1065353216u;
                _6549 = asuint(_6531.y);
                _6550 = asuint(_6531.x);
                _6551 = asuint(_6540.x);
                _6552 = asuint(_6540.y);
                _6553 = asuint(_6540.z);
                _6554 = asuint(_6531.z);
                _6555 = asuint(_6519.z);
            }
            float _6557 = asfloat(_6406);
            float _524 = asfloat(_6551) - _6557;
            float _6559 = asfloat(_6410);
            float _525 = asfloat(_6550) - _6559;
            float _6561 = asfloat(_6407);
            float _526 = asfloat(_6552) - _6561;
            float _6563 = asfloat(_6408);
            float _527 = asfloat(_6553) - _6563;
            float _6565 = asfloat(_6411);
            float _528 = asfloat(_6549) - _6565;
            float _6567 = asfloat(_6409);
            float _529 = asfloat(_6548) - _6567;
            float _6569 = asfloat(_6413);
            float _530 = asfloat(_6547) - _6569;
            float _6573 = asfloat(_6412);
            precise float _531 = asfloat(_6554) - _6573;
            float _6577 = asfloat(_6414);
            precise float _532 = asfloat(_6555) - _6577;
            _6593 = asuint(mad(_530, _5923, _6569));
            _6594 = asuint(mad(_529, _5923, _6567));
            _6595 = asuint(mad(_528, _5923, _6565));
            _6596 = asuint(mad(_525, _5923, _6559));
            _6597 = asuint(mad(_524, _5923, _6557));
            _6598 = asuint(mad(_526, _5923, _6561));
            _6599 = asuint(mad(_527, _5923, _6563));
            _6600 = asuint(mad(_531, _5923, _6573));
            _6601 = asuint(mad(_532, _5923, _6577));
        }
        precise float _533 = (-0.000244140625f) + _2959;
        precise float _534 = (-0.000244140625f) + _2957;
        precise float _535 = 0.000244140625f + _2957;
        precise float _536 = 0.000244140625f + _2959;
        precise float _537 = (-0.4941176474094390869140625f) + asfloat(_5817);
        float _6606 = asfloat(_5815);
        float _538 = asfloat(_6596) - _6606;
        float _6608 = asfloat(_5816);
        float _539 = asfloat(_6595) - _6608;
        float _6610 = asfloat(_5813);
        float _6618 = mad(asfloat(_6593), _6610, asfloat(_5812));
        uint _6619 = asuint(_6618);
        float _6620 = mad(_538, _6610, _6606);
        uint _6621 = asuint(_6620);
        float _6622 = mad(_539, _6610, _6608);
        uint _6623 = asuint(_6622);
        float _6626 = mad(asfloat(_6599), _6610, asfloat(_5809));
        uint _6627 = asuint(_6626);
        uint _6630 = min(min(((_3156 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
        float4 _6636 = heap_tex2d(_6630).SampleLevel(_11, float2(_534, _533), 1.0f);
        float _6637 = _6636.x;
        float _6638 = _6636.y;
        float _6639 = _6636.z;
        float _6640 = _6636.w;
        float4 _6642 = heap_tex2d(_6630).SampleLevel(_11, float2(_534, _536), 1.0f);
        float _6643 = _6642.x;
        float _6644 = _6642.y;
        float _6645 = _6642.z;
        float _6646 = _6642.w;
        float4 _6648 = heap_tex2d(_6630).SampleLevel(_11, float2(_535, _536), 1.0f);
        float _6649 = _6648.x;
        float _6650 = _6648.y;
        float _6651 = _6648.z;
        float _6652 = _6648.w;
        float4 _6654 = heap_tex2d(_6630).SampleLevel(_11, float2(_535, _533), 1.0f);
        float _6655 = _6654.x;
        float _6656 = _6654.y;
        float _6657 = _6654.z;
        float _6658 = _6654.w;
        float _6661 = mad(asfloat(_6598), _6610, asfloat(_5810));
        uint _6662 = asuint(_6661);
        float _6665 = mad(asfloat(_6597), _6610, asfloat(_5811));
        uint _6666 = asuint(_6665);
        uint _6669 = min(min(((_3147 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
        float4 _6674 = heap_tex2d(_6669).SampleLevel(_11, float2(_535, _536), 0.0f);
        float _6675 = _6674.x;
        float _6676 = _6674.y;
        float _6677 = _6674.z;
        float4 _6679 = heap_tex2d(_6669).SampleLevel(_11, float2(_534, _536), 0.0f);
        float _6680 = _6679.x;
        float _6681 = _6679.y;
        float _6682 = _6679.z;
        float4 _6684 = heap_tex2d(_6669).SampleLevel(_11, float2(_534, _533), 0.0f);
        float _6685 = _6684.x;
        float _6686 = _6684.y;
        float _6687 = _6684.z;
        precise float _540 = 255.0f * _6638;
        precise float _541 = 255.0f * _6637;
        precise float _542 = 255.0f * _6639;
        precise float _543 = 255.0f * _6656;
        precise float _544 = 255.0f * _6650;
        uint _6698 = uint(_540);
        uint _6699 = uint(_541);
        precise float _545 = 255.0f * _6644;
        uint _6702 = uint(_543);
        precise float _546 = 255.0f * _6655;
        precise float _547 = 255.0f * _6649;
        precise float _548 = 255.0f * _6643;
        precise float _549 = 255.0f * _6640;
        float4 _6714 = heap_tex2d(_6669).SampleLevel(_11, float2(_535, _533), 0.0f);
        float _6715 = _6714.x;
        float _6716 = _6714.y;
        float _6717 = _6714.z;
        uint _6718 = uint(_545);
        uint _6719 = uint(_544);
        precise float _550 = 255.0f * _6646;
        uint _6722 = uint(_549);
        precise float _551 = 255.0f * _6658;
        uint _6725 = uint(_548);
        uint _6727 = uint(_547);
        uint _6728 = uint(_546);
        float _6729 = float(_6698);
        precise float _552 = 255.0f * _6652;
        float _6732 = float(_6718);
        precise float _553 = 255.0f * _6651;
        precise float _554 = 255.0f * _6645;
        precise float _555 = 255.0f * _6657;
        uint _6742 = uint(_550);
        uint _6743 = uint(_552);
        precise float _556 = float(_6702) - _6729;
        uint _6746 = uint(_551);
        precise float _557 = float(_6719) - _6732;
        float _6749 = float(_6699);
        float _6751 = float(_6725);
        float _6753 = asfloat(((_6698 == _6702) && _6021) ? 1065353216u : 0u);
        precise float _558 = 1.0f - _6686;
        uint _6757 = uint(_554);
        uint _6758 = uint(_553);
        precise float _559 = float(_6728) - _6749;
        precise float _560 = float(_6727) - _6751;
        float _6764 = asfloat(((_6718 == _6719) && _6021) ? 1065353216u : 0u);
        uint _6766 = uint(_542);
        uint _6767 = uint(_555);
        float _6768 = float(_6722);
        float _6770 = float(_6742);
        precise float _561 = float(_6746) - _6768;
        precise float _562 = float(_6743) - _6770;
        precise float _563 = _6681 - _6686;
        float _6781 = asfloat(((_6699 == _6728) && _6021) ? 1065353216u : 0u);
        precise float _564 = _558 - _6685;
        precise float _565 = 1.0f - _6676;
        float _6786 = float(_6766);
        float _6788 = float(_6757);
        float _6789 = asfloat(((_6725 == _6727) && _6021) ? 1065353216u : 0u);
        float _6792 = asfloat(((_6722 == _6746) && _6021) ? 1065353216u : 0u);
        precise float _566 = _564 - _6687;
        float _6794 = clamp(_566, 0.0f, 1.0f);
        precise float _567 = _6676 - _6681;
        precise float _568 = _565 - _6675;
        precise float _569 = float(_6758) - _6788;
        float _6799 = frac(mad(2048.0f, _2957, -0.5f));
        float _6801 = (_6799 >= 1.0f) ? 0.999999940395355224609375f : _6799;
        precise float _570 = _6680 - _6685;
        precise float _571 = float(_6767) - _6786;
        float _6807 = asfloat(((_6742 == _6743) && _6021) ? 1065353216u : 0u);
        float _6811 = asfloat(((_6698 == _6718) && _6021) ? 1065353216u : 0u);
        precise float _572 = _6811 * _563;
        float _6816 = asfloat(((_6766 == _6767) && _6021) ? 1065353216u : 0u);
        precise float _573 = _6675 - _6680;
        float _6818 = asfloat(((_6757 == _6758) && _6021) ? 1065353216u : 0u);
        float _6821 = asfloat(((_6699 == _6725) && _6021) ? 1065353216u : 0u);
        precise float _574 = _6821 * _570;
        precise float _575 = 1.0f - _6681;
        precise float _576 = _575 - _6680;
        precise float _577 = _568 - _6677;
        precise float _578 = _576 - _6682;
        float _6843 = clamp(_578, 0.0f, 1.0f);
        precise float _579 = clamp(_577, 0.0f, 1.0f) - _6843;
        precise float _580 = 1.0f - _6716;
        precise float _581 = _6716 - _6686;
        precise float _582 = _580 - _6715;
        precise float _583 = _6715 - _6685;
        precise float _584 = _6753 * _581;
        float _6848 = _584;
        precise float _585 = (-0.0f) - (_572);
        precise float _586 = _582 - _6717;
        precise float _587 = _6681 - mad(_6753, _581, _6686);
        precise float _588 = _6801 * _6848;
        bool _6852 = _6801 == 0.0f;
        precise float _589 = _6781 * _583;
        float _6859 = _589;
        precise float _590 = (-0.0f) - (_574);
        precise float _591 = _6680 - mad(_6781, _583, _6685);
        precise float _592 = (-0.0f) - (_588);
        precise float _593 = _6801 * _6859;
        precise float _594 = _6682 - _6687;
        precise float _595 = (-0.0f) - (_593);
        float _6872 = frac(mad(2048.0f, _2959, -0.5f));
        float _6874 = (_6872 >= 1.0f) ? 0.999999940395355224609375f : _6872;
        uint _6879 = _6698 * 128u;
        uint _6880 = _6879 + 80u;
        uint _6889 = tbl_6;
        bool _6891 = (_6889 >> 31u) != 0u;
        uint _6902 = _6891 ? (_6889 << 4u) : ld_1;
        uint _6903 = _6880 + _6902;
        uint _6906 = min((_6891 ? HEAP_VIEW_SLOT : _6889), NULL_SLOT);
        float _6913 = asfloat(heap_bab(_6906).Load(min(((_6903 < _6902) ? _6880 : _6903), 2147483584u)));
        precise float _596 = clamp(_586, 0.0f, 1.0f) - _6794;
        precise float _597 = _6717 - _6687;
        precise float _598 = _6677 - _6682;
        float _6914 = asfloat(((_6766 == _6757) && _6021) ? 1065353216u : 0u);
        precise float _599 = _6914 * _594;
        float _6920 = mad(mad(mad(asfloat(((uint(mad(_6753, _556, _6729)) == uint(mad(_6764, _557, _6732))) && _6021) ? 1065353216u : 0u), mad(_6764, _567, _587), mad(_6753, _581, _585)), _6801, mad(_6811, _563, _592)), _6874, mad(_6801, _6848, _6686));
        uint _6921 = _6699 * 128u;
        uint _6922 = _6921 + 60u;
        uint _6923 = _6922 + _6902;
        uint _6931 = _6921 + 80u;
        uint _6932 = _6931 + _6902;
        precise float _600 = _6843 - _6794;
        precise float _601 = _6816 * _597;
        float _6945 = _601;
        precise float _602 = (-0.0f) - (_599);
        uint _6947 = _6722 * 128u;
        uint _6948 = _6947 + 60u;
        uint _6949 = _6948 + _6902;
        uint _6957 = _6766 * 128u;
        uint _6958 = _6957 + 80u;
        uint _6959 = _6958 + _6902;
        uint _6967 = _6947 + 80u;
        uint _6968 = _6967 + _6902;
        precise float _603 = _6843 - mad(_6792, _596, _6794);
        float _6976 = asfloat(((_6722 == _6742) && _6021) ? 1065353216u : 0u);
        precise float _604 = _6976 * _600;
        precise float _605 = _6792 * _596;
        float _6984 = _605;
        precise float _606 = _6682 - mad(_6816, _597, _6687);
        uint _6985 = _6957 + 60u;
        uint _6986 = _6985 + _6902;
        precise float _607 = (-0.0f) - (_604);
        precise float _608 = _6801 * _6984;
        precise float _609 = _6801 * _6945;
        precise float _610 = (-0.0f) - (_608);
        precise float _611 = (-0.0f) - (_609);
        float _7011 = mad(mad(mad(asfloat(((uint(mad(_6781, _559, _6749)) == uint(mad(_6789, _560, _6751))) && _6021) ? 1065353216u : 0u), mad(_6789, _573, _591), mad(_6781, _583, _590)), _6801, mad(_6821, _570, _595)), _6874, mad(_6801, _6859, _6685));
        uint _7014 = _6879 + 60u;
        uint _7015 = _7014 + _6902;
        precise float _612 = (-10.0f) + _2210;
        float _7026 = mad(mad(mad(asfloat(((uint(mad(_6792, _561, _6768)) == uint(mad(_6807, _562, _6770))) && _6021) ? 1065353216u : 0u), mad(_6807, _579, _603), mad(_6792, _596, _607)), _6801, mad(_6976, _600, _610)), _6874, mad(_6801, _6984, _6794));
        float _7027 = mad(mad(mad(asfloat(((uint(mad(_6816, _571, _6786)) == uint(mad(_6818, _569, _6788))) && _6021) ? 1065353216u : 0u), mad(_6818, _598, _606), mad(_6816, _597, _602)), _6801, mad(_6914, _594, _611)), _6874, mad(_6801, _6945, _6687));
        precise float _613 = _6913 * _6920;
        bool _7029 = _6920 == 0.0f;
        float _7037 = mad(mad(asfloat(heap_bab(_6906).Load(min(((_6959 < _6902) ? _6958 : _6959), 2147483584u))), _7027, mad(asfloat(heap_bab(_6906).Load(min(((_6968 < _6902) ? _6967 : _6968), 2147483584u))), _7026, mad(asfloat(heap_bab(_6906).Load(min(((_6932 < _6902) ? _6931 : _6932), 2147483584u))), _7011, _613))), mad(asfloat(_6601), _6610, _537), 0.4941176474094390869140625f);
        float _7040 = asfloat(_5814);
        float _614 = asfloat(_6594) - _7040;
        precise float _615 = (-0.0f) - _612;
        precise float _616 = 0.20000000298023223876953125f * _615;
        precise float _617 = (_616) + 1.0f;
        float _7043 = clamp(_617, 0.0f, 1.0f);
        float _7048 = clamp(((asuint(_7037) & 2147483647u) == 0u) ? _7037 : max(_7037, _7037), 0.0f, 1.0f);
        uint _7049 = asuint(_7048);
        uint _7051 = asuint(mad(_614, _6610, _7040));
        float _7060 = (((1008981770u | _7049) & 2147483647u) == 0u) ? asfloat(1008981770u & _7049) : max(0.00999999977648258209228515625f, _7048);
        bool _7062 = 0.0f < _7043;
        uint _8175;
        uint _8176;
        uint _8177;
        uint _8178;
        uint _8179;
        uint _8180;
        uint _8181;
        uint _8182;
        if (_7062 ? false : true)
        {
            _8175 = _6627;
            _8176 = _6662;
            _8177 = _6666;
            _8178 = _6619;
            _8179 = _7051;
            _8180 = _6621;
            _8181 = _6623;
            _8182 = asuint(_6801);
        }
        else
        {
            uint _7067 = _6921 + 64u;
            uint _7068 = _7067 + _6902;
            uint _7072 = min(((_7068 < _6902) ? _7067 : _7068), 2147483584u) >> 2u;
            float4 _7085 = asfloat(uint4(heap_bab(_6906).Load((_7072) << 2u), heap_bab(_6906).Load((_7072 + 1u) << 2u), heap_bab(_6906).Load((_7072 + 2u) << 2u), heap_bab(_6906).Load((_7072 + 3u) << 2u)));
            float _7086 = _7085.x;
            float _7087 = _7085.y;
            uint _7088 = asuint(_7087);
            float _7089 = _7085.z;
            float _7090 = _7085.w;
            uint _7092 = 356u + _2533;
            uint _7100 = heap_bab(_2522).Load(min(((_7092 < _2533) ? 356u : _7092), 2147483584u));
            precise float _618 = _7043 * _7086;
            bool _7101 = _7043 == 0.0f;
            float _7105 = clamp(_618, 0.0f, 1.0f);
            precise float _619 = _7043 * _7087;
            float _7109 = clamp(_619, 0.0f, 1.0f);
            precise float _620 = _7109 + _7105;
            bool _7112 = (0.0f < _620) || (0.0f > _620);
            uint _7340;
            uint _7341;
            uint _7342;
            uint _7343;
            uint _7344;
            uint _7345;
            uint _7346;
            if (_7112 ? false : true)
            {
                _7340 = _6627;
                _7341 = _6662;
                _7342 = _6666;
                _7343 = _6619;
                _7344 = _7051;
                _7345 = _6621;
                _7346 = _6623;
            }
            else
            {
                float _7123 = (((1065353216u | _7088) & 2147483647u) == 0u) ? asfloat(1065353216u & _7088) : max(1.0f, _7087);
                float _7124 = mad(_6622, 2.0f, -1.0f);
                float _7125 = mad(_6620, 2.0f, -1.0f);
                float _621 = _7123 * _7043;
                float _7130 = clamp(_621, 0.0f, 1.0f);
                float _622 = (-0.0f) - _7124;
                float _623 = _7105 * _7011;
                bool _7133 = _7011 == 0.0f;
                float _624 = _7130 * _7011;
                float _7138 = _624;
                float _625 = (-0.0f) - _7125;
                float _7139 = mad(_625, _7125, mad(_622, _7124, 1.0f));
                uint _7140 = asuint(_7139);
                uint _7156 = tbl_8;
                bool _7158 = (_7156 >> 31u) != 0u;
                uint _7161 = min((_7158 ? HEAP_VIEW_SLOT : _7156), NULL_SLOT);
                uint _7172 = _7158 ? (_7156 << 4u) : ld_0;
                float _7177 = asfloat(ld_3);
                uint _7178 = 4u + _7172;
                float _7185 = asfloat(ld_4);
                uint _7186 = 8u + _7172;
                float _7193 = asfloat(ld_5);
                uint _7194 = _6921 + _6902;
                uint _7198 = min(((_7194 < _6902) ? _6921 : _7194), 2147483584u) >> 2u;
                float4 _7211 = asfloat(uint4(heap_bab(_6906).Load((_7198) << 2u), heap_bab(_6906).Load((_7198 + 1u) << 2u), heap_bab(_6906).Load((_7198 + 2u) << 2u), heap_bab(_6906).Load((_7198 + 3u) << 2u)));
                uint _7220 = _6921 + 16u;
                uint _7221 = _7220 + _6902;
                float _7229 = sqrt((((953267991u | _7140) & 2147483647u) == 0u) ? asfloat(953267991u & _7140) : max(9.9999997473787516355514526367188e-05f, _7139));
                float _626 = _7177 * _7177;
                float _7232 = sqrt(mad(_7193, _7193, mad(_7185, _7185, _626)));
                bool _7236 = (1.0f == asfloat(heap_bab(_6906).Load(min(((_7221 < _6902) ? _7220 : _7221), 2147483584u)))) && (_7112 && (_7062 && _6021));
                float _7243 = mad(asfloat(_7236 ? asuint(_7211.x) : 1115684864u), _2957, asfloat(_7236 ? asuint(_7211.z) : 0u));
                float _7246 = mad(asfloat(_7236 ? asuint(_7211.y) : 1115684864u), _2959, asfloat(_7236 ? asuint(_7211.w) : 0u));
                float _627 = _7243 * _7089;
                float _7250 = _627;
                float _628 = _7246 * _7090;
                float _7254 = _628;
                float _629 = _7250 * _7232;
                bool _7256 = _7232 == 0.0f;
                float _630 = _7254 * _7232;
                float4 _7272 = heap_tex2darray(min(min(((_7100 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(min(75u, 2047u)), float3(_629, _630, round(asfloat(heap_bab(_6906).Load(min(((_6923 < _6902) ? _6922 : _6923), 2147483584u))))));
                float _7276 = mad(_7272.y, 2.0f, -1.0f);
                float _7277 = mad(_7272.x, 2.0f, -1.0f);
                float _631 = _7138 * _7276;
                bool _7278 = _7138 == 0.0f;
                float _7281 = _631;
                float _632 = _7138 * _7277;
                float _7284 = _632;
                float _633 = (-0.0f) - (_623);
                float _7285 = mad(_633, _7277, 1.0f);
                float _634 = (-0.0f) - _7281;
                float _7287 = mad(_7281, _7109, _7124);
                float _7288 = mad(_7284, _7109, _7125);
                float _635 = _7285 * _6665;
                bool _7289 = _7285 == 0.0f;
                float _636 = _7285 * _6661;
                float _637 = (-0.0f) - _7284;
                float _7298 = mad(_637, _7284, mad(_634, _7281, 1.0f));
                uint _7299 = asuint(_7298);
                float _638 = _7287 * _7287;
                float _639 = 0.5f * _7287;
                float _640 = _7285 * _6626;
                float _641 = (-1.0f) + sqrt((((953267991u | _7299) & 2147483647u) == 0u) ? asfloat(953267991u & _7299) : max(9.9999997473787516355514526367188e-05f, _7298));
                float _7315 = mad(_641, _7109, 1.0f);
                float _642 = (-0.5f) + _7272.z;
                float _643 = 0.5f * _7288;
                float _644 = _7315 * _7229;
                float _7321 = _644;
                float _645 = 0.5f * _7321;
                float _7327 = rsqrt(mad(_7321, _7321, mad(_7288, _7288, _638)));
                float _646 = (-0.0f) - mad(mad(_642, _7011, 0.5f), 2.0f, -1.0f);
                float _7328 = mad(_646, _7105, 1.0f);
                float _647 = _7328 * _6618;
                _7340 = asuint(_640);
                _7341 = asuint(_636);
                _7342 = asuint(_635);
                _7343 = asuint(_647);
                _7344 = asuint(mad(_645, _7327, 0.5f));
                _7345 = asuint(mad(_643, _7327, 0.5f));
                _7346 = asuint(mad(_639, _7327, 0.5f));
            }
            uint _7347 = _6879 + 64u;
            uint _7348 = _7347 + _6902;
            uint _7352 = min(((_7348 < _6902) ? _7347 : _7348), 2147483584u) >> 2u;
            float4 _7365 = asfloat(uint4(heap_bab(_6906).Load((_7352) << 2u), heap_bab(_6906).Load((_7352 + 1u) << 2u), heap_bab(_6906).Load((_7352 + 2u) << 2u), heap_bab(_6906).Load((_7352 + 3u) << 2u)));
            float _7366 = _7365.x;
            float _7367 = _7365.y;
            uint _7368 = asuint(_7367);
            float _7369 = _7365.z;
            float _7370 = _7365.w;
            precise float _648 = _7043 * _7366;
            float _7374 = clamp(_648, 0.0f, 1.0f);
            precise float _649 = _7043 * _7367;
            float _7378 = clamp(_649, 0.0f, 1.0f);
            precise float _650 = _7378 + _7374;
            bool _7381 = (0.0f < _650) || (0.0f > _650);
            uint _7615;
            uint _7616;
            uint _7617;
            uint _7618;
            uint _7619;
            uint _7620;
            uint _7621;
            uint _7622;
            if (_7381 ? false : true)
            {
                _7615 = _7340;
                _7616 = _7341;
                _7617 = _7342;
                _7618 = _7343;
                _7619 = _7344;
                _7620 = _7345;
                _7621 = _7346;
                _7622 = asuint(_7090);
            }
            else
            {
                float _7392 = (((1065353216u | _7368) & 2147483647u) == 0u) ? asfloat(1065353216u & _7368) : max(1.0f, _7367);
                float _7394 = mad(asfloat(_7345), 2.0f, -1.0f);
                float _651 = _7392 * _7043;
                float _7399 = clamp(_651, 0.0f, 1.0f);
                float _7401 = mad(asfloat(_7346), 2.0f, -1.0f);
                float _652 = _7374 * _6920;
                float _653 = _7399 * _6920;
                float _7407 = _653;
                float _654 = (-0.0f) - _7401;
                float _655 = (-0.0f) - _7394;
                float _7410 = mad(_655, _7394, mad(_654, _7401, 1.0f));
                uint _7411 = asuint(_7410);
                uint _7420 = tbl_8;
                bool _7422 = (_7420 >> 31u) != 0u;
                uint _7425 = min((_7422 ? HEAP_VIEW_SLOT : _7420), NULL_SLOT);
                uint _7436 = _7422 ? (_7420 << 4u) : ld_0;
                float _7441 = asfloat(ld_3);
                uint _7442 = 4u + _7436;
                float _7449 = asfloat(ld_4);
                uint _7450 = 8u + _7436;
                float _7457 = asfloat(ld_5);
                uint _7458 = _6879 + _6902;
                uint _7462 = min(((_7458 < _6902) ? _6879 : _7458), 2147483584u) >> 2u;
                float4 _7475 = asfloat(uint4(heap_bab(_6906).Load((_7462) << 2u), heap_bab(_6906).Load((_7462 + 1u) << 2u), heap_bab(_6906).Load((_7462 + 2u) << 2u), heap_bab(_6906).Load((_7462 + 3u) << 2u)));
                uint _7484 = _6879 + 16u;
                uint _7485 = _7484 + _6902;
                float _7500 = sqrt((((953267991u | _7411) & 2147483647u) == 0u) ? asfloat(953267991u & _7411) : max(9.9999997473787516355514526367188e-05f, _7410));
                float _656 = _7441 * _7441;
                float _7503 = sqrt(mad(_7457, _7457, mad(_7449, _7449, _656)));
                bool _7507 = (1.0f == asfloat(heap_bab(_6906).Load(min(((_7485 < _6902) ? _7484 : _7485), 2147483584u)))) && (_7381 && (_7062 && _6021));
                float _7514 = mad(asfloat(_7507 ? asuint(_7475.x) : 1115684864u), _2957, asfloat(_7507 ? asuint(_7475.z) : 0u));
                float _7517 = mad(asfloat(_7507 ? asuint(_7475.y) : 1115684864u), _2959, asfloat(_7507 ? asuint(_7475.w) : 0u));
                float _657 = _7514 * _7369;
                float _7521 = _657;
                float _658 = _7517 * _7370;
                float _7525 = _658;
                float _659 = _7521 * _7503;
                bool _7527 = _7503 == 0.0f;
                float _660 = _7525 * _7503;
                float4 _7543 = heap_tex2darray(min(min(((_7100 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(min(75u, 2047u)), float3(_659, _660, round(asfloat(heap_bab(_6906).Load(min(((_7015 < _6902) ? _7014 : _7015), 2147483584u))))));
                float _7547 = mad(_7543.y, 2.0f, -1.0f);
                float _7548 = mad(_7543.x, 2.0f, -1.0f);
                float _661 = _7407 * _7547;
                bool _7549 = _7407 == 0.0f;
                float _7552 = _661;
                float _662 = _7407 * _7548;
                float _7555 = _662;
                float _663 = (-0.0f) - (_652);
                float _7556 = mad(_663, _7548, 1.0f);
                float _664 = (-0.0f) - _7552;
                float _7558 = mad(_7552, _7378, _7401);
                float _7559 = mad(_7555, _7378, _7394);
                float _7560 = asfloat(_7342);
                float _665 = _7556 * _7560;
                bool _7561 = _7556 == 0.0f;
                float _7566 = asfloat(_7341);
                float _666 = _7556 * _7566;
                float _667 = (-0.0f) - _7555;
                float _7571 = mad(_667, _7555, mad(_664, _7552, 1.0f));
                uint _7572 = asuint(_7571);
                float _668 = _7558 * _7558;
                float _669 = 0.5f * _7558;
                float _7575 = asfloat(_7340);
                float _670 = _7556 * _7575;
                float _671 = (-1.0f) + sqrt((((953267991u | _7572) & 2147483647u) == 0u) ? asfloat(953267991u & _7572) : max(9.9999997473787516355514526367188e-05f, _7571));
                float _672 = 0.5f * _7559;
                float _7591 = mad(_671, _7378, 1.0f);
                float _673 = (-0.5f) + _7543.z;
                float _674 = _7591 * _7500;
                float _7595 = _674;
                float _675 = 0.5f * _7595;
                float _7601 = rsqrt(mad(_7595, _7595, mad(_7559, _7559, _668)));
                float _676 = (-0.0f) - mad(mad(_673, _6920, 0.5f), 2.0f, -1.0f);
                float _7602 = mad(_676, _7374, 1.0f);
                float _7603 = asfloat(_7343);
                float _677 = _7602 * _7603;
                _7615 = asuint(_670);
                _7616 = asuint(_666);
                _7617 = asuint(_665);
                _7618 = asuint(_677);
                _7619 = asuint(mad(_675, _7601, 0.5f));
                _7620 = asuint(mad(_672, _7601, 0.5f));
                _7621 = asuint(mad(_669, _7601, 0.5f));
                _7622 = asuint(_7407);
            }
            uint _7623 = _6957 + 64u;
            uint _7624 = _7623 + _6902;
            uint _7628 = min(((_7624 < _6902) ? _7623 : _7624), 2147483584u) >> 2u;
            float4 _7641 = asfloat(uint4(heap_bab(_6906).Load((_7628) << 2u), heap_bab(_6906).Load((_7628 + 1u) << 2u), heap_bab(_6906).Load((_7628 + 2u) << 2u), heap_bab(_6906).Load((_7628 + 3u) << 2u)));
            float _7642 = _7641.x;
            float _7643 = _7641.y;
            uint _7644 = asuint(_7643);
            float _7645 = _7641.z;
            float _7646 = _7641.w;
            precise float _678 = _7043 * _7642;
            float _7650 = clamp(_678, 0.0f, 1.0f);
            precise float _679 = _7043 * _7643;
            float _7654 = clamp(_679, 0.0f, 1.0f);
            precise float _680 = _7654 + _7650;
            bool _7657 = (0.0f < _680) || (0.0f > _680);
            uint _7891;
            uint _7892;
            uint _7893;
            uint _7894;
            uint _7895;
            uint _7896;
            uint _7897;
            if (_7657 ? false : true)
            {
                _7891 = _7615;
                _7892 = _7616;
                _7893 = _7617;
                _7894 = _7618;
                _7895 = _7619;
                _7896 = _7620;
                _7897 = _7621;
            }
            else
            {
                float _7668 = (((1065353216u | _7644) & 2147483647u) == 0u) ? asfloat(1065353216u & _7644) : max(1.0f, _7643);
                float _7671 = mad(asfloat(_7621), 2.0f, -1.0f);
                float _681 = _7668 * _7043;
                float _7675 = clamp(_681, 0.0f, 1.0f);
                float _7677 = mad(asfloat(_7620), 2.0f, -1.0f);
                float _682 = _7650 * _7027;
                bool _7679 = _7027 == 0.0f;
                float _683 = (-0.0f) - _7671;
                float _684 = _7675 * _7027;
                float _7685 = _684;
                float _685 = (-0.0f) - _7677;
                float _7686 = mad(_685, _7677, mad(_683, _7671, 1.0f));
                uint _7687 = asuint(_7686);
                uint _7696 = tbl_8;
                bool _7698 = (_7696 >> 31u) != 0u;
                uint _7701 = min((_7698 ? HEAP_VIEW_SLOT : _7696), NULL_SLOT);
                uint _7712 = _7698 ? (_7696 << 4u) : ld_0;
                float _7717 = asfloat(ld_3);
                uint _7718 = 4u + _7712;
                float _7725 = asfloat(ld_4);
                uint _7726 = 8u + _7712;
                float _7733 = asfloat(ld_5);
                uint _7734 = _6957 + _6902;
                uint _7738 = min(((_7734 < _6902) ? _6957 : _7734), 2147483584u) >> 2u;
                float4 _7751 = asfloat(uint4(heap_bab(_6906).Load((_7738) << 2u), heap_bab(_6906).Load((_7738 + 1u) << 2u), heap_bab(_6906).Load((_7738 + 2u) << 2u), heap_bab(_6906).Load((_7738 + 3u) << 2u)));
                uint _7760 = _6957 + 16u;
                uint _7761 = _7760 + _6902;
                float _7776 = sqrt((((953267991u | _7687) & 2147483647u) == 0u) ? asfloat(953267991u & _7687) : max(9.9999997473787516355514526367188e-05f, _7686));
                float _686 = _7717 * _7717;
                float _7779 = sqrt(mad(_7733, _7733, mad(_7725, _7725, _686)));
                bool _7783 = (1.0f == asfloat(heap_bab(_6906).Load(min(((_7761 < _6902) ? _7760 : _7761), 2147483584u)))) && (_7657 && (_7062 && _6021));
                float _7790 = mad(asfloat(_7783 ? asuint(_7751.x) : 1115684864u), _2957, asfloat(_7783 ? asuint(_7751.z) : 0u));
                float _7793 = mad(asfloat(_7783 ? asuint(_7751.y) : 1115684864u), _2959, asfloat(_7783 ? asuint(_7751.w) : 0u));
                float _687 = _7790 * _7645;
                float _7797 = _687;
                float _688 = _7793 * _7646;
                float _7801 = _688;
                float _689 = _7797 * _7779;
                bool _7803 = _7779 == 0.0f;
                float _690 = _7801 * _7779;
                float4 _7819 = heap_tex2darray(min(min(((_7100 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(min(75u, 2047u)), float3(_689, _690, round(asfloat(heap_bab(_6906).Load(min(((_6986 < _6902) ? _6985 : _6986), 2147483584u))))));
                float _7823 = mad(_7819.y, 2.0f, -1.0f);
                float _7824 = mad(_7819.x, 2.0f, -1.0f);
                float _691 = _7685 * _7823;
                bool _7825 = _7685 == 0.0f;
                float _7828 = _691;
                float _692 = _7685 * _7824;
                float _7831 = _692;
                float _693 = (-0.0f) - (_682);
                float _7832 = mad(_693, _7824, 1.0f);
                float _694 = (-0.0f) - _7828;
                float _7834 = mad(_7828, _7654, _7671);
                float _7835 = mad(_7831, _7654, _7677);
                float _7836 = asfloat(_7617);
                float _695 = _7832 * _7836;
                bool _7837 = _7832 == 0.0f;
                float _7842 = asfloat(_7616);
                float _696 = _7832 * _7842;
                float _697 = (-0.0f) - _7831;
                float _7847 = mad(_697, _7831, mad(_694, _7828, 1.0f));
                uint _7848 = asuint(_7847);
                float _698 = _7834 * _7834;
                float _7849 = asfloat(_7615);
                float _699 = _7832 * _7849;
                float _700 = (-1.0f) + sqrt((((953267991u | _7848) & 2147483647u) == 0u) ? asfloat(953267991u & _7848) : max(9.9999997473787516355514526367188e-05f, _7847));
                float _701 = 0.5f * _7834;
                float _7865 = mad(_700, _7654, 1.0f);
                float _702 = (-0.5f) + _7819.z;
                float _703 = _7865 * _7776;
                float _7869 = _703;
                float _704 = 0.5f * _7869;
                float _7875 = rsqrt(mad(_7869, _7869, mad(_7835, _7835, _698)));
                float _705 = 0.5f * _7835;
                float _706 = (-0.0f) - mad(mad(_702, _7027, 0.5f), 2.0f, -1.0f);
                float _7878 = mad(_706, _7650, 1.0f);
                float _7879 = asfloat(_7618);
                float _707 = _7878 * _7879;
                _7891 = asuint(_699);
                _7892 = asuint(_696);
                _7893 = asuint(_695);
                _7894 = asuint(_707);
                _7895 = asuint(mad(_704, _7875, 0.5f));
                _7896 = asuint(mad(_705, _7875, 0.5f));
                _7897 = asuint(mad(_701, _7875, 0.5f));
            }
            uint _7898 = _6947 + 64u;
            uint _7899 = _7898 + _6902;
            uint _7903 = min(((_7899 < _6902) ? _7898 : _7899), 2147483584u) >> 2u;
            float4 _7916 = asfloat(uint4(heap_bab(_6906).Load((_7903) << 2u), heap_bab(_6906).Load((_7903 + 1u) << 2u), heap_bab(_6906).Load((_7903 + 2u) << 2u), heap_bab(_6906).Load((_7903 + 3u) << 2u)));
            float _7917 = _7916.x;
            float _7918 = _7916.y;
            uint _7919 = asuint(_7918);
            float _7920 = _7916.z;
            float _7921 = _7916.w;
            precise float _708 = _7043 * _7917;
            float _7925 = clamp(_708, 0.0f, 1.0f);
            precise float _709 = _7043 * _7918;
            float _7929 = clamp(_709, 0.0f, 1.0f);
            precise float _710 = _7929 + _7925;
            bool _7932 = (0.0f < _710) || (0.0f > _710);
            uint _8166;
            uint _8167;
            uint _8168;
            uint _8169;
            uint _8170;
            uint _8171;
            uint _8172;
            uint _8173;
            if (_7932 ? false : true)
            {
                _8166 = _7891;
                _8167 = _7892;
                _8168 = _7893;
                _8169 = _7894;
                _8170 = _7895;
                _8171 = _7896;
                _8172 = _7897;
                _8173 = _7622;
            }
            else
            {
                float _7943 = (((1065353216u | _7919) & 2147483647u) == 0u) ? asfloat(1065353216u & _7919) : max(1.0f, _7918);
                float _7945 = mad(asfloat(_7897), 2.0f, -1.0f);
                float _7947 = mad(asfloat(_7896), 2.0f, -1.0f);
                float _711 = _7943 * _7043;
                float _7952 = clamp(_711, 0.0f, 1.0f);
                float _712 = (-0.0f) - _7945;
                float _713 = _7925 * _7026;
                bool _7955 = _7026 == 0.0f;
                float _714 = _7952 * _7026;
                float _7960 = _714;
                float _715 = (-0.0f) - _7947;
                float _7961 = mad(_715, _7947, mad(_712, _7945, 1.0f));
                uint _7962 = asuint(_7961);
                uint _7978 = tbl_8;
                bool _7980 = (_7978 >> 31u) != 0u;
                uint _7983 = min((_7980 ? HEAP_VIEW_SLOT : _7978), NULL_SLOT);
                uint _7994 = _7980 ? (_7978 << 4u) : ld_0;
                float _7999 = asfloat(ld_3);
                uint _8000 = 4u + _7994;
                float _8007 = asfloat(ld_4);
                uint _8008 = 8u + _7994;
                float _8015 = asfloat(ld_5);
                uint _8016 = _6947 + _6902;
                uint _8020 = min(((_8016 < _6902) ? _6947 : _8016), 2147483584u) >> 2u;
                float4 _8033 = asfloat(uint4(heap_bab(_6906).Load((_8020) << 2u), heap_bab(_6906).Load((_8020 + 1u) << 2u), heap_bab(_6906).Load((_8020 + 2u) << 2u), heap_bab(_6906).Load((_8020 + 3u) << 2u)));
                uint _8042 = _6947 + 16u;
                uint _8043 = _8042 + _6902;
                float _8051 = sqrt((((953267991u | _7962) & 2147483647u) == 0u) ? asfloat(953267991u & _7962) : max(9.9999997473787516355514526367188e-05f, _7961));
                float _716 = _7999 * _7999;
                float _8054 = sqrt(mad(_8015, _8015, mad(_8007, _8007, _716)));
                bool _8058 = (1.0f == asfloat(heap_bab(_6906).Load(min(((_8043 < _6902) ? _8042 : _8043), 2147483584u)))) && (_7932 && (_7062 && _6021));
                float _8065 = mad(asfloat(_8058 ? asuint(_8033.x) : 1115684864u), _2957, asfloat(_8058 ? asuint(_8033.z) : 0u));
                float _8068 = mad(asfloat(_8058 ? asuint(_8033.y) : 1115684864u), _2959, asfloat(_8058 ? asuint(_8033.w) : 0u));
                float _717 = _8065 * _7920;
                float _8072 = _717;
                float _718 = _8068 * _7921;
                float _8076 = _718;
                float _719 = _8072 * _8054;
                bool _8078 = _8054 == 0.0f;
                float _720 = _8076 * _8054;
                float4 _8094 = heap_tex2darray(min(min(((_7100 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(min(75u, 2047u)), float3(_719, _720, round(asfloat(heap_bab(_6906).Load(min(((_6949 < _6902) ? _6948 : _6949), 2147483584u))))));
                float _8098 = mad(_8094.y, 2.0f, -1.0f);
                float _8099 = mad(_8094.x, 2.0f, -1.0f);
                float _721 = _7960 * _8098;
                bool _8100 = _7960 == 0.0f;
                float _8103 = _721;
                float _722 = _7960 * _8099;
                float _8106 = _722;
                float _723 = (-0.0f) - (_713);
                float _8107 = mad(_723, _8099, 1.0f);
                float _724 = (-0.0f) - _8103;
                float _8109 = mad(_8103, _7929, _7945);
                float _8110 = mad(_8106, _7929, _7947);
                float _8111 = asfloat(_7893);
                float _725 = _8107 * _8111;
                bool _8112 = _8107 == 0.0f;
                float _8117 = asfloat(_7892);
                float _726 = _8107 * _8117;
                float _727 = (-0.0f) - _8106;
                float _8122 = mad(_727, _8106, mad(_724, _8103, 1.0f));
                uint _8123 = asuint(_8122);
                float _728 = _8109 * _8109;
                float _8124 = asfloat(_7891);
                float _729 = _8107 * _8124;
                float _730 = (-1.0f) + sqrt((((953267991u | _8123) & 2147483647u) == 0u) ? asfloat(953267991u & _8123) : max(9.9999997473787516355514526367188e-05f, _8122));
                float _731 = 0.5f * _8109;
                float _8140 = mad(_730, _7929, 1.0f);
                float _732 = (-0.5f) + _8094.z;
                float _733 = _8140 * _8051;
                float _8144 = _733;
                float _734 = 0.5f * _8110;
                float _735 = 0.5f * _8144;
                float _8152 = rsqrt(mad(_8144, _8144, mad(_8110, _8110, _728)));
                float _736 = (-0.0f) - mad(mad(_732, _7026, 0.5f), 2.0f, -1.0f);
                float _8153 = mad(_736, _7925, 1.0f);
                float _8154 = asfloat(_7894);
                float _737 = _8153 * _8154;
                _8166 = asuint(_729);
                _8167 = asuint(_726);
                _8168 = asuint(_725);
                _8169 = asuint(_737);
                _8170 = asuint(mad(_735, _8152, 0.5f));
                _8171 = asuint(mad(_734, _8152, 0.5f));
                _8172 = asuint(mad(_731, _8152, 0.5f));
                _8173 = _7622;
            }
            _8175 = _8166;
            _8176 = _8167;
            _8177 = _8168;
            _8178 = _8169;
            _8179 = _8170;
            _8180 = _8171;
            _8181 = _8172;
            _8182 = _8173;
        }
        float _8188 = mad(asfloat(_8180), 2.0f, -1.0f);
        float _738 = 1.0f - _6031;
        float _8189 = asfloat(_8179);
        float _739 = _8189 + _8189;
        uint _8195 = min(64u, 2047u);
        float4 _8200 = heap_tex2d(min(min(((heap_bab(_2522).Load(min(((_3158 < _2533) ? 340u : _3158), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).SampleLevel(heap_sampler(_8195), float2(mad(0.99609375f, _2957, 0.001953125f), mad(0.99609375f, _2959, 0.001953125f)), 2.0f);
        float4 _8213 = heap_tex2d(min(min(((heap_bab(_2522).Load(min(((_3167 < _2533) ? 348u : _3167), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_8195), float2(mad(0.9921875f, _2957, 0.00390625f), mad(0.9921875f, _2959, 0.00390625f)));
        float _8217 = mad(asfloat(_8181), 2.0f, -1.0f);
        float _8218 = mad(_8200.y, -2.0f, 1.0f);
        float _8219 = mad(_8200.x, -2.0f, 1.0f);
        float _740 = _8218 * _6031;
        bool _8222 = _6031 == 0.0f;
        float _8224 = _740;
        float _741 = _8219 * _6031;
        float _8228 = mad(mad(_8200.z, 2.0f, -1.0f), _6031, _738);
        float _742 = rcp(_739);
        float _743 = _8217 * _8224;
        bool _8229 = _8217 == 0.0f;
        float _8234 = mad(_739, _8228, mad(_8188, _741, _743));
        float _744 = _8234 * _8217;
        bool _8235 = _8234 == 0.0f;
        float _8237 = _744;
        float _745 = _8234 * _8188;
        float _8240 = _745;
        float _746 = _8237 * _742;
        bool _8242 = _742 == 0.0f;
        float _747 = _8240 * _742;
        float _748 = (-0.0f) - _8218;
        float _8248 = mad(_748, _6031, _746);
        float _749 = (-0.0f) - _8219;
        float _8249 = mad(_749, _6031, _747);
        float _750 = _8234 - _8228;
        float _751 = _8248 * _8248;
        float _8252 = rsqrt(mad(_750, _750, mad(_8249, _8249, _751)));
        float _752 = _8252 * _8248;
        bool _8253 = _8252 == 0.0f;
        float _8256 = _752;
        float _753 = _8252 * _8249;
        float _8259 = _753;
        float _754 = (-0.0f) - _8256;
        float _755 = _8256 * _2644;
        bool _8261 = _8256 == 0.0f;
        float _756 = _8256 * _2641;
        float _757 = _8256 * _2654;
        float _758 = (-0.0f) - _8259;
        float _8268 = mad(_758, _8259, mad(_754, _8256, 1.0f));
        uint _8269 = asuint(_8268);
        float _8280 = sqrt((((953267991u | _8269) & 2147483647u) == 0u) ? asfloat(953267991u & _8269) : max(9.9999997473787516355514526367188e-05f, _8268));
        float _8281 = mad(_8280, TEXCOORD_2.y, mad(_8259, TEXCOORD_5.y, _755));
        float _8282 = mad(_8280, TEXCOORD_2.x, mad(_8259, TEXCOORD_5.x, _756));
        float _8283 = mad(_8280, TEXCOORD_2.z, mad(_8259, TEXCOORD_5.z, _757));
        float _759 = _8281 * _8281;
        float _8286 = rsqrt(mad(_8283, _8283, mad(_8282, _8282, _759)));
        float _760 = _8281 * _8286;
        bool _8288 = _8286 == 0.0f;
        float _761 = _8282 * _8286;
        float _762 = _8283 * _8286;
        precise float _763 = _7060 * _3114;
        _8305 = asuint(mad(asfloat(_6600), _6610, asfloat(_5808)));
        _8306 = _8175;
        _8307 = _8176;
        _8308 = _8177;
        _8309 = _8178;
        _8310 = asuint(_8213.x);
        _8311 = asuint(_7060);
        _8312 = asuint(_762);
        _8313 = asuint(_761);
        _8314 = asuint(_760);
        _8315 = asuint(_763);
        _8316 = _8182;
    }
    if (!_3122)
    {
        precise float _764 = 8.0f * _2957;
        precise float _765 = 8.0f * _2959;
        precise float _766 = 0.0041666668839752674102783203125f * _2476;
        bool _8323 = _2476 == 0.0f;
        float _8324 = _766;
        precise float _767 = 0.00208333344198763370513916015625f * _2476;
        uint _8328 = uint(_8324);
        uint _8330 = uint(gl_FragCoord.x);
        bool _8333 = IsHelperLane();
        uint _8334 = WaveReadFirstLane(_8328, _8333);
        bool _8335 = IsHelperLane();
        uint _8336 = _8335 ? _8328 : _8334;
        precise float _768 = 0.007407407276332378387451171875f * _2484;
        bool _8337 = _2484 == 0.0f;
        float _8338 = _768;
        uint _8340 = ((uint(int(_765)) << 3u) + uint(int(_764))) * 4u;
        uint _8349 = tbl_7;
        bool _8351 = (_8349 >> 31u) != 0u;
        uint _8362 = _8351 ? (_8349 << 4u) : ld_2;
        uint _8363 = _8340 + _8362;
        uint _8374 = heap_bab(min((_8351 ? HEAP_VIEW_SLOT : _8349), NULL_SLOT)).Load(min(((_8363 < _8362) ? _8340 : _8363), 2147483584u));
        precise float _769 = 1.0f / float(_8336);
        precise float _770 = 4294966784.0f * _769;
        uint _8378 = uint(_770);
        bool _8379 = IsHelperLane();
        uint _8380 = WaveReadFirstLane(_8378, _8379);
        uint _8381 = _8335 ? _8378 : _8380;
        float _8382 = mad(-0.015625f, _68, 1.0f);
        precise float _771 = 0.015625f * _69;
        float _8383 = _771;
        float _8385 = frac(_8382);
        float _772 = (-0.0f) - floor(_8383);
        uint _8402 = _8330 - (uint((uint64_t(_8330) * uint64_t(_8381 + uint((uint64_t(_8381) * uint64_t((-_8336) * _8381)) >> 32ull))) >> 32ull) * _8336);
        uint _8405 = (_8374 << 24u) >> 24u;
        float _8407 = float(int(_8405 << 8u));
        precise float _773 = _8407 * _8382;
        bool _8408 = _8407 == 0.0f;
        uint _8412 = asuint(_773);
        precise float _774 = _8407 * _8383;
        uint _8416 = asuint(_774);
        precise float _775 = ddy(_773);
        precise float _776 = ddx(_773);
        precise float _777 = ddy(_774);
        precise float _778 = ddx(_774);
        precise float _779 = _775 * _775;
        precise float _780 = _776 * _776;
        float _8432 = mad(_777, _777, _779);
        uint _8433 = asuint(_8432);
        float _8434 = mad(_778, _778, _780);
        uint _8435 = asuint(_8434);
        uint _8438 = _8435 | _8433;
        bool _8440 = (_8438 & 2147483647u) == 0u;
        float _8448 = log2(_8440 ? asfloat(_8435 & _8433) : max(_8434, _8432));
        precise float _781 = _8448 - log2(_8440 ? asfloat(_8438) : min(_8434, _8432));
        precise float _782 = _781 * 0.5f;
        uint _8451 = 1073741824u | asuint(_782);
        precise float _783 = _3054 - (((_8451 & 2147483647u) == 0u) ? asfloat(_8451) : min(2.0f, _782));
        float _8456 = mad(0.5f, _8448, _783);
        float _8463 = float(int(uint(int(((asuint(_8456) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _8456)))));
        uint _8464 = uint(_8463);
        uint _8465 = 31u & _8464;
        float _8471 = float(int(_8405 >> (_8465 & 31u)));
        precise float _784 = (-8.0f) + log2(_8407);
        bool _8477 = _3111 ? (_3110 || _3057) : _3110;
        uint _8479 = ((_8336 <= _8402) && _8477) ? (_8402 - _8336) : _8402;
        uint _8494 = ((_8463 < _784) && ((_8405 != 255u) && _8477)) ? _8464 : 15u;
        bool _8495 = uint(_767) == (((_8336 <= _8479) && _8477) ? (_8479 - _8336) : _8479);
        uint _8542;
        if (_8495 ? false : true)
        {
            _8542 = 0u;
        }
        else
        {
            uint _8500 = uint(_8338);
            uint _8501 = uint(gl_FragCoord.y);
            bool _8502 = IsHelperLane();
            uint _8503 = WaveReadFirstLane(_8500, _8502);
            bool _8504 = IsHelperLane();
            uint _8505 = _8504 ? _8500 : _8503;
            precise float _785 = 1.0f / float(_8505);
            precise float _786 = 4294966784.0f * _785;
            uint _8510 = uint(_786);
            bool _8511 = IsHelperLane();
            uint _8512 = WaveReadFirstLane(_8510, _8511);
            uint _8513 = _8504 ? _8510 : _8512;
            uint _8527 = _8501 - (uint((uint64_t(_8501) * uint64_t(_8513 + uint((uint64_t(_8513) * uint64_t((-_8505) * _8513)) >> 32ull))) >> 32ull) * _8505);
            bool _8530 = _8495 && _8477;
            uint _8532 = ((_8505 <= _8527) && _8530) ? (_8527 - _8505) : _8527;
            precise float _787 = 0.0037037036381661891937255859375f * _2484;
            _8542 = ((uint(_787) == (((_8505 <= _8532) && _8530) ? (_8532 - _8505) : _8532)) && _8530) ? 4294967295u : 0u;
        }
        if (!((4294967295u == _8542) ? ((15u != _8494) ? false : true) : true))
        {
            float _788 = rcp(_8338);
            float _789 = rcp(_8324);
            float _790 = gl_FragCoord.y * _788;
            float _791 = gl_FragCoord.x * _789;
            heap_rwtex2d(min(min(((asuint(_3051.x) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))[uint2(uint(_791), uint(_790))] = asfloat(1u + (((1048320u & (uint(float(int(uint(int(mad(_8471, (_8385 >= 1.0f) ? 0.999999940395355224609375f : _8385, float(int(((_8374 >> 8u) & 4095u) >> _8465)))))))) << 8u)) | (uint(float(int(uint(int(mad(_8471, mad(0.015625f, _69, _772), float(int((_8374 >> 20u) >> _8465)))))))) << 20u)) | (255u & _8494))).xxxx;
        }
    }
    precise float _792 = (-0.800000011920928955078125f) + _3118;
    float _8575 = asfloat(_8315);
    precise float _793 = _8575 * _3118;
    float _8579 = _793;
    uint _8580 = asuint(_8579);
    float _794 = TEXCOORD_5.y * TEXCOORD_5.y;
    float _795 = TEXCOORD_2.y * TEXCOORD_2.y;
    float _8582 = clamp(mad(-5.0f, _792, 1.0f), 0.0f, 1.0f);
    bool _8585 = _2850.x == 1.0f;
    bool _8586 = _2850.y == 1.0f;
    bool _8587 = _2850.z == 1.0f;
    bool _8588 = _2850.w == 1.0f;
    float _8599 = rsqrt(mad(TEXCOORD_5.z, TEXCOORD_5.z, mad(TEXCOORD_5.x, TEXCOORD_5.x, _794)));
    uint _8602 = min(min(((heap_bab(_2257).Load(min(((_2306 < _2269) ? _2230 : _2306), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
    uint _8605 = min(67u, 2047u);
    float _8608 = asfloat(_8585 ? _2946 : _2953);
    float _8609 = asfloat(_8585 ? _2951 : _2955);
    float4 _8612 = heap_tex2d(_8602).Sample(heap_sampler(_8605), float2(_8608, _8609));
    float _8613 = _8612.z;
    uint _8616 = min(min(((heap_bab(_2257).Load(min(((_2270 < _2269) ? _2226 : _2270), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
    float _8619 = asfloat(_8586 ? _2946 : _2953);
    float _8620 = asfloat(_8586 ? _2951 : _2955);
    float4 _8623 = heap_tex2d(_8616).Sample(heap_sampler(_8605), float2(_8619, _8620));
    float _8624 = _8623.z;
    uint _8627 = min(min(((heap_bab(_2257).Load(min(((_2315 < _2269) ? _2231 : _2315), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
    float _8630 = asfloat(_8587 ? _2946 : _2953);
    float _8631 = asfloat(_8587 ? _2951 : _2955);
    float4 _8634 = heap_tex2d(_8627).Sample(heap_sampler(_8605), float2(_8630, _8631));
    float _8635 = _8634.z;
    uint _8638 = min(min(((heap_bab(_2257).Load(min(((_2279 < _2269) ? _2227 : _2279), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
    float _8641 = asfloat(_8588 ? _2946 : _2953);
    float _8642 = asfloat(_8588 ? _2951 : _2955);
    float4 _8645 = heap_tex2d(_8638).Sample(heap_sampler(_8605), float2(_8641, _8642));
    float _8646 = _8645.z;
    uint _8652 = min(64u, 2047u);
    float4 _8657 = heap_tex2d(min(min(((heap_bab(_2257).Load(min(((_2297 < _2269) ? _2229 : _2297), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).SampleLevel(heap_sampler(_8652), float2(_2957, _2959), 0.0f);
    float _8658 = _8657.x;
    uint _8661 = min((_2679 + 256u), 2147483584u) >> 2u;
    float4 _8674 = asfloat(uint4(heap_bab(_2680).Load((_8661) << 2u), heap_bab(_2680).Load((_8661 + 1u) << 2u), heap_bab(_2680).Load((_8661 + 2u) << 2u), heap_bab(_2680).Load((_8661 + 3u) << 2u)));
    uint _8681 = min((_2679 + 272u), 2147483584u) >> 2u;
    float4 _8694 = asfloat(uint4(heap_bab(_2680).Load((_8681) << 2u), heap_bab(_2680).Load((_8681 + 1u) << 2u), heap_bab(_2680).Load((_8681 + 2u) << 2u), heap_bab(_2680).Load((_8681 + 3u) << 2u)));
    uint _8701 = min((_2679 + 192u), 2147483584u) >> 2u;
    float4 _8714 = asfloat(uint4(heap_bab(_2680).Load((_8701) << 2u), heap_bab(_2680).Load((_8701 + 1u) << 2u), heap_bab(_2680).Load((_8701 + 2u) << 2u), heap_bab(_2680).Load((_8701 + 3u) << 2u)));
    float _8716 = _8714.y;
    uint _8721 = min((_2679 + 208u), 2147483584u) >> 2u;
    float4 _8734 = asfloat(uint4(heap_bab(_2680).Load((_8721) << 2u), heap_bab(_2680).Load((_8721 + 1u) << 2u), heap_bab(_2680).Load((_8721 + 2u) << 2u), heap_bab(_2680).Load((_8721 + 3u) << 2u)));
    uint _8741 = min((_2679 + 224u), 2147483584u) >> 2u;
    float4 _8754 = asfloat(uint4(heap_bab(_2680).Load((_8741) << 2u), heap_bab(_2680).Load((_8741 + 1u) << 2u), heap_bab(_2680).Load((_8741 + 2u) << 2u), heap_bab(_2680).Load((_8741 + 3u) << 2u)));
    float _8755 = _8754.x;
    float _8756 = _8754.y;
    float _8757 = _8754.z;
    float _8758 = _8754.w;
    uint _8761 = min((_2679 + 240u), 2147483584u) >> 2u;
    float4 _8774 = asfloat(uint4(heap_bab(_2680).Load((_8761) << 2u), heap_bab(_2680).Load((_8761 + 1u) << 2u), heap_bab(_2680).Load((_8761 + 2u) << 2u), heap_bab(_2680).Load((_8761 + 3u) << 2u)));
    float _8775 = _8774.x;
    float _8776 = _8774.y;
    float _8777 = _8774.z;
    float _8778 = _8774.w;
    uint _8781 = min((_2679 + 288u), 2147483584u) >> 2u;
    float4 _8794 = asfloat(uint4(heap_bab(_2680).Load((_8781) << 2u), heap_bab(_2680).Load((_8781 + 1u) << 2u), heap_bab(_2680).Load((_8781 + 2u) << 2u), heap_bab(_2680).Load((_8781 + 3u) << 2u)));
    float _8795 = _8794.x;
    float _8796 = _8794.y;
    float _8797 = _8794.z;
    float _8798 = _8794.w;
    uint _8807 = tbl_9;
    bool _8809 = (_8807 >> 31u) != 0u;
    uint _8812 = min((_8809 ? HEAP_VIEW_SLOT : _8807), NULL_SLOT);
    uint _8823 = _8809 ? (_8807 << 4u) : _9.Load(min((min(_8807, 2097151u) << 2u), 2147483584u));
    float _8828 = asfloat(heap_bab(_8812).Load(min(_8823, 2147483584u)));
    precise float _796 = (-0.20000000298023223876953125f) + _8694.w;
    precise float _797 = (-0.20000000298023223876953125f) + _8694.x;
    precise float _798 = (-0.20000000298023223876953125f) + _8694.y;
    float _799 = 0.800000011920928955078125f * _8755;
    float _8830 = _799;
    precise float _800 = 1.75438594818115234375f * _796;
    precise float _801 = 1.75438594818115234375f * _797;
    precise float _802 = 1.75438594818115234375f * _798;
    float _8840 = mad(-19.0f, clamp(_800, 0.0f, 1.0f), 20.0f);
    float _8841 = mad(-19.0f, clamp(_801, 0.0f, 1.0f), 20.0f);
    float _8842 = mad(-19.0f, clamp(_802, 0.0f, 1.0f), 20.0f);
    precise float _803 = _8613 - _8674.x;
    precise float _804 = _8624 - _8674.y;
    precise float _805 = _8635 - _8674.z;
    precise float _806 = _8646 - _8674.w;
    float _807 = (-1.0f) + _8613;
    precise float _808 = _8775 * _803;
    float _8846 = _808;
    uint _8847 = asuint(_8846);
    precise float _809 = _8776 * _804;
    float _8851 = _809;
    uint _8852 = asuint(_8851);
    precise float _810 = _8777 * _805;
    float _8856 = _810;
    uint _8857 = asuint(_8856);
    precise float _811 = _8778 * _806;
    float _8861 = _811;
    uint _8862 = asuint(_8861);
    float _8869 = (((1008981770u | _8847) & 2147483647u) == 0u) ? asfloat(1008981770u & _8847) : max(0.00999999977648258209228515625f, _8846);
    float _8876 = (((1008981770u | _8852) & 2147483647u) == 0u) ? asfloat(1008981770u & _8852) : max(0.00999999977648258209228515625f, _8851);
    float _8883 = (((1008981770u | _8857) & 2147483647u) == 0u) ? asfloat(1008981770u & _8857) : max(0.00999999977648258209228515625f, _8856);
    float _8890 = (((1008981770u | _8862) & 2147483647u) == 0u) ? asfloat(1008981770u & _8862) : max(0.00999999977648258209228515625f, _8861);
    float _812 = (-1.0f) + _8646;
    precise float _813 = _8869 * _3076;
    float _8894 = _813;
    precise float _814 = _8876 * _3088;
    float _8898 = _814;
    precise float _815 = _8883 * _3074;
    float _8902 = _815;
    precise float _816 = _8890 * _3100;
    float _8906 = _816;
    float _817 = _8734.w + _812;
    precise float _818 = _8894 * _8582;
    bool _8908 = _8582 == 0.0f;
    float _8911 = clamp(_818, 0.0f, 1.0f);
    uint _8912 = asuint(_8911);
    precise float _819 = _8898 * _8582;
    float _8916 = clamp(_819, 0.0f, 1.0f);
    uint _8917 = asuint(_8916);
    precise float _820 = _8902 * _8582;
    float _8921 = clamp(_820, 0.0f, 1.0f);
    uint _8922 = asuint(_8921);
    precise float _821 = _8906 * _8582;
    float _8926 = clamp(_821, 0.0f, 1.0f);
    uint _8927 = asuint(_8926);
    precise float _822 = (-0.20000000298023223876953125f) + _8694.z;
    float _8934 = (((_8912 | _8917) & 2147483647u) == 0u) ? asfloat(_8912 & _8917) : max(_8911, _8916);
    uint _8936 = asuint(_8934);
    float _8942 = (((_8936 | _8922) & 2147483647u) == 0u) ? asfloat(_8936 & _8922) : max(_8934, _8921);
    uint _8943 = asuint(_8942);
    precise float _823 = 1.75438594818115234375f * _822;
    float _8953 = (((_8943 | _8927) & 2147483647u) == 0u) ? asfloat(_8943 & _8927) : max(_8942, _8926);
    uint _8955 = asuint(_8953);
    float _8962 = mad(-19.0f, clamp(_823, 0.0f, 1.0f), 20.0f);
    float _824 = rcp(((((_8955 | _8580) & 2147483647u) == 0u) ? asfloat(_8955 & _8580) : max(_8953, _8579)));
    precise float _825 = _8916 * _824;
    bool _8965 = _824 == 0.0f;
    precise float _826 = _8911 * _824;
    precise float _827 = _8926 * _824;
    precise float _828 = _8921 * _824;
    precise float _829 = _8579 * _824;
    float _8980 = log2(_825);
    float _8981 = log2(_828);
    float _8982 = log2(_826);
    precise float _830 = _8980 * _8842;
    float _831 = _2644 * _2644;
    float _8987 = log2(_827);
    precise float _832 = _8981 * _8962;
    precise float _833 = _8982 * _8841;
    float _8997 = log2(_829);
    float _834 = TEXCOORD_6.y * TEXCOORD_6.y;
    precise float _835 = _8987 * _8840;
    float _836 = _2775 * _2775;
    precise float _837 = 10.0f * _8997;
    precise float _838 = (-0.001000000047497451305389404296875f) + exp2(_832);
    precise float _839 = (-0.001000000047497451305389404296875f) + exp2(_835);
    precise float _840 = (-0.001000000047497451305389404296875f) + exp2(_833);
    precise float _841 = _838 + _839;
    precise float _842 = (-0.001000000047497451305389404296875f) + exp2(_830);
    precise float _843 = _840 + _842;
    precise float _844 = (-0.001000000047497451305389404296875f) + exp2(_837);
    precise float _845 = _843 + _841;
    float _846 = TEXCOORD_9.y * TEXCOORD_9.y;
    precise float _847 = _844 + _845;
    float _848 = rcp(_847);
    float _9016 = rsqrt(mad(TEXCOORD_9.z, TEXCOORD_9.z, mad(TEXCOORD_9.x, TEXCOORD_9.x, _846)));
    precise float _849 = _839 * _848;
    bool _9018 = _848 == 0.0f;
    float _9021 = clamp(_849, 0.0f, 1.0f);
    precise float _850 = _842 * _848;
    float _9025 = clamp(_850, 0.0f, 1.0f);
    precise float _851 = _838 * _848;
    float _9029 = clamp(_851, 0.0f, 1.0f);
    precise float _852 = _840 * _848;
    float _9033 = clamp(_852, 0.0f, 1.0f);
    float _853 = (-1.0f) + _8624;
    float _854 = _8798 * _9021;
    bool _9035 = _9021 == 0.0f;
    float _9037 = _854;
    float _855 = _8796 * _9025;
    bool _9039 = _9025 == 0.0f;
    float _9041 = _855;
    float _856 = _8795 * _9033;
    bool _9043 = _9033 == 0.0f;
    float _857 = _8734.y + _853;
    float _858 = mad(_8795, _9033, _9041) + mad(_8797, _9029, _9037);
    float _859 = 0.800000011920928955078125f * _8756;
    float _9049 = _859;
    float _860 = 1.0f - _858;
    float _9050 = clamp(_860, 0.0f, 1.0f);
    float _9051 = mad(_9050, _3088, _9041);
    float _861 = _2913 * _2913;
    float _9052 = mad(_9050, _3076, _856);
    float _9053 = mad(_9050, _3100, _9037);
    float _862 = _9049 * _9051;
    float _9057 = _862;
    float _863 = _8830 * _9052;
    float _864 = _8734.x + _807;
    float _865 = _8797 * _9029;
    bool _9064 = _9029 == 0.0f;
    float _866 = _9057 * _857;
    float _867 = 0.800000011920928955078125f * _8758;
    float _9072 = _867;
    float _868 = (-1.0f) + _8635;
    float _9073 = mad(_9050, _3074, _865);
    float _869 = 0.800000011920928955078125f * _8757;
    float _9075 = _869;
    float _870 = _9072 * _9053;
    float _9082 = rsqrt(mad(TEXCOORD_2.z, TEXCOORD_2.z, mad(TEXCOORD_2.x, TEXCOORD_2.x, _795)));
    float _871 = _9075 * _9073;
    precise float _872 = 1.0f - _8828;
    precise float _873 = 1.0f - TEXCOORD_2.w;
    float _9088 = rsqrt(mad(TEXCOORD_6.z, TEXCOORD_6.z, mad(TEXCOORD_6.x, TEXCOORD_6.x, _834)));
    float _874 = _9016 * TEXCOORD_9.x;
    bool _9089 = _9016 == 0.0f;
    float _875 = _8599 * TEXCOORD_5.x;
    bool _9093 = _8599 == 0.0f;
    uint _9096 = asuint(_875);
    float _9097 = rsqrt(mad(_2937, _2937, mad(_2893, _2893, _861)));
    float _876 = _8734.z + _868;
    float _877 = _9082 * TEXCOORD_2.y;
    bool _9098 = _9082 == 0.0f;
    float _9100 = _877;
    float _9101 = rsqrt(mad(_2654, _2654, mad(_2641, _2641, _831)));
    float _9102 = mad(_871, _876, mad(_870, _817, mad(_863, _864, _866)));
    float _878 = _9088 * TEXCOORD_6.x;
    bool _9103 = _9088 == 0.0f;
    uint _9106 = asuint(_878);
    float _879 = _9088 * TEXCOORD_6.z;
    uint _9109 = asuint(_879);
    float _880 = _8599 * TEXCOORD_5.y;
    uint _9112 = asuint(_880);
    float _9113 = rsqrt(mad(_2778, _2778, mad(_2658, _2658, _836)));
    float _881 = _9097 * _2913;
    bool _9114 = _9097 == 0.0f;
    float _882 = _9097 * _2893;
    float _883 = _9097 * _2937;
    float _884 = _9016 * TEXCOORD_9.y;
    float _885 = _9016 * TEXCOORD_9.z;
    float _886 = _9088 * TEXCOORD_6.y;
    uint _9135 = asuint(_886);
    float _887 = _9101 * _2641;
    bool _9136 = _9101 == 0.0f;
    uint _9140 = asuint(_887);
    float _888 = _9101 * _2654;
    uint _9144 = asuint(_888);
    float _889 = _9101 * _2644;
    uint _9148 = asuint(_889);
    float _890 = _9113 * _2778;
    bool _9149 = _9113 == 0.0f;
    uint _9153 = asuint(_890);
    float _891 = _9113 * _2775;
    uint _9157 = asuint(_891);
    float _892 = _9113 * _2658;
    uint _9161 = asuint(_892);
    float _893 = _8599 * TEXCOORD_5.z;
    uint _9164 = asuint(_893);
    float _894 = _9082 * TEXCOORD_2.z;
    float _9166 = _894;
    uint _9167 = asuint(_9166);
    float _895 = _9082 * TEXCOORD_2.x;
    float _9169 = _895;
    precise float _896 = _872 * _8658;
    precise float _897 = _844 * _848;
    float _898 = _9102 * _873;
    bool _9179 = _873 == 0.0f;
    float _9181 = _898;
    uint _9191;
    uint _9192;
    if (_2752 <= 1.0f)
    {
        _9191 = _2943;
        _9192 = _2948;
    }
    else
    {
        _9191 = asuint(mad(0.9921875f, asfloat(_2943), 0.00390625f));
        _9192 = asuint(mad(0.9921875f, asfloat(_2948), 0.00390625f));
    }
    uint _9201;
    uint _9202;
    if (_2752 <= 0.0f)
    {
        _9201 = min((_2664 >> 5u), TITLE_LIMIT);
        _9202 = 67u;
    }
    else
    {
        _9201 = min((_2664 >> 5u), TITLE_LIMIT);
        _9202 = 64u;
    }
    float4 _9213 = heap_tex2d(min(_9201, NULL_SLOT)).Sample(heap_sampler(min(_9202, 2047u)), float2(asfloat(_9191), asfloat(_9192)));
    float _9214 = _9213.x;
    float _9216 = _9213.y;
    float _9218 = _9213.z;
    bool _9220 = 0.040449999272823333740234375f < TEXCOORD_1.x;
    float _899 = 0.054999999701976776123046875f + TEXCOORD_1.x;
    float _9221 = _9220 ? _899 : TEXCOORD_1.x;
    float _900 = 0.947867333889007568359375f * _9221;
    float _9226 = _9220 ? log2(_9220 ? (_900) : TEXCOORD_1.x) : TEXCOORD_1.x;
    float _901 = 2.400000095367431640625f * _9226;
    float _9229 = _9220 ? (_901) : TEXCOORD_1.x;
    float _902 = 0.077399380505084991455078125f * _9229;
    float _9235 = (!_9220) ? (_902) : (_9220 ? exp2(_9229) : _8599);
    bool _9236 = 0.040449999272823333740234375f < TEXCOORD_1.y;
    float _903 = 0.054999999701976776123046875f + TEXCOORD_1.y;
    float _9237 = _9236 ? _903 : TEXCOORD_1.y;
    float _904 = 0.947867333889007568359375f * _9237;
    float _9242 = _9236 ? log2(_9236 ? (_904) : TEXCOORD_1.y) : TEXCOORD_1.y;
    float _905 = 2.400000095367431640625f * _9242;
    float _9245 = _9236 ? (_905) : TEXCOORD_1.y;
    float _906 = 0.077399380505084991455078125f * _9245;
    float _9251 = (!_9236) ? (_906) : (_9236 ? exp2(_9245) : _9102);
    bool _9252 = 0.040449999272823333740234375f < TEXCOORD_1.z;
    float _907 = 0.054999999701976776123046875f + TEXCOORD_1.z;
    float _9253 = _9252 ? _907 : TEXCOORD_1.z;
    float _908 = 0.947867333889007568359375f * _9253;
    float _9258 = _9252 ? log2(_9252 ? (_908) : TEXCOORD_1.z) : TEXCOORD_1.z;
    float _909 = 2.400000095367431640625f * _9258;
    float _9261 = _9252 ? (_909) : TEXCOORD_1.z;
    float _910 = 0.077399380505084991455078125f * _9261;
    float _9268 = (!_9252) ? (_910) : (_9252 ? exp2(_9261) : asfloat(_8316));
    precise float _911 = 1.0f - _3063;
    precise float _912 = _2917 * _2917;
    precise float _913 = 1.0f - _3066;
    precise float _914 = 1.0f - _3072;
    precise float _915 = (-10.0f) + _2210;
    precise float _916 = _9025 * _911;
    float _9271 = _916;
    precise float _917 = _9025 * _3063;
    precise float _918 = _9033 * _913;
    float _9278 = _918;
    precise float _919 = _9029 * _914;
    float _9282 = _919;
    float _9285 = mad(_2921, _2921, mad(_2940, _2940, _912));
    precise float _920 = 1.0f - _3069;
    float _9287 = rsqrt(_9285);
    precise float _921 = (-0.0f) - _915;
    precise float _922 = 0.20000000298023223876953125f * _921;
    precise float _923 = (_922) + 1.0f;
    float _9290 = clamp(_923, 0.0f, 1.0f);
    uint _9293 = min((_2679 + 528u), 2147483584u) >> 2u;
    float4 _9306 = asfloat(uint4(heap_bab(_2680).Load((_9293) << 2u), heap_bab(_2680).Load((_9293 + 1u) << 2u), heap_bab(_2680).Load((_9293 + 2u) << 2u), heap_bab(_2680).Load((_9293 + 3u) << 2u)));
    uint _9313 = min((_2679 + 544u), 2147483584u) >> 2u;
    float4 _9326 = asfloat(uint4(heap_bab(_2680).Load((_9313) << 2u), heap_bab(_2680).Load((_9313 + 1u) << 2u), heap_bab(_2680).Load((_9313 + 2u) << 2u), heap_bab(_2680).Load((_9313 + 3u) << 2u)));
    float _9327 = _9326.x;
    float _9328 = _9326.y;
    float _9329 = _9326.z;
    float _9330 = _9326.w;
    uint _9333 = min((_2679 + 560u), 2147483584u) >> 2u;
    float4 _9346 = asfloat(uint4(heap_bab(_2680).Load((_9333) << 2u), heap_bab(_2680).Load((_9333 + 1u) << 2u), heap_bab(_2680).Load((_9333 + 2u) << 2u), heap_bab(_2680).Load((_9333 + 3u) << 2u)));
    float _9347 = _9346.x;
    float _9348 = _9346.y;
    float _9349 = _9346.z;
    float _9350 = _9346.w;
    uint _9353 = min((_2679 + 576u), 2147483584u) >> 2u;
    float4 _9366 = asfloat(uint4(heap_bab(_2680).Load((_9353) << 2u), heap_bab(_2680).Load((_9353 + 1u) << 2u), heap_bab(_2680).Load((_9353 + 2u) << 2u), heap_bab(_2680).Load((_9353 + 3u) << 2u)));
    float _9367 = _9366.x;
    float _9368 = _9366.y;
    float _9369 = _9366.z;
    float _9370 = _9366.w;
    uint _9373 = min((_2679 + 592u), 2147483584u) >> 2u;
    float4 _9386 = asfloat(uint4(heap_bab(_2680).Load((_9373) << 2u), heap_bab(_2680).Load((_9373 + 1u) << 2u), heap_bab(_2680).Load((_9373 + 2u) << 2u), heap_bab(_2680).Load((_9373 + 3u) << 2u)));
    float _9387 = _9386.x;
    float _9388 = _9386.y;
    float _9389 = _9386.z;
    float _9390 = _9386.w;
    bool _9392 = 0.0f < _9278;
    precise float _924 = _9021 * _920;
    float _9395 = _924;
    precise float _925 = mad(_9029, _3072, mad(_9021, _3069, mad(_9033, _3066, _917))) + clamp(_897, 0.0f, 1.0f);
    float _9397 = clamp(_925, 0.0f, 1.0f);
    precise float _926 = _2940 * _9287;
    bool _9398 = _2940 == 0.0f;
    bool _9399 = _9287 == 0.0f;
    float _9401 = _926;
    precise float _927 = _2917 * _9287;
    bool _9402 = _2917 == 0.0f;
    float _9404 = _927;
    precise float _928 = _2921 * _9287;
    bool _9405 = _2921 == 0.0f;
    float _9407 = _928;
    bool _9408 = 1.0f > _9397;
    precise float _929 = _9327 * _9290;
    bool _9410 = _9290 == 0.0f;
    precise float _930 = _9347 * _9290;
    precise float _931 = _9367 * _9290;
    precise float _932 = _9387 * _9290;
    precise float _933 = _9328 * _9290;
    float _9429 = clamp(_933, 0.0f, 1.0f);
    uint _9430 = asuint(_9429);
    precise float _934 = _9348 * _9290;
    float _9434 = clamp(_934, 0.0f, 1.0f);
    uint _9435 = asuint(_9434);
    precise float _935 = _9368 * _9290;
    float _9439 = clamp(_935, 0.0f, 1.0f);
    uint _9440 = asuint(_9439);
    precise float _936 = _9388 * _9290;
    float _9444 = clamp(_936, 0.0f, 1.0f);
    uint _9445 = asuint(_9444);
    uint _10170;
    uint _10171;
    uint _10172;
    uint _10173;
    uint _10174;
    uint _10175;
    uint _10176;
    uint _10177;
    uint _10178;
    uint _10179;
    uint _10180;
    if (_9408 ? (!_9392) : true)
    {
        _10170 = 0u;
        _10171 = 0u;
        _10172 = 0u;
        _10173 = 0u;
        _10174 = 0u;
        _10175 = 0u;
        _10176 = 0u;
        _10177 = 0u;
        _10178 = 0u;
        _10179 = 0u;
        _10180 = 0u;
    }
    else
    {
        float _9463 = asfloat(heap_bab(_2680).Load(min((_2679 + 368u), 2147483584u)));
        float4 _9466 = heap_tex2d(_8602).Sample(heap_sampler(_8605), float2(_8608, _8609));
        float _9467 = _9466.y;
        float _9469 = _9466.z;
        float _9471 = _9466.w;
        float _9478 = asfloat(heap_bab(_2680).Load(min((_2679 + 336u), 2147483584u)));
        float _9485 = asfloat(heap_bab(_2680).Load(min((_2679 + 384u), 2147483584u)));
        uint _9489 = min((_2679 + 416u), 2147483584u) >> 2u;
        float3 _9497 = asfloat(uint3(_1986, ld_6, ld_7));
        float _9498 = _9497.y;
        float _9505 = asfloat(heap_bab(_2680).Load(min((_2679 + 512u), 2147483584u)));
        float _9511 = asfloat(heap_bab(_2680).Load(min((_2679 + 496u), 2147483584u)));
        float _9518 = asfloat(heap_bab(_2680).Load(min((_2679 + 304u), 2147483584u)));
        float _9524 = asfloat(heap_bab(_2680).Load(min((_2679 + 320u), 2147483584u)));
        float _9542 = asfloat(heap_bab(_2680).Load(min((_2679 + 96u), 2147483584u)));
        uint _9567;
        if (_9497.z == 0.0f)
        {
            _9567 = asuint(_9485);
        }
        else
        {
            float _937 = 1.0f - _9471;
            float _9560 = asfloat(((_9478 > 0.0f) && ((_9518 == 0.0f) && (_9408 && _9392))) ? asuint(_937) : asuint(_9471));
            float _938 = _9560 * _9485;
            _9567 = asuint(clamp(_938, 0.0f, 1.0f));
        }
        float _939 = _9471 * _9478;
        bool _9571 = _9471 == 0.0f;
        float _940 = _9463 * _9235;
        bool _9577 = _9463 == 0.0f;
        bool _9578 = _9235 == 0.0f;
        float _9580 = _940;
        float _941 = _9463 * _9251;
        bool _9581 = _9251 == 0.0f;
        float _9583 = _941;
        bool _9584 = _9408 && _9392;
        float _942 = _9463 * _9268;
        bool _9587 = _9268 == 0.0f;
        float _9589 = _942;
        uint _9592 = min((_2679 + 400u), 2147483584u) >> 2u;
        float2 _9599 = asfloat(uint2(ld_8, ld_9));
        float _9600 = _9599.x;
        float _9601 = _9599.y;
        uint _9607 = min(75u, 2047u);
        float4 _9612 = heap_tex2d(min(min(((heap_bab(_2257).Load(min(((_2396 < _2269) ? _2240 : _2396), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_9607), float2(_8608, _8609));
        float _9613 = _9612.x;
        float _9615 = _9612.y;
        float _9617 = _9612.z;
        uint _9710;
        uint _9711;
        uint _9712;
        if ((_9601 < 0.0f) || (_9601 > 0.0f))
        {
            float _953 = 0.7153999805450439453125f * _9615;
            bool _9683 = _9615 == 0.0f;
            float _954 = _9613 * _9235;
            float _955 = _9615 * _9251;
            float _956 = _9617 * _9268;
            float _9697 = mad(0.07209999859333038330078125f, _9617, mad(0.2125000059604644775390625f, _9613, _953));
            float _957 = (-0.0f) - _9613;
            float _958 = (-0.0f) - _9580;
            float _959 = (-0.0f) - _9615;
            float _960 = (-0.0f) - _9583;
            float _961 = (-0.0f) - _9617;
            float _962 = (-0.0f) - _9589;
            _9710 = asuint(mad(mad(_958, _9697, clamp(_954, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_9580, _9697, _957)));
            _9711 = asuint(mad(mad(_960, _9697, clamp(_955, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_9583, _9697, _959)));
            _9712 = asuint(mad(mad(_962, _9697, clamp(_956, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_9589, _9697, _961)));
        }
        else
        {
            uint _9673;
            uint _9674;
            uint _9675;
            if (asfloat(heap_bab(_2680).Load(min((_2679 + 352u), 2147483584u))) == 1.0f)
            {
                float _947 = _9580 * _9613;
                float _948 = _9583 * _9615;
                float _949 = _9589 * _9617;
                _9673 = asuint(clamp(_947, 0.0f, 1.0f));
                _9674 = asuint(clamp(_949, 0.0f, 1.0f));
                _9675 = asuint(clamp(_948, 0.0f, 1.0f));
            }
            else
            {
                float _943 = 0.7153999805450439453125f * _9615;
                float _9641 = mad(0.07209999859333038330078125f, _9617, mad(0.2125000059604644775390625f, _9613, _943));
                float _944 = _9580 * _9641;
                bool _9643 = _9641 == 0.0f;
                float _945 = _9583 * _9641;
                float _946 = _9589 * _9641;
                _9673 = asuint(_944);
                _9674 = asuint(_946);
                _9675 = asuint(_945);
            }
            float _950 = asfloat(_9673) - _9613;
            float _951 = asfloat(_9675) - _9615;
            float _952 = asfloat(_9674) - _9617;
            _9710 = asuint(_950);
            _9711 = asuint(_951);
            _9712 = asuint(_952);
        }
        float _9714 = asfloat(_9567);
        float _963 = asfloat(_9710) * _9714;
        float _964 = _963 + _9613;
        float _965 = asfloat(_9711) * _9714;
        float _966 = _965 + _9615;
        float _967 = asfloat(_9712) * _9714;
        float _968 = _967 + _9617;
        bool _9721 = ((_9600 < 0.0f) || (_9600 > 0.0f)) && _9584;
        uint _9722 = _9721 ? asuint(_964) : asuint(_9613);
        uint _9723 = _9721 ? asuint(_966) : asuint(_9615);
        uint _9724 = _9721 ? asuint(_968) : asuint(_9617);
        float _969 = _9524 * _9214;
        bool _9725 = _9524 == 0.0f;
        float _9728 = _969;
        float _970 = _9524 * _9216;
        float _9731 = _970;
        float _971 = _9524 * _9218;
        float _9734 = _971;
        uint _9779;
        uint _9780;
        uint _9781;
        if (_9518 == 1.0f)
        {
            float _9758 = asfloat(_9722);
            float _976 = _9728 * _9758;
            float _9765 = asfloat(_9723);
            float _977 = _9731 * _9765;
            float _9772 = asfloat(_9724);
            float _978 = _9734 * _9772;
            _9779 = asuint(clamp(_978, 0.0f, 1.0f));
            _9780 = asuint(clamp(_977, 0.0f, 1.0f));
            _9781 = asuint(clamp(_976, 0.0f, 1.0f));
        }
        else
        {
            float _9738 = asfloat(_9723);
            float _972 = 0.7153999805450439453125f * _9738;
            float _9744 = mad(0.07209999859333038330078125f, asfloat(_9724), mad(0.2125000059604644775390625f, asfloat(_9722), _972));
            float _973 = _9728 * _9744;
            bool _9746 = _9744 == 0.0f;
            float _974 = _9731 * _9744;
            float _975 = _9734 * _9744;
            _9779 = asuint(_975);
            _9780 = asuint(_974);
            _9781 = asuint(_973);
        }
        float _9783 = asfloat(_9722);
        float _979 = asfloat(_9781) - _9783;
        float _9785 = asfloat(_9723);
        float _980 = asfloat(_9780) - _9785;
        float _9787 = asfloat(_9724);
        float _981 = asfloat(_9779) - _9787;
        precise float _982 = _9429 + clamp(_929, 0.0f, 1.0f);
        float _9788 = asfloat((((_9498 < 0.0f) || (_9498 > 0.0f)) && _9584) ? asuint(clamp(_939, 0.0f, 1.0f)) : asuint(_9478));
        float _9789 = mad(_979, _9788, _9783);
        float _9790 = mad(_980, _9788, _9785);
        float _9791 = mad(_981, _9788, _9787);
        bool _9792 = 0.0f < _982;
        float _983 = _964 - _9789;
        float _984 = _966 - _9790;
        float _985 = _968 - _9791;
        float _9793 = mad(_983, TEXCOORD_1.w, _9789);
        float _9795 = mad(_984, TEXCOORD_1.w, _9790);
        float _9797 = mad(_985, TEXCOORD_1.w, _9791);
        uint _9973;
        uint _9974;
        uint _9975;
        uint _9976;
        uint _9977;
        uint _9978;
        uint _9979;
        uint _9980;
        if (_9792)
        {
            uint _9810 = tbl_8;
            bool _9812 = (_9810 >> 31u) != 0u;
            uint _9815 = min((_9812 ? HEAP_VIEW_SLOT : _9810), NULL_SLOT);
            uint _9826 = _9812 ? (_9810 << 4u) : ld_0;
            float _9831 = asfloat(ld_3);
            uint _9832 = 4u + _9826;
            float _9839 = asfloat(ld_4);
            uint _9840 = 8u + _9826;
            float _9847 = asfloat(ld_5);
            uint _9855 = tbl_10;
            bool _9857 = (_9855 >> 31u) != 0u;
            uint _9860 = _9857 ? (_9855 << 4u) : 0u;
            uint _9861 = min((_9857 ? HEAP_VIEW_SLOT : _9855), NULL_SLOT);
            precise float _986 = _9831 * _9831;
            precise float _987 = _9330 * _8609;
            float _9876 = _987;
            precise float _988 = _9329 * _8608;
            float _9880 = _988;
            float _9883 = sqrt(mad(_9847, _9847, mad(_9839, _9839, _986)));
            precise float _989 = _9880 * _9883;
            bool _9885 = _9883 == 0.0f;
            precise float _990 = _9876 * _9883;
            float4 _9898 = heap_tex2darray(min(min((_2791 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_9607), float3(_989, _990, round(_9306.x)));
            uint _9903 = min(_9860, 2147483584u) >> 2u;
            float3 _9913 = asfloat(uint3(heap_bab(_9861).Load((_9903) << 2u), heap_bab(_9861).Load((_9903 + 1u) << 2u), heap_bab(_9861).Load((_9903 + 2u) << 2u)));
            float _9923 = (((1065353216u | _9430) & 2147483647u) == 0u) ? asfloat(1065353216u & _9430) : max(1.0f, _9429);
            float _991 = _9923 * _9278;
            float _9927 = _991;
            precise float _992 = (-0.5f) + _9898.z;
            float _9928 = mad(_9898.y, 2.0f, -1.0f);
            float _9929 = mad(_9898.x, 2.0f, -1.0f);
            float _9930 = mad(_992, _9278, 0.5f);
            uint _9931 = asuint(_9930);
            float _993 = _9927 * _9928;
            bool _9932 = _9927 == 0.0f;
            float _9941 = clamp(((_9931 & 2147483647u) == 0u) ? _9930 : max(_9930, _9930), 0.0f, 1.0f);
            float _9943 = clamp(mad(_9930, 2.0f, -1.0f), 0.0f, 1.0f);
            float _994 = _9930 * (-2.0f);
            float _995 = _994 + 1.0f;
            float _996 = 0.5f * _9943;
            float _9950 = mad(mad(_9941, 2.0f, -1.0f), _9913.x, 1.0f);
            float _997 = _9927 * _9929;
            float _998 = _9950 * _9797;
            bool _9960 = _9950 == 0.0f;
            float _999 = _9950 * _9795;
            float _1000 = _9950 * _9793;
            _9973 = asuint(_998);
            _9974 = asuint(_999);
            _9975 = asuint(clamp(mad(_996, _9913.z, mad(_9913.y, clamp(_995, 0.0f, 1.0f), _9467)), 0.0f, 1.0f));
            _9976 = asuint(_1000);
            _9977 = _9931;
            _9978 = asuint(mad(mad(_9941, -2.0f, 1.0f), asfloat(uint2(_1986, heap_bab(_9861).Load((((min((_9860 + 16u), 2147483584u) >> 2u) + 1u) << 2u)))).y, _9511));
            _9979 = asuint(_993);
            _9980 = asuint(_997);
        }
        else
        {
            _9973 = asuint(_9797);
            _9974 = asuint(_9795);
            _9975 = asuint(_9467);
            _9976 = asuint(_9793);
            _9977 = 0u;
            _9978 = asuint(_9511);
            _9979 = 0u;
            _9980 = 0u;
        }
        float _9981 = asfloat(_9979);
        float _1001 = (-0.0f) - _9981;
        float _9983 = asfloat(_9980);
        float _1002 = (-0.0f) - _9983;
        float _9984 = mad(_1002, _9983, mad(_1001, _9981, 1.0f));
        uint _9985 = asuint(_9984);
        float4 _10001 = heap_tex2d(min(min(((heap_bab(_2257).Load(min(((_2405 < _2269) ? _2241 : _2405), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_9607), float2(_8608, _8609));
        float _1003 = (-1.0f) + sqrt((((953267991u | _9985) & 2147483647u) == 0u) ? asfloat(953267991u & _9985) : max(9.9999997473787516355514526367188e-05f, _9984));
        float _10004 = mad(_1003, _9429, 1.0f);
        float _10005 = mad(_10001.y, 2.0f, -1.0f);
        float _10006 = mad(_10001.x, 2.0f, -1.0f);
        float _1004 = _9542 * _10005;
        bool _10007 = _9542 == 0.0f;
        float _10010 = _1004;
        float _1005 = _9542 * _10006;
        float _10013 = _1005;
        float _1006 = (-0.0f) - _10010;
        float _10015 = mad(_9981, _9429, _10010);
        float _1007 = (-0.0f) - _10013;
        float _10016 = mad(_1007, _10013, mad(_1006, _10010, 1.0f));
        uint _10017 = asuint(_10016);
        float _10018 = mad(_9983, _9429, _10013);
        float _1008 = _10015 * _10015;
        float _10027 = sqrt((((953267991u | _10017) & 2147483647u) == 0u) ? asfloat(953267991u & _10017) : max(9.9999997473787516355514526367188e-05f, _10016));
        float _1009 = _10004 * _10027;
        float _10031 = _1009;
        float _10033 = rsqrt(mad(_10031, _10031, mad(_10018, _10018, _1008)));
        float _1010 = _10033 * _10015;
        bool _10034 = _10033 == 0.0f;
        float _10037 = _1010;
        float _1011 = _10033 * _10018;
        float _10040 = _1011;
        float _10041 = asfloat(_8585 ? _9148 : _9157);
        float _1012 = _10037 * _10041;
        bool _10042 = _10037 == 0.0f;
        float _10046 = asfloat(_8585 ? _9140 : _9161);
        float _1013 = _10037 * _10046;
        float _1014 = _10031 * _10033;
        float _10052 = _1014;
        float _10055 = asfloat(_8585 ? _9144 : _9153);
        float _1015 = _10037 * _10055;
        float _1016 = asfloat(heap_bab(_2680).Load(min((_2679 + 432u), 2147483584u))) + 1.0f;
        float _10061 = mad(_10052, _9100, mad(_10040, asfloat(_8585 ? _9112 : _9135), _1012));
        float _10064 = mad(_10052, _9169, mad(_10040, asfloat(_8585 ? _9096 : _9106), _1013));
        float _10065 = asfloat(_9975);
        float _1017 = (-0.0f) - _10065;
        float _10066 = mad(_10065, _1016, _1017);
        float _1018 = (-0.0f) - _9404;
        float _1019 = _1018 * _10061;
        bool _10068 = _10061 == 0.0f;
        float _10071 = mad(_10052, _9166, mad(_10040, asfloat(_8585 ? _9164 : _9109), _1015));
        float _1020 = (-0.0f) - _9401;
        float _1021 = (-0.0f) - _9407;
        float _1022 = 1.0f - mad(_1021, _10071, mad(_1020, _10064, _1019));
        float _10074 = clamp(_1022, 0.0f, 1.0f);
        float _1023 = _10074 * _10074;
        float _1024 = _1023 * _1023;
        float _1025 = _1023 * _10066;
        float _1026 = _1024 * _1024;
        float _10079 = mad(_1026, _1025, _10065);
        uint _10119;
        if (_9792)
        {
            float _1027 = _9469 + _9469;
            float _1028 = 1.0f - _9469;
            float _1029 = _1028 * 2.0f;
            float _10084 = asfloat(_9977);
            float _1030 = 1.0f - _10084;
            float _1031 = (-0.0f) - _1027;
            float _1032 = (-0.0f) - _9469;
            float _1033 = (-0.0f) - _1029;
            uint _10099 = tbl_10;
            bool _10101 = (_10099 >> 31u) != 0u;
            _10119 = asuint(mad(asfloat(uint3(_1986, _1986, heap_bab(min((_10101 ? HEAP_VIEW_SLOT : _10099), NULL_SLOT)).Load((((min(((_10101 ? (_10099 << 4u) : 0u) + 16u), 2147483584u) >> 2u) + 2u) << 2u)))).z, mad(mad(_1033, _1030, mad(_1031, _10084, 1.0f)), asfloat(((0.5f > _9469) && _9584) ? 0u : 1065353216u), mad(_1027, _10084, _1032)), _9469));
        }
        else
        {
            _10119 = asuint(_9469);
        }
        float _1034 = (-0.4941176474094390869140625f) + asfloat(_10119);
        float _1035 = 0.4941176474094390869140625f + asfloat(heap_bab(_2680).Load(min((_2679 + 176u), 2147483584u)));
        float _10121 = asfloat(_9974);
        float _1036 = _10121 * _9278;
        bool _10123 = _9278 == 0.0f;
        float _10127 = asfloat(_9973);
        float _1037 = _10127 * _9278;
        float _1038 = _10064 * _9278;
        float _1039 = _10061 * _9278;
        float _10139 = mad(asfloat(heap_bab(_2680).Load(min((_2679 + 160u), 2147483584u))), _1034, _1035);
        float _1040 = _10071 * _9278;
        precise float _1041 = _9471 * _9278;
        float _10147 = asfloat(_9976);
        float _1042 = _10147 * _9278;
        float _1043 = _10079 * _9278;
        float _1044 = _10139 * _9278;
        float _10160 = asfloat(_9978);
        precise float _1045 = _10160 * _9278;
        precise float _1046 = _9505 * _9278;
        _10170 = asuint(_1042);
        _10171 = asuint(_1037);
        _10172 = asuint(_1036);
        _10173 = asuint(_1043);
        _10174 = asuint(_1046);
        _10175 = asuint(_1041);
        _10176 = asuint(_1045);
        _10177 = asuint(_1044);
        _10178 = asuint(_1040);
        _10179 = asuint(_1038);
        _10180 = asuint(_1039);
    }
    bool _10181 = 0.0f < _9271;
    bool _10183 = !_9408;
    uint _10935;
    uint _10936;
    uint _10937;
    uint _10938;
    uint _10939;
    uint _10940;
    uint _10941;
    uint _10942;
    uint _10943;
    uint _10944;
    uint _10945;
    if (_10181 ? _10183 : true)
    {
        _10935 = _10170;
        _10936 = _10171;
        _10937 = _10172;
        _10938 = _10173;
        _10939 = _10174;
        _10940 = _10175;
        _10941 = _10176;
        _10942 = _10177;
        _10943 = _10178;
        _10944 = _10179;
        _10945 = _10180;
    }
    else
    {
        float2 _10201 = asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 368u), 2147483584u) >> 2u) + 1u) << 2u))));
        float _10202 = _10201.y;
        float4 _10205 = heap_tex2d(_8616).Sample(heap_sampler(_8605), float2(_8619, _8620));
        float _10206 = _10205.y;
        float _10208 = _10205.z;
        float _10210 = _10205.w;
        float2 _10219 = asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 336u), 2147483584u) >> 2u) + 1u) << 2u))));
        float _10220 = _10219.y;
        float2 _10229 = asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 384u), 2147483584u) >> 2u) + 1u) << 2u))));
        float _10230 = _10229.y;
        uint _10234 = min((_2679 + 416u), 2147483584u) >> 2u;
        float3 _10242 = asfloat(uint3(_1986, ld_6, ld_7));
        float _10243 = _10242.y;
        float2 _10261 = asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 496u), 2147483584u) >> 2u) + 1u) << 2u))));
        float _10262 = _10261.y;
        float2 _10271 = asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 304u), 2147483584u) >> 2u) + 1u) << 2u))));
        float _10272 = _10271.y;
        float2 _10280 = asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 320u), 2147483584u) >> 2u) + 1u) << 2u))));
        float _10281 = _10280.y;
        float2 _10307 = asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 96u), 2147483584u) >> 2u) + 1u) << 2u))));
        float _10308 = _10307.y;
        uint _10336;
        if (_10242.z == 0.0f)
        {
            _10336 = asuint(_10230);
        }
        else
        {
            float _1047 = 1.0f - _10210;
            float _10329 = asfloat(((_10220 > 0.0f) && ((_10272 == 0.0f) && (_10181 && _9408))) ? asuint(_1047) : asuint(_10210));
            float _1048 = _10329 * _10230;
            _10336 = asuint(clamp(_1048, 0.0f, 1.0f));
        }
        float _1049 = _10210 * _10220;
        float _1050 = _10202 * _9235;
        bool _10346 = _10202 == 0.0f;
        bool _10347 = _9235 == 0.0f;
        float _10349 = _1050;
        float _1051 = _10202 * _9251;
        bool _10350 = _9251 == 0.0f;
        float _10352 = _1051;
        bool _10353 = _10181 && _9408;
        float _1052 = _10202 * _9268;
        bool _10356 = _9268 == 0.0f;
        float _10358 = _1052;
        uint _10361 = min((_2679 + 400u), 2147483584u) >> 2u;
        float2 _10368 = asfloat(uint2(ld_8, ld_9));
        float _10369 = _10368.x;
        float _10370 = _10368.y;
        uint _10376 = min(75u, 2047u);
        float4 _10381 = heap_tex2d(min(min(((heap_bab(_2257).Load(min(((_2378 < _2269) ? _2238 : _2378), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_10376), float2(_8619, _8620));
        float _10382 = _10381.x;
        float _10384 = _10381.y;
        float _10386 = _10381.z;
        uint _10482;
        uint _10483;
        uint _10484;
        if ((_10370 < 0.0f) || (_10370 > 0.0f))
        {
            float _1063 = 0.7153999805450439453125f * _10384;
            bool _10455 = _10384 == 0.0f;
            float _1064 = _10382 * _9235;
            float _1065 = _10384 * _9251;
            float _1066 = _10386 * _9268;
            float _10469 = mad(0.07209999859333038330078125f, _10386, mad(0.2125000059604644775390625f, _10382, _1063));
            float _1067 = (-0.0f) - _10382;
            float _1068 = (-0.0f) - _10349;
            float _1069 = (-0.0f) - _10384;
            float _1070 = (-0.0f) - _10352;
            float _1071 = (-0.0f) - _10386;
            float _1072 = (-0.0f) - _10358;
            _10482 = asuint(mad(mad(_1068, _10469, clamp(_1064, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_10349, _10469, _1067)));
            _10483 = asuint(mad(mad(_1070, _10469, clamp(_1065, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_10352, _10469, _1069)));
            _10484 = asuint(mad(mad(_1072, _10469, clamp(_1066, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_10358, _10469, _1071)));
        }
        else
        {
            uint _10445;
            uint _10446;
            uint _10447;
            if (asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 352u), 2147483584u) >> 2u) + 1u) << 2u)))).y == 1.0f)
            {
                float _1057 = _10349 * _10382;
                float _1058 = _10352 * _10384;
                float _1059 = _10358 * _10386;
                _10445 = asuint(clamp(_1057, 0.0f, 1.0f));
                _10446 = asuint(clamp(_1059, 0.0f, 1.0f));
                _10447 = asuint(clamp(_1058, 0.0f, 1.0f));
            }
            else
            {
                float _1053 = 0.7153999805450439453125f * _10384;
                float _10413 = mad(0.07209999859333038330078125f, _10386, mad(0.2125000059604644775390625f, _10382, _1053));
                float _1054 = _10349 * _10413;
                bool _10415 = _10413 == 0.0f;
                float _1055 = _10352 * _10413;
                float _1056 = _10358 * _10413;
                _10445 = asuint(_1054);
                _10446 = asuint(_1056);
                _10447 = asuint(_1055);
            }
            float _1060 = asfloat(_10445) - _10382;
            float _1061 = asfloat(_10447) - _10384;
            float _1062 = asfloat(_10446) - _10386;
            _10482 = asuint(_1060);
            _10483 = asuint(_1061);
            _10484 = asuint(_1062);
        }
        float _10486 = asfloat(_10336);
        float _1073 = asfloat(_10482) * _10486;
        float _1074 = _1073 + _10382;
        float _1075 = asfloat(_10483) * _10486;
        float _1076 = _1075 + _10384;
        float _1077 = asfloat(_10484) * _10486;
        float _1078 = _1077 + _10386;
        bool _10493 = ((_10369 < 0.0f) || (_10369 > 0.0f)) && _10353;
        uint _10494 = _10493 ? asuint(_1074) : asuint(_10382);
        uint _10495 = _10493 ? asuint(_1076) : asuint(_10384);
        uint _10496 = _10493 ? asuint(_1078) : asuint(_10386);
        float _1079 = _10281 * _9214;
        bool _10497 = _10281 == 0.0f;
        float _10500 = _1079;
        float _1080 = _10281 * _9216;
        float _10503 = _1080;
        float _1081 = _10281 * _9218;
        float _10506 = _1081;
        uint _10551;
        uint _10552;
        uint _10553;
        if (_10272 == 1.0f)
        {
            float _10530 = asfloat(_10494);
            float _1086 = _10500 * _10530;
            float _10537 = asfloat(_10495);
            float _1087 = _10503 * _10537;
            float _10544 = asfloat(_10496);
            float _1088 = _10506 * _10544;
            _10551 = asuint(clamp(_1088, 0.0f, 1.0f));
            _10552 = asuint(clamp(_1087, 0.0f, 1.0f));
            _10553 = asuint(clamp(_1086, 0.0f, 1.0f));
        }
        else
        {
            float _10510 = asfloat(_10495);
            float _1082 = 0.7153999805450439453125f * _10510;
            float _10516 = mad(0.07209999859333038330078125f, asfloat(_10496), mad(0.2125000059604644775390625f, asfloat(_10494), _1082));
            float _1083 = _10500 * _10516;
            bool _10518 = _10516 == 0.0f;
            float _1084 = _10503 * _10516;
            float _1085 = _10506 * _10516;
            _10551 = asuint(_1085);
            _10552 = asuint(_1084);
            _10553 = asuint(_1083);
        }
        float _10555 = asfloat(_10494);
        float _1089 = asfloat(_10553) - _10555;
        float _10557 = asfloat(_10495);
        float _1090 = asfloat(_10552) - _10557;
        float _10559 = asfloat(_10496);
        float _1091 = asfloat(_10551) - _10559;
        precise float _1092 = _9434 + clamp(_930, 0.0f, 1.0f);
        float _10560 = asfloat((((_10243 < 0.0f) || (_10243 > 0.0f)) && _10353) ? asuint(clamp(_1049, 0.0f, 1.0f)) : asuint(_10220));
        float _10561 = mad(_1089, _10560, _10555);
        float _10562 = mad(_1090, _10560, _10557);
        float _10563 = mad(_1091, _10560, _10559);
        bool _10564 = 0.0f < _1092;
        float _1093 = _1074 - _10561;
        float _1094 = _1076 - _10562;
        float _1095 = _1078 - _10563;
        float _10565 = mad(_1093, TEXCOORD_1.w, _10561);
        float _10567 = mad(_1094, TEXCOORD_1.w, _10562);
        float _10569 = mad(_1095, TEXCOORD_1.w, _10563);
        uint _10748;
        uint _10749;
        uint _10750;
        uint _10751;
        uint _10752;
        uint _10753;
        uint _10754;
        uint _10755;
        if (_10564)
        {
            uint _10582 = tbl_8;
            bool _10584 = (_10582 >> 31u) != 0u;
            uint _10587 = min((_10584 ? HEAP_VIEW_SLOT : _10582), NULL_SLOT);
            uint _10598 = _10584 ? (_10582 << 4u) : ld_0;
            float _10603 = asfloat(ld_3);
            uint _10604 = 4u + _10598;
            float _10611 = asfloat(ld_4);
            uint _10612 = 8u + _10598;
            float _10619 = asfloat(ld_5);
            uint _10627 = tbl_10;
            bool _10629 = (_10627 >> 31u) != 0u;
            uint _10632 = _10629 ? (_10627 << 4u) : 0u;
            uint _10633 = min((_10629 ? HEAP_VIEW_SLOT : _10627), NULL_SLOT);
            precise float _1096 = _10603 * _10603;
            precise float _1097 = _9350 * _8620;
            float _10645 = _1097;
            precise float _1098 = _9349 * _8619;
            float _10649 = _1098;
            float _10652 = sqrt(mad(_10619, _10619, mad(_10611, _10611, _1096)));
            precise float _1099 = _10649 * _10652;
            bool _10654 = _10652 == 0.0f;
            precise float _1100 = _10645 * _10652;
            float4 _10667 = heap_tex2darray(min(min((_2791 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_10376), float3(_1099, _1100, round(_9306.y)));
            uint _10682 = min((_10632 + 32u), 2147483584u) >> 2u;
            float2 _10689 = asfloat(uint2(heap_bab(_10633).Load((_10682) << 2u), heap_bab(_10633).Load((_10682 + 1u) << 2u)));
            float _10698 = (((1065353216u | _9435) & 2147483647u) == 0u) ? asfloat(1065353216u & _9435) : max(1.0f, _9434);
            float _1101 = _10698 * _9271;
            float _10702 = _1101;
            precise float _1102 = (-0.5f) + _10667.z;
            float _10703 = mad(_10667.y, 2.0f, -1.0f);
            float _10704 = mad(_10667.x, 2.0f, -1.0f);
            float _10705 = mad(_1102, _9271, 0.5f);
            uint _10706 = asuint(_10705);
            float _1103 = _10702 * _10703;
            bool _10707 = _10702 == 0.0f;
            float _10716 = clamp(((_10706 & 2147483647u) == 0u) ? _10705 : max(_10705, _10705), 0.0f, 1.0f);
            float _10718 = clamp(mad(_10705, 2.0f, -1.0f), 0.0f, 1.0f);
            float _1104 = _10705 * (-2.0f);
            float _1105 = _1104 + 1.0f;
            float _1106 = 0.5f * _10718;
            float _10725 = mad(mad(_10716, 2.0f, -1.0f), asfloat(uint4(_1986, _1986, _1986, heap_bab(_10633).Load((((min((_10632 + 16u), 2147483584u) >> 2u) + 3u) << 2u)))).w, 1.0f);
            float _1107 = _10702 * _10704;
            float _1108 = _10725 * _10569;
            bool _10735 = _10725 == 0.0f;
            float _1109 = _10725 * _10567;
            float _1110 = _10725 * _10565;
            _10748 = asuint(clamp(mad(_1106, _10689.y, mad(_10689.x, clamp(_1105, 0.0f, 1.0f), _10206)), 0.0f, 1.0f));
            _10749 = asuint(_1108);
            _10750 = asuint(_1109);
            _10751 = asuint(_1110);
            _10752 = _10706;
            _10753 = asuint(mad(mad(_10716, -2.0f, 1.0f), asfloat(heap_bab(_10633).Load(min((_10632 + 48u), 2147483584u))), _10262));
            _10754 = asuint(_1103);
            _10755 = asuint(_1107);
        }
        else
        {
            _10748 = asuint(_10206);
            _10749 = asuint(_10569);
            _10750 = asuint(_10567);
            _10751 = asuint(_10565);
            _10752 = 0u;
            _10753 = asuint(_10262);
            _10754 = 0u;
            _10755 = 0u;
        }
        float _10756 = asfloat(_10754);
        float _1111 = (-0.0f) - _10756;
        float _10758 = asfloat(_10755);
        float _1112 = (-0.0f) - _10758;
        float _10759 = mad(_1112, _10758, mad(_1111, _10756, 1.0f));
        uint _10760 = asuint(_10759);
        float4 _10776 = heap_tex2d(min(min(((heap_bab(_2257).Load(min(((_2360 < _2269) ? _2236 : _2360), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_10376), float2(_8619, _8620));
        float _1113 = (-1.0f) + sqrt((((953267991u | _10760) & 2147483647u) == 0u) ? asfloat(953267991u & _10760) : max(9.9999997473787516355514526367188e-05f, _10759));
        float _10779 = mad(_10776.y, 2.0f, -1.0f);
        float _10780 = mad(_10776.x, 2.0f, -1.0f);
        float _1114 = _10308 * _10779;
        bool _10781 = _10308 == 0.0f;
        float _10784 = _1114;
        float _1115 = _10308 * _10780;
        float _10787 = _1115;
        float _1116 = (-0.0f) - _10784;
        float _10789 = mad(_10756, _9434, _10784);
        float _1117 = (-0.0f) - _10787;
        float _10790 = mad(_1117, _10787, mad(_1116, _10784, 1.0f));
        uint _10791 = asuint(_10790);
        float _10792 = mad(_10758, _9434, _10787);
        float _1118 = _10789 * _10789;
        float _10793 = mad(_1113, _9434, 1.0f);
        float _10802 = sqrt((((953267991u | _10791) & 2147483647u) == 0u) ? asfloat(953267991u & _10791) : max(9.9999997473787516355514526367188e-05f, _10790));
        float _1119 = _10793 * _10802;
        float _10806 = _1119;
        float _10808 = rsqrt(mad(_10806, _10806, mad(_10792, _10792, _1118)));
        float _1120 = _10808 * _10789;
        bool _10809 = _10808 == 0.0f;
        float _10812 = _1120;
        float _1121 = _10808 * _10792;
        float _10815 = _1121;
        float _1122 = _10806 * _10808;
        float _10818 = _1122;
        float _10819 = asfloat(_8586 ? _9148 : _9157);
        float _1123 = _10812 * _10819;
        bool _10820 = _10812 == 0.0f;
        float _10824 = asfloat(_8586 ? _9140 : _9161);
        float _1124 = _10812 * _10824;
        float _10828 = asfloat(_8586 ? _9144 : _9153);
        float _1125 = _10812 * _10828;
        float _10838 = mad(_10818, _9100, mad(_10815, asfloat(_8586 ? _9112 : _9135), _1123));
        float _10839 = mad(_10818, _9169, mad(_10815, asfloat(_8586 ? _9096 : _9106), _1124));
        float _10840 = mad(_10818, _9166, mad(_10815, asfloat(_8586 ? _9164 : _9109), _1125));
        float _1126 = asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 432u), 2147483584u) >> 2u) + 1u) << 2u)))).y + 1.0f;
        float _1127 = (-0.0f) - _9404;
        float _1128 = _1127 * _10838;
        float _10845 = asfloat(_10748);
        float _1129 = (-0.0f) - _10845;
        float _10846 = mad(_10845, _1126, _1129);
        float _1130 = (-0.0f) - _9401;
        float _1131 = (-0.0f) - _9407;
        float _1132 = 1.0f - mad(_1131, _10840, mad(_1130, _10839, _1128));
        float _10849 = clamp(_1132, 0.0f, 1.0f);
        float _1133 = _10849 * _10849;
        float _1134 = _1133 * _1133;
        float _1135 = _1133 * _10846;
        float _1136 = _1134 * _1134;
        uint _10894;
        if (_10564)
        {
            float _1137 = _10208 + _10208;
            float _1138 = 1.0f - _10208;
            float _1139 = _1138 * 2.0f;
            float _10859 = asfloat(_10752);
            float _1140 = 1.0f - _10859;
            float _1141 = (-0.0f) - _1137;
            float _1142 = (-0.0f) - _10208;
            float _1143 = (-0.0f) - _1139;
            uint _10874 = tbl_10;
            bool _10876 = (_10874 >> 31u) != 0u;
            _10894 = asuint(mad(asfloat(uint2(_1986, heap_bab(min((_10876 ? HEAP_VIEW_SLOT : _10874), NULL_SLOT)).Load((((min(((_10876 ? (_10874 << 4u) : 0u) + 48u), 2147483584u) >> 2u) + 1u) << 2u)))).y, mad(mad(_1143, _1140, mad(_1141, _10859, 1.0f)), asfloat(((0.5f > _10208) && _10353) ? 0u : 1065353216u), mad(_1137, _10859, _1142)), _10208));
        }
        else
        {
            _10894 = asuint(_10208);
        }
        float _1144 = (-0.4941176474094390869140625f) + asfloat(_10894);
        float _1145 = 0.4941176474094390869140625f + asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 176u), 2147483584u) >> 2u) + 1u) << 2u)))).y;
        _10935 = asuint(mad(asfloat(_10751), _9271, asfloat(_10170)));
        _10936 = asuint(mad(asfloat(_10749), _9271, asfloat(_10171)));
        _10937 = asuint(mad(asfloat(_10750), _9271, asfloat(_10172)));
        _10938 = asuint(mad(mad(_1136, _1135, _10845), _9271, asfloat(_10173)));
        _10939 = asuint(mad(asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 512u), 2147483584u) >> 2u) + 1u) << 2u)))).y, _9271, asfloat(_10174)));
        _10940 = asuint(mad(_10210, _9271, asfloat(_10175)));
        _10941 = asuint(mad(asfloat(_10753), _9271, asfloat(_10176)));
        _10942 = asuint(mad(mad(asfloat(uint2(_1986, heap_bab(_2680).Load((((min((_2679 + 160u), 2147483584u) >> 2u) + 1u) << 2u)))).y, _1144, _1145), _9271, asfloat(_10177)));
        _10943 = asuint(mad(_10840, _9271, asfloat(_10178)));
        _10944 = asuint(mad(_10839, _9271, asfloat(_10179)));
        _10945 = asuint(mad(_10838, _9271, asfloat(_10180)));
    }
    bool _10946 = 0.0f < _9282;
    uint _11694;
    uint _11695;
    uint _11696;
    uint _11697;
    uint _11698;
    uint _11699;
    uint _11700;
    uint _11701;
    uint _11702;
    uint _11703;
    uint _11704;
    if (_10946 ? _10183 : true)
    {
        _11694 = _10935;
        _11695 = _10936;
        _11696 = _10937;
        _11697 = _10938;
        _11698 = _10939;
        _11699 = _10940;
        _11700 = _10941;
        _11701 = _10942;
        _11702 = _10943;
        _11703 = _10944;
        _11704 = _10945;
    }
    else
    {
        float3 _10965 = asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 368u), 2147483584u) >> 2u) + 2u) << 2u))));
        float _10966 = _10965.z;
        float4 _10969 = heap_tex2d(_8627).Sample(heap_sampler(_8605), float2(_8630, _8631));
        float _10970 = _10969.y;
        float _10972 = _10969.z;
        float _10974 = _10969.w;
        float3 _10983 = asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 336u), 2147483584u) >> 2u) + 2u) << 2u))));
        float _10984 = _10983.z;
        float3 _10993 = asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 384u), 2147483584u) >> 2u) + 2u) << 2u))));
        float _10994 = _10993.z;
        uint _10998 = min((_2679 + 416u), 2147483584u) >> 2u;
        float3 _11006 = asfloat(uint3(_1986, ld_6, ld_7));
        float _11007 = _11006.y;
        float3 _11025 = asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 496u), 2147483584u) >> 2u) + 2u) << 2u))));
        float _11026 = _11025.z;
        float3 _11035 = asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 304u), 2147483584u) >> 2u) + 2u) << 2u))));
        float _11036 = _11035.z;
        float3 _11044 = asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 320u), 2147483584u) >> 2u) + 2u) << 2u))));
        float _11045 = _11044.z;
        float3 _11071 = asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 96u), 2147483584u) >> 2u) + 2u) << 2u))));
        float _11072 = _11071.z;
        uint _11100;
        if (_11006.z == 0.0f)
        {
            _11100 = asuint(_10994);
        }
        else
        {
            float _1146 = 1.0f - _10974;
            float _11093 = asfloat(((_10984 > 0.0f) && ((_11036 == 0.0f) && (_10946 && _9408))) ? asuint(_1146) : asuint(_10974));
            float _1147 = _11093 * _10994;
            _11100 = asuint(clamp(_1147, 0.0f, 1.0f));
        }
        float _1148 = _10974 * _10984;
        float _1149 = _10966 * _9235;
        bool _11110 = _10966 == 0.0f;
        bool _11111 = _9235 == 0.0f;
        float _11113 = _1149;
        float _1150 = _10966 * _9251;
        bool _11114 = _9251 == 0.0f;
        float _11116 = _1150;
        bool _11117 = _10946 && _9408;
        float _1151 = _10966 * _9268;
        bool _11120 = _9268 == 0.0f;
        float _11122 = _1151;
        uint _11125 = min((_2679 + 400u), 2147483584u) >> 2u;
        float2 _11132 = asfloat(uint2(ld_8, ld_9));
        float _11133 = _11132.x;
        float _11134 = _11132.y;
        uint _11140 = min(75u, 2047u);
        float4 _11145 = heap_tex2d(min(min(((heap_bab(_2257).Load(min(((_2351 < _2269) ? _2235 : _2351), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_11140), float2(_8630, _8631));
        float _11146 = _11145.x;
        float _11148 = _11145.y;
        float _11150 = _11145.z;
        uint _11246;
        uint _11247;
        uint _11248;
        if ((_11134 < 0.0f) || (_11134 > 0.0f))
        {
            float _1162 = 0.7153999805450439453125f * _11148;
            bool _11219 = _11148 == 0.0f;
            float _1163 = _11146 * _9235;
            float _1164 = _11148 * _9251;
            float _1165 = _11150 * _9268;
            float _11233 = mad(0.07209999859333038330078125f, _11150, mad(0.2125000059604644775390625f, _11146, _1162));
            float _1166 = (-0.0f) - _11146;
            float _1167 = (-0.0f) - _11113;
            float _1168 = (-0.0f) - _11148;
            float _1169 = (-0.0f) - _11116;
            float _1170 = (-0.0f) - _11150;
            float _1171 = (-0.0f) - _11122;
            _11246 = asuint(mad(mad(_1167, _11233, clamp(_1163, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_11113, _11233, _1166)));
            _11247 = asuint(mad(mad(_1169, _11233, clamp(_1164, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_11116, _11233, _1168)));
            _11248 = asuint(mad(mad(_1171, _11233, clamp(_1165, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_11122, _11233, _1170)));
        }
        else
        {
            uint _11209;
            uint _11210;
            uint _11211;
            if (asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 352u), 2147483584u) >> 2u) + 2u) << 2u)))).z == 1.0f)
            {
                float _1156 = _11113 * _11146;
                float _1157 = _11116 * _11148;
                float _1158 = _11122 * _11150;
                _11209 = asuint(clamp(_1156, 0.0f, 1.0f));
                _11210 = asuint(clamp(_1158, 0.0f, 1.0f));
                _11211 = asuint(clamp(_1157, 0.0f, 1.0f));
            }
            else
            {
                float _1152 = 0.7153999805450439453125f * _11148;
                float _11177 = mad(0.07209999859333038330078125f, _11150, mad(0.2125000059604644775390625f, _11146, _1152));
                float _1153 = _11113 * _11177;
                bool _11179 = _11177 == 0.0f;
                float _1154 = _11116 * _11177;
                float _1155 = _11122 * _11177;
                _11209 = asuint(_1153);
                _11210 = asuint(_1155);
                _11211 = asuint(_1154);
            }
            float _1159 = asfloat(_11209) - _11146;
            float _1160 = asfloat(_11211) - _11148;
            float _1161 = asfloat(_11210) - _11150;
            _11246 = asuint(_1159);
            _11247 = asuint(_1160);
            _11248 = asuint(_1161);
        }
        float _11250 = asfloat(_11100);
        float _1172 = asfloat(_11246) * _11250;
        float _1173 = _1172 + _11146;
        float _1174 = asfloat(_11247) * _11250;
        float _1175 = _1174 + _11148;
        float _1176 = asfloat(_11248) * _11250;
        float _1177 = _1176 + _11150;
        bool _11257 = ((_11133 < 0.0f) || (_11133 > 0.0f)) && _11117;
        uint _11258 = _11257 ? asuint(_1173) : asuint(_11146);
        uint _11259 = _11257 ? asuint(_1175) : asuint(_11148);
        uint _11260 = _11257 ? asuint(_1177) : asuint(_11150);
        float _1178 = _11045 * _9214;
        bool _11261 = _11045 == 0.0f;
        float _11264 = _1178;
        float _1179 = _11045 * _9216;
        float _11267 = _1179;
        float _1180 = _11045 * _9218;
        float _11270 = _1180;
        uint _11315;
        uint _11316;
        uint _11317;
        if (_11036 == 1.0f)
        {
            float _11294 = asfloat(_11258);
            float _1185 = _11264 * _11294;
            float _11301 = asfloat(_11259);
            float _1186 = _11267 * _11301;
            float _11308 = asfloat(_11260);
            float _1187 = _11270 * _11308;
            _11315 = asuint(clamp(_1187, 0.0f, 1.0f));
            _11316 = asuint(clamp(_1186, 0.0f, 1.0f));
            _11317 = asuint(clamp(_1185, 0.0f, 1.0f));
        }
        else
        {
            float _11274 = asfloat(_11259);
            float _1181 = 0.7153999805450439453125f * _11274;
            float _11280 = mad(0.07209999859333038330078125f, asfloat(_11260), mad(0.2125000059604644775390625f, asfloat(_11258), _1181));
            float _1182 = _11264 * _11280;
            bool _11282 = _11280 == 0.0f;
            float _1183 = _11267 * _11280;
            float _1184 = _11270 * _11280;
            _11315 = asuint(_1184);
            _11316 = asuint(_1183);
            _11317 = asuint(_1182);
        }
        float _11319 = asfloat(_11258);
        float _1188 = asfloat(_11317) - _11319;
        float _11321 = asfloat(_11259);
        float _1189 = asfloat(_11316) - _11321;
        float _11323 = asfloat(_11260);
        float _1190 = asfloat(_11315) - _11323;
        precise float _1191 = _9439 + clamp(_931, 0.0f, 1.0f);
        float _11324 = asfloat((((_11007 < 0.0f) || (_11007 > 0.0f)) && _11117) ? asuint(clamp(_1148, 0.0f, 1.0f)) : asuint(_10984));
        float _11325 = mad(_1188, _11324, _11319);
        float _11326 = mad(_1189, _11324, _11321);
        float _11327 = mad(_1190, _11324, _11323);
        bool _11328 = 0.0f < _1191;
        float _1192 = _1173 - _11325;
        float _1193 = _1175 - _11326;
        float _1194 = _1177 - _11327;
        float _11329 = mad(_1192, TEXCOORD_1.w, _11325);
        float _11331 = mad(_1193, TEXCOORD_1.w, _11326);
        float _11333 = mad(_1194, TEXCOORD_1.w, _11327);
        uint _11510;
        uint _11511;
        uint _11512;
        uint _11513;
        uint _11514;
        uint _11515;
        uint _11516;
        uint _11517;
        if (_11328)
        {
            uint _11346 = tbl_8;
            bool _11348 = (_11346 >> 31u) != 0u;
            uint _11351 = min((_11348 ? HEAP_VIEW_SLOT : _11346), NULL_SLOT);
            uint _11362 = _11348 ? (_11346 << 4u) : ld_0;
            float _11367 = asfloat(ld_3);
            uint _11368 = 4u + _11362;
            float _11375 = asfloat(ld_4);
            uint _11376 = 8u + _11362;
            float _11383 = asfloat(ld_5);
            uint _11391 = tbl_10;
            bool _11393 = (_11391 >> 31u) != 0u;
            uint _11396 = _11393 ? (_11391 << 4u) : 0u;
            uint _11397 = min((_11393 ? HEAP_VIEW_SLOT : _11391), NULL_SLOT);
            uint _11402 = min((_11396 + 48u), 2147483584u) >> 2u;
            float4 _11410 = asfloat(uint4(_1986, _1986, heap_bab(_11397).Load((_11402 + 2u) << 2u), heap_bab(_11397).Load((_11402 + 3u) << 2u)));
            precise float _1195 = _11367 * _11367;
            precise float _1196 = _9370 * _8631;
            float _11416 = _1196;
            precise float _1197 = _9369 * _8630;
            float _11420 = _1197;
            float _11423 = sqrt(mad(_11383, _11383, mad(_11375, _11375, _1195)));
            precise float _1198 = _11420 * _11423;
            bool _11425 = _11423 == 0.0f;
            precise float _1199 = _11416 * _11423;
            float4 _11438 = heap_tex2darray(min(min((_2791 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_11140), float3(_1198, _1199, round(_9306.z)));
            uint _11444 = min((_11396 + 64u), 2147483584u) >> 2u;
            float4 _11451 = asfloat(uint4(heap_bab(_11397).Load((_11444) << 2u), _1986, _1986, heap_bab(_11397).Load((_11444 + 3u) << 2u)));
            float _11460 = (((1065353216u | _9440) & 2147483647u) == 0u) ? asfloat(1065353216u & _9440) : max(1.0f, _9439);
            float _1200 = _11460 * _9282;
            float _11464 = _1200;
            precise float _1201 = (-0.5f) + _11438.z;
            float _11465 = mad(_11438.y, 2.0f, -1.0f);
            float _11466 = mad(_11438.x, 2.0f, -1.0f);
            float _11467 = mad(_1201, _9282, 0.5f);
            uint _11468 = asuint(_11467);
            float _1202 = _11464 * _11465;
            bool _11469 = _11464 == 0.0f;
            float _11478 = clamp(((_11468 & 2147483647u) == 0u) ? _11467 : max(_11467, _11467), 0.0f, 1.0f);
            float _11480 = clamp(mad(_11467, 2.0f, -1.0f), 0.0f, 1.0f);
            float _1203 = _11467 * (-2.0f);
            float _1204 = _1203 + 1.0f;
            float _1205 = 0.5f * _11480;
            float _11487 = mad(mad(_11478, 2.0f, -1.0f), _11410.z, 1.0f);
            float _1206 = _11464 * _11466;
            float _1207 = _11487 * _11333;
            bool _11497 = _11487 == 0.0f;
            float _1208 = _11487 * _11331;
            float _1209 = _11487 * _11329;
            _11510 = asuint(clamp(mad(_1205, _11451.x, mad(_11410.w, clamp(_1204, 0.0f, 1.0f), _10970)), 0.0f, 1.0f));
            _11511 = asuint(_1207);
            _11512 = asuint(_1208);
            _11513 = asuint(_1209);
            _11514 = _11468;
            _11515 = asuint(mad(mad(_11478, -2.0f, 1.0f), _11451.w, _11026));
            _11516 = asuint(_1202);
            _11517 = asuint(_1206);
        }
        else
        {
            _11510 = asuint(_10970);
            _11511 = asuint(_11333);
            _11512 = asuint(_11331);
            _11513 = asuint(_11329);
            _11514 = 0u;
            _11515 = asuint(_11026);
            _11516 = 0u;
            _11517 = 0u;
        }
        float _11518 = asfloat(_11516);
        float _1210 = (-0.0f) - _11518;
        float _11520 = asfloat(_11517);
        float _1211 = (-0.0f) - _11520;
        float _11521 = mad(_1211, _11520, mad(_1210, _11518, 1.0f));
        uint _11522 = asuint(_11521);
        float4 _11538 = heap_tex2d(min(min(((heap_bab(_2257).Load(min(((_2369 < _2269) ? _2237 : _2369), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_11140), float2(_8630, _8631));
        float _1212 = (-1.0f) + sqrt((((953267991u | _11522) & 2147483647u) == 0u) ? asfloat(953267991u & _11522) : max(9.9999997473787516355514526367188e-05f, _11521));
        float _11541 = mad(_11538.y, 2.0f, -1.0f);
        float _11542 = mad(_11538.x, 2.0f, -1.0f);
        float _1213 = _11072 * _11541;
        bool _11543 = _11072 == 0.0f;
        float _11546 = _1213;
        float _1214 = _11072 * _11542;
        float _11549 = _1214;
        float _1215 = (-0.0f) - _11546;
        float _11551 = mad(_11518, _9439, _11546);
        float _1216 = (-0.0f) - _11549;
        float _11552 = mad(_1216, _11549, mad(_1215, _11546, 1.0f));
        uint _11553 = asuint(_11552);
        float _11554 = mad(_11520, _9439, _11549);
        float _1217 = _11551 * _11551;
        float _11555 = mad(_1212, _9439, 1.0f);
        float _11564 = sqrt((((953267991u | _11553) & 2147483647u) == 0u) ? asfloat(953267991u & _11553) : max(9.9999997473787516355514526367188e-05f, _11552));
        float _1218 = _11555 * _11564;
        float _11568 = _1218;
        float _11570 = rsqrt(mad(_11568, _11568, mad(_11554, _11554, _1217)));
        float _1219 = _11570 * _11551;
        bool _11571 = _11570 == 0.0f;
        float _11574 = _1219;
        float _1220 = _11570 * _11554;
        float _11577 = _1220;
        float _1221 = _11568 * _11570;
        float _11580 = _1221;
        float _11581 = asfloat(_8587 ? _9148 : _9157);
        float _1222 = _11574 * _11581;
        bool _11582 = _11574 == 0.0f;
        float _11586 = asfloat(_8587 ? _9140 : _9161);
        float _1223 = _11574 * _11586;
        float _11590 = asfloat(_8587 ? _9144 : _9153);
        float _1224 = _11574 * _11590;
        float _11600 = mad(_11580, _9100, mad(_11577, asfloat(_8587 ? _9112 : _9135), _1222));
        float _11601 = mad(_11580, _9169, mad(_11577, asfloat(_8587 ? _9096 : _9106), _1223));
        float _11602 = mad(_11580, _9166, mad(_11577, asfloat(_8587 ? _9164 : _9109), _1224));
        float _1225 = asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 432u), 2147483584u) >> 2u) + 2u) << 2u)))).z + 1.0f;
        float _1226 = (-0.0f) - _9404;
        float _1227 = _1226 * _11600;
        float _11607 = asfloat(_11510);
        float _1228 = (-0.0f) - _11607;
        float _11608 = mad(_11607, _1225, _1228);
        float _1229 = (-0.0f) - _9401;
        float _1230 = (-0.0f) - _9407;
        float _1231 = 1.0f - mad(_1230, _11602, mad(_1229, _11601, _1227));
        float _11611 = clamp(_1231, 0.0f, 1.0f);
        float _1232 = _11611 * _11611;
        float _1233 = _1232 * _1232;
        float _1234 = _1232 * _11608;
        float _1235 = _1233 * _1233;
        uint _11653;
        if (_11328)
        {
            float _1236 = _10972 + _10972;
            float _1237 = 1.0f - _10972;
            float _1238 = _1237 * 2.0f;
            float _11621 = asfloat(_11514);
            float _1239 = 1.0f - _11621;
            float _1240 = (-0.0f) - _1236;
            float _1241 = (-0.0f) - _10972;
            float _1242 = (-0.0f) - _1238;
            uint _11636 = tbl_10;
            bool _11638 = (_11636 >> 31u) != 0u;
            _11653 = asuint(mad(asfloat(heap_bab(min((_11638 ? HEAP_VIEW_SLOT : _11636), NULL_SLOT)).Load(min(((_11638 ? (_11636 << 4u) : 0u) + 80u), 2147483584u))), mad(mad(_1242, _1239, mad(_1240, _11621, 1.0f)), asfloat(((0.5f > _10972) && _11117) ? 0u : 1065353216u), mad(_1236, _11621, _1241)), _10972));
        }
        else
        {
            _11653 = asuint(_10972);
        }
        float _1243 = (-0.4941176474094390869140625f) + asfloat(_11653);
        float _1244 = 0.4941176474094390869140625f + asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 176u), 2147483584u) >> 2u) + 2u) << 2u)))).z;
        _11694 = asuint(mad(asfloat(_11513), _9282, asfloat(_10935)));
        _11695 = asuint(mad(asfloat(_11511), _9282, asfloat(_10936)));
        _11696 = asuint(mad(asfloat(_11512), _9282, asfloat(_10937)));
        _11697 = asuint(mad(mad(_1235, _1234, _11607), _9282, asfloat(_10938)));
        _11698 = asuint(mad(asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 512u), 2147483584u) >> 2u) + 2u) << 2u)))).z, _9282, asfloat(_10939)));
        _11699 = asuint(mad(_10974, _9282, asfloat(_10940)));
        _11700 = asuint(mad(asfloat(_11515), _9282, asfloat(_10941)));
        _11701 = asuint(mad(mad(asfloat(uint3(_1986, _1986, heap_bab(_2680).Load((((min((_2679 + 160u), 2147483584u) >> 2u) + 2u) << 2u)))).z, _1243, _1244), _9282, asfloat(_10942)));
        _11702 = asuint(mad(_11602, _9282, asfloat(_10943)));
        _11703 = asuint(mad(_11601, _9282, asfloat(_10944)));
        _11704 = asuint(mad(_11600, _9282, asfloat(_10945)));
    }
    bool _11705 = 0.0f < _9395;
    uint _12457;
    uint _12458;
    uint _12459;
    uint _12460;
    uint _12461;
    uint _12462;
    uint _12463;
    uint _12464;
    uint _12465;
    uint _12466;
    uint _12467;
    if (_11705 ? _10183 : true)
    {
        _12457 = _11694;
        _12458 = _11695;
        _12459 = _11696;
        _12460 = _11697;
        _12461 = _11698;
        _12462 = _11699;
        _12463 = _11700;
        _12464 = _11701;
        _12465 = _11702;
        _12466 = _11703;
        _12467 = _11704;
    }
    else
    {
        uint _11719 = min((_2679 + 416u), 2147483584u) >> 2u;
        float3 _11727 = asfloat(uint3(_1986, ld_6, ld_7));
        float _11728 = _11727.y;
        float4 _11737 = asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 368u), 2147483584u) >> 2u) + 3u) << 2u))));
        float _11738 = _11737.w;
        float4 _11741 = heap_tex2d(_8638).Sample(heap_sampler(_8605), float2(_8641, _8642));
        float _11742 = _11741.y;
        float _11744 = _11741.z;
        float _11746 = _11741.w;
        float4 _11755 = asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 336u), 2147483584u) >> 2u) + 3u) << 2u))));
        float _11756 = _11755.w;
        float4 _11765 = asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 384u), 2147483584u) >> 2u) + 3u) << 2u))));
        float _11766 = _11765.w;
        uint _11770 = min((_2679 + 400u), 2147483584u) >> 2u;
        float2 _11777 = asfloat(uint2(ld_8, ld_9));
        float _11778 = _11777.x;
        float _11779 = _11777.y;
        float4 _11787 = asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 304u), 2147483584u) >> 2u) + 3u) << 2u))));
        float _11788 = _11787.w;
        float4 _11796 = asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 320u), 2147483584u) >> 2u) + 3u) << 2u))));
        float _11797 = _11796.w;
        float4 _11823 = asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 96u), 2147483584u) >> 2u) + 3u) << 2u))));
        float _11824 = _11823.w;
        float4 _11841 = asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 496u), 2147483584u) >> 2u) + 3u) << 2u))));
        float _11842 = _11841.w;
        uint _11871;
        if (_11727.z == 0.0f)
        {
            _11871 = asuint(_11766);
        }
        else
        {
            float _1245 = 1.0f - _11746;
            float _11864 = asfloat(((_11756 > 0.0f) && ((_11788 == 0.0f) && (_11705 && _9408))) ? asuint(_1245) : asuint(_11746));
            float _1246 = _11864 * _11766;
            _11871 = asuint(clamp(_1246, 0.0f, 1.0f));
        }
        float _1247 = _11746 * _11756;
        float _1248 = _11738 * _9235;
        bool _11887 = _11738 == 0.0f;
        bool _11888 = _9235 == 0.0f;
        float _11890 = _1248;
        float _1249 = _11738 * _9251;
        bool _11891 = _9251 == 0.0f;
        float _11893 = _1249;
        bool _11894 = _11705 && _9408;
        float _1250 = _11738 * _9268;
        bool _11897 = _9268 == 0.0f;
        float _11899 = _1250;
        uint _11905 = min(75u, 2047u);
        float4 _11910 = heap_tex2d(min(min(((heap_bab(_2257).Load(min(((_2387 < _2269) ? _2239 : _2387), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_11905), float2(_8641, _8642));
        float _11911 = _11910.x;
        float _11913 = _11910.y;
        float _11915 = _11910.z;
        uint _12005;
        uint _12006;
        uint _12007;
        if ((_11779 < 0.0f) || (_11779 > 0.0f))
        {
            float _1261 = 0.7153999805450439453125f * _11913;
            bool _11978 = _11913 == 0.0f;
            float _1262 = _11911 * _9235;
            float _1263 = _11913 * _9251;
            float _1264 = _11915 * _9268;
            float _11992 = mad(0.07209999859333038330078125f, _11915, mad(0.2125000059604644775390625f, _11911, _1261));
            float _1265 = (-0.0f) - _11911;
            float _1266 = (-0.0f) - _11890;
            float _1267 = (-0.0f) - _11913;
            float _1268 = (-0.0f) - _11893;
            float _1269 = (-0.0f) - _11915;
            float _1270 = (-0.0f) - _11899;
            _12005 = asuint(mad(mad(_1266, _11992, clamp(_1262, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_11890, _11992, _1265)));
            _12006 = asuint(mad(mad(_1268, _11992, clamp(_1263, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_11893, _11992, _1267)));
            _12007 = asuint(mad(mad(_1270, _11992, clamp(_1264, 0.0f, 1.0f)), TEXCOORD_4.z, mad(_11899, _11992, _1269)));
        }
        else
        {
            uint _11968;
            uint _11969;
            uint _11970;
            if (asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 352u), 2147483584u) >> 2u) + 3u) << 2u)))).w == 1.0f)
            {
                float _1255 = _11890 * _11911;
                float _1256 = _11893 * _11913;
                float _1257 = _11899 * _11915;
                _11968 = asuint(clamp(_1255, 0.0f, 1.0f));
                _11969 = asuint(clamp(_1256, 0.0f, 1.0f));
                _11970 = asuint(clamp(_1257, 0.0f, 1.0f));
            }
            else
            {
                float _1251 = 0.7153999805450439453125f * _11913;
                float _11936 = mad(0.07209999859333038330078125f, _11915, mad(0.2125000059604644775390625f, _11911, _1251));
                float _1252 = _11890 * _11936;
                bool _11938 = _11936 == 0.0f;
                float _1253 = _11893 * _11936;
                float _1254 = _11899 * _11936;
                _11968 = asuint(_1252);
                _11969 = asuint(_1253);
                _11970 = asuint(_1254);
            }
            float _1258 = asfloat(_11968) - _11911;
            float _1259 = asfloat(_11969) - _11913;
            float _1260 = asfloat(_11970) - _11915;
            _12005 = asuint(_1258);
            _12006 = asuint(_1259);
            _12007 = asuint(_1260);
        }
        float _12009 = asfloat(_11871);
        float _1271 = asfloat(_12006) * _12009;
        float _1272 = _1271 + _11913;
        float _1273 = asfloat(_12005) * _12009;
        float _1274 = _1273 + _11911;
        float _1275 = asfloat(_12007) * _12009;
        float _1276 = _1275 + _11915;
        float _1277 = _11797 * _9218;
        bool _12016 = _11797 == 0.0f;
        float _12019 = _1277;
        bool _12020 = ((_11778 < 0.0f) || (_11778 > 0.0f)) && _11894;
        uint _12021 = _12020 ? asuint(_1272) : asuint(_11913);
        uint _12022 = _12020 ? asuint(_1274) : asuint(_11911);
        uint _12023 = _12020 ? asuint(_1276) : asuint(_11915);
        float _1278 = _11797 * _9214;
        float _12026 = _1278;
        float _1279 = _11797 * _9216;
        float _12029 = _1279;
        uint _12074;
        uint _12075;
        uint _12076;
        if (_11788 == 1.0f)
        {
            float _12053 = asfloat(_12022);
            float _1284 = _12026 * _12053;
            float _12060 = asfloat(_12021);
            float _1285 = _12029 * _12060;
            float _12067 = asfloat(_12023);
            float _1286 = _12019 * _12067;
            _12074 = asuint(clamp(_1286, 0.0f, 1.0f));
            _12075 = asuint(clamp(_1285, 0.0f, 1.0f));
            _12076 = asuint(clamp(_1284, 0.0f, 1.0f));
        }
        else
        {
            float _12033 = asfloat(_12021);
            float _1280 = 0.7153999805450439453125f * _12033;
            float _12039 = mad(0.07209999859333038330078125f, asfloat(_12023), mad(0.2125000059604644775390625f, asfloat(_12022), _1280));
            float _1281 = _12026 * _12039;
            bool _12041 = _12039 == 0.0f;
            float _1282 = _12029 * _12039;
            float _1283 = _12019 * _12039;
            _12074 = asuint(_1283);
            _12075 = asuint(_1282);
            _12076 = asuint(_1281);
        }
        float _12078 = asfloat(_12023);
        float _1287 = asfloat(_12074) - _12078;
        float _12080 = asfloat(_12022);
        float _1288 = asfloat(_12076) - _12080;
        float _12082 = asfloat(_12021);
        float _1289 = asfloat(_12075) - _12082;
        precise float _1290 = _9444 + clamp(_932, 0.0f, 1.0f);
        float _12083 = asfloat((((_11728 < 0.0f) || (_11728 > 0.0f)) && _11894) ? asuint(clamp(_1247, 0.0f, 1.0f)) : asuint(_11756));
        float _12084 = mad(_1287, _12083, _12078);
        float _12085 = mad(_1288, _12083, _12080);
        float _12086 = mad(_1289, _12083, _12082);
        bool _12087 = 0.0f < _1290;
        float _1291 = _1276 - _12084;
        float _1292 = _1274 - _12085;
        float _1293 = _1272 - _12086;
        float _12088 = mad(_1291, TEXCOORD_1.w, _12084);
        float _12090 = mad(_1292, TEXCOORD_1.w, _12085);
        float _12092 = mad(_1293, TEXCOORD_1.w, _12086);
        uint _12270;
        uint _12271;
        uint _12272;
        uint _12273;
        uint _12274;
        uint _12275;
        uint _12276;
        uint _12277;
        if (_12087)
        {
            precise float _1294 = _9389 * _8641;
            float _12100 = _1294;
            precise float _1295 = _9390 * _8642;
            float _12104 = _1295;
            float _12111 = (((1065353216u | _9445) & 2147483647u) == 0u) ? asfloat(1065353216u & _9445) : max(1.0f, _9444);
            float _1296 = _12111 * _9395;
            float _12115 = _1296;
            uint _12124 = tbl_8;
            bool _12126 = (_12124 >> 31u) != 0u;
            uint _12129 = min((_12126 ? HEAP_VIEW_SLOT : _12124), NULL_SLOT);
            uint _12140 = _12126 ? (_12124 << 4u) : ld_0;
            float _12145 = asfloat(ld_3);
            uint _12146 = 4u + _12140;
            float _12153 = asfloat(ld_4);
            uint _12154 = 8u + _12140;
            float _12161 = asfloat(ld_5);
            uint _12169 = tbl_10;
            bool _12171 = (_12169 >> 31u) != 0u;
            uint _12174 = _12171 ? (_12169 << 4u) : 0u;
            uint _12175 = min((_12171 ? HEAP_VIEW_SLOT : _12169), NULL_SLOT);
            uint _12180 = min((_12174 + 80u), 2147483584u) >> 2u;
            float4 _12191 = asfloat(uint4(_1986, heap_bab(_12175).Load((_12180 + 1u) << 2u), heap_bab(_12175).Load((_12180 + 2u) << 2u), heap_bab(_12175).Load((_12180 + 3u) << 2u)));
            precise float _1297 = _12145 * _12145;
            float _12206 = sqrt(mad(_12161, _12161, mad(_12153, _12153, _1297)));
            precise float _1298 = _12100 * _12206;
            bool _12208 = _12206 == 0.0f;
            precise float _1299 = _12104 * _12206;
            float4 _12221 = heap_tex2darray(min(min((_2791 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_11905), float3(_1298, _1299, round(_9306.w)));
            precise float _1300 = (-0.5f) + _12221.z;
            float _12225 = mad(_12221.x, 2.0f, -1.0f);
            float _12226 = mad(_12221.y, 2.0f, -1.0f);
            float _12227 = mad(_1300, _9395, 0.5f);
            uint _12228 = asuint(_12227);
            float _12233 = clamp(((_12228 & 2147483647u) == 0u) ? _12227 : max(_12227, _12227), 0.0f, 1.0f);
            float _12235 = clamp(mad(_12227, 2.0f, -1.0f), 0.0f, 1.0f);
            float _1301 = _12227 * (-2.0f);
            float _1302 = _1301 + 1.0f;
            float _1303 = 0.5f * _12235;
            float _12242 = mad(mad(_12233, 2.0f, -1.0f), _12191.y, 1.0f);
            float _1304 = _12115 * _12225;
            bool _12243 = _12115 == 0.0f;
            float _1305 = _12115 * _12226;
            float _1306 = _12242 * _12090;
            bool _12257 = _12242 == 0.0f;
            float _1307 = _12242 * _12092;
            float _1308 = _12242 * _12088;
            _12270 = asuint(_1308);
            _12271 = asuint(clamp(mad(_1303, _12191.w, mad(_12191.z, clamp(_1302, 0.0f, 1.0f), _11742)), 0.0f, 1.0f));
            _12272 = asuint(_1307);
            _12273 = asuint(_1306);
            _12274 = _12228;
            _12275 = asuint(mad(mad(_12233, -2.0f, 1.0f), asfloat(uint3(_1986, _1986, heap_bab(_12175).Load((((min((_12174 + 96u), 2147483584u) >> 2u) + 2u) << 2u)))).z, _11842));
            _12276 = asuint(_1304);
            _12277 = asuint(_1305);
        }
        else
        {
            _12270 = asuint(_12088);
            _12271 = asuint(_11742);
            _12272 = asuint(_12092);
            _12273 = asuint(_12090);
            _12274 = 0u;
            _12275 = asuint(_11842);
            _12276 = 0u;
            _12277 = 0u;
        }
        float _12278 = asfloat(_12277);
        float _1309 = (-0.0f) - _12278;
        float _12280 = asfloat(_12276);
        float _1310 = (-0.0f) - _12280;
        float _12281 = mad(_1310, _12280, mad(_1309, _12278, 1.0f));
        uint _12282 = asuint(_12281);
        float4 _12298 = heap_tex2d(min(min(((heap_bab(_2257).Load(min(((_2333 < _2269) ? _2233 : _2333), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_11905), float2(_8641, _8642));
        float _1311 = (-1.0f) + sqrt((((953267991u | _12282) & 2147483647u) == 0u) ? asfloat(953267991u & _12282) : max(9.9999997473787516355514526367188e-05f, _12281));
        float _12301 = mad(_12298.y, 2.0f, -1.0f);
        float _12302 = mad(_12298.x, 2.0f, -1.0f);
        float _1312 = _11824 * _12301;
        bool _12303 = _11824 == 0.0f;
        float _12306 = _1312;
        float _1313 = _11824 * _12302;
        float _12309 = _1313;
        float _1314 = (-0.0f) - _12306;
        float _12311 = mad(_12278, _9444, _12306);
        float _1315 = (-0.0f) - _12309;
        float _12312 = mad(_1315, _12309, mad(_1314, _12306, 1.0f));
        uint _12313 = asuint(_12312);
        float _12314 = mad(_12280, _9444, _12309);
        float _1316 = _12311 * _12311;
        float _12315 = mad(_1311, _9444, 1.0f);
        float _12324 = sqrt((((953267991u | _12313) & 2147483647u) == 0u) ? asfloat(953267991u & _12313) : max(9.9999997473787516355514526367188e-05f, _12312));
        float _1317 = _12315 * _12324;
        float _12328 = _1317;
        float _12330 = rsqrt(mad(_12328, _12328, mad(_12314, _12314, _1316)));
        float _1318 = _12330 * _12311;
        bool _12331 = _12330 == 0.0f;
        float _12334 = _1318;
        float _1319 = _12330 * _12314;
        float _12337 = _1319;
        float _1320 = _12328 * _12330;
        float _12340 = _1320;
        float _12341 = asfloat(_8588 ? _9148 : _9157);
        float _1321 = _12334 * _12341;
        bool _12342 = _12334 == 0.0f;
        float _12346 = asfloat(_8588 ? _9140 : _9161);
        float _1322 = _12334 * _12346;
        float _12350 = asfloat(_8588 ? _9144 : _9153);
        float _1323 = _12334 * _12350;
        float _12360 = mad(_12340, _9100, mad(_12337, asfloat(_8588 ? _9112 : _9135), _1321));
        float _12361 = mad(_12340, _9169, mad(_12337, asfloat(_8588 ? _9096 : _9106), _1322));
        float _12362 = mad(_12340, _9166, mad(_12337, asfloat(_8588 ? _9164 : _9109), _1323));
        float _1324 = asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 432u), 2147483584u) >> 2u) + 3u) << 2u)))).w + 1.0f;
        float _1325 = (-0.0f) - _9404;
        float _1326 = _1325 * _12360;
        float _12367 = asfloat(_12271);
        float _1327 = (-0.0f) - _12367;
        float _12368 = mad(_12367, _1324, _1327);
        float _1328 = (-0.0f) - _9401;
        float _1329 = (-0.0f) - _9407;
        float _1330 = 1.0f - mad(_1329, _12362, mad(_1328, _12361, _1326));
        float _12371 = clamp(_1330, 0.0f, 1.0f);
        float _1331 = _12371 * _12371;
        float _1332 = _1331 * _1331;
        float _1333 = _1331 * _12368;
        float _1334 = _1332 * _1332;
        uint _12416;
        if (_12087)
        {
            float _1335 = _11744 + _11744;
            float _1336 = 1.0f - _11744;
            float _1337 = _1336 * 2.0f;
            float _12381 = asfloat(_12274);
            float _1338 = 1.0f - _12381;
            float _1339 = (-0.0f) - _1335;
            float _1340 = (-0.0f) - _11744;
            float _1341 = (-0.0f) - _1337;
            uint _12396 = tbl_10;
            bool _12398 = (_12396 >> 31u) != 0u;
            _12416 = asuint(mad(asfloat(uint4(_1986, _1986, _1986, heap_bab(min((_12398 ? HEAP_VIEW_SLOT : _12396), NULL_SLOT)).Load((((min(((_12398 ? (_12396 << 4u) : 0u) + 96u), 2147483584u) >> 2u) + 3u) << 2u)))).w, mad(mad(_1341, _1338, mad(_1339, _12381, 1.0f)), asfloat(((0.5f > _11744) && _11894) ? 0u : 1065353216u), mad(_1335, _12381, _1340)), _11744));
        }
        else
        {
            _12416 = asuint(_11744);
        }
        float _1342 = (-0.4941176474094390869140625f) + asfloat(_12416);
        float _1343 = 0.4941176474094390869140625f + asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 176u), 2147483584u) >> 2u) + 3u) << 2u)))).w;
        _12457 = asuint(mad(asfloat(_12273), _9395, asfloat(_11694)));
        _12458 = asuint(mad(asfloat(_12270), _9395, asfloat(_11695)));
        _12459 = asuint(mad(asfloat(_12272), _9395, asfloat(_11696)));
        _12460 = asuint(mad(mad(_1334, _1333, _12367), _9395, asfloat(_11697)));
        _12461 = asuint(mad(asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 512u), 2147483584u) >> 2u) + 3u) << 2u)))).w, _9395, asfloat(_11698)));
        _12462 = asuint(mad(_11746, _9395, asfloat(_11699)));
        _12463 = asuint(mad(asfloat(_12275), _9395, asfloat(_11700)));
        _12464 = asuint(mad(mad(asfloat(uint4(_1986, _1986, _1986, heap_bab(_2680).Load((((min((_2679 + 160u), 2147483584u) >> 2u) + 3u) << 2u)))).w, _1342, _1343), _9395, asfloat(_11701)));
        _12465 = asuint(mad(_12362, _9395, asfloat(_11702)));
        _12466 = asuint(mad(_12361, _9395, asfloat(_11703)));
        _12467 = asuint(mad(_12360, _9395, asfloat(_11704)));
    }
    float _1344 = 1.0f - TEXCOORD_1.w;
    bool _12468 = 3.0f == _2693;
    float _12472 = mad(_9397, asfloat(_8314), asfloat(_12467));
    float _12473 = asfloat(_12462);
    float _1345 = _12473 * _1344;
    float _12477 = _1345;
    float _12486 = mad(_9397, asfloat(_8308), asfloat(_12457));
    uint _12487 = asuint(_12486);
    float _1346 = 1.0f - _9216;
    uint _12497 = min((_2679 + 336u), 2147483584u) >> 2u;
    float4 _12510 = asfloat(uint4(heap_bab(_2680).Load((_12497) << 2u), heap_bab(_2680).Load((_12497 + 1u) << 2u), heap_bab(_2680).Load((_12497 + 2u) << 2u), heap_bab(_2680).Load((_12497 + 3u) << 2u)));
    float _12512 = _12510.y;
    uint _12517 = min((_2679 + 400u), 2147483584u) >> 2u;
    float4 _12525 = asfloat(uint4(_1986, _1986, heap_bab(_2680).Load((_12517 + 2u) << 2u), heap_bab(_2680).Load((_12517 + 3u) << 2u)));
    float _12526 = _12525.z;
    float _1347 = 1.0f - _9214;
    float _12539 = mad(_9397, asfloat(_8306), asfloat(_12458));
    uint _12540 = asuint(_12539);
    float _1348 = 1.0f - _9218;
    float _1349 = _8716 * _9271;
    bool _12543 = _9271 == 0.0f;
    float _12548 = mad(_9397, asfloat(_8307), asfloat(_12459));
    uint _12549 = asuint(_12548);
    float _12552 = mad(_9397, asfloat(_8313), asfloat(_12466));
    float _12553 = asfloat(_12468 ? asuint(_884) : (_2909 ? _9135 : _9112));
    float _1350 = _12472 * _12553;
    bool _12554 = _12472 == 0.0f;
    float _12558 = asfloat(_12468 ? asuint(_881) : (_2909 ? _9157 : _9148));
    float _1351 = _12472 * _12558;
    bool _12559 = _12558 == 0.0f;
    float _1352 = _12472 * _9100;
    bool _12563 = _9100 == 0.0f;
    float _1353 = 1.0f - _9397;
    float _12568 = mad(_9397, asfloat(_8312), asfloat(_12465));
    float _12569 = asfloat(_12468 ? asuint(_874) : (_2909 ? _9106 : _9096));
    float _12572 = asfloat(_12468 ? asuint(_882) : (_2909 ? _9161 : _9140));
    float _1354 = _12512 * _9271;
    bool _12577 = asfloat(heap_bab(_2680).Load(min((_2679 + 416u), 2147483584u))) > 0.0f;
    float _1355 = _12526 * _12477;
    float _12581 = _1355;
    float _12583 = mad(_8714.z, _9282, mad(_8714.w, _9395, mad(_8714.x, _9278, _1349)));
    float _12590 = asfloat(_12577 ? asuint(_1346) : asuint(_9216));
    float _1356 = 0.7153999805450439453125f * _12590;
    float _12594 = mad(_2768.x, asfloat(_2932 ? _2897 : (_2909 ? _2883 : _2877)), _2768.z);
    float _12599 = asfloat(_12468 ? asuint(_885) : (_2909 ? _9109 : _9164));
    float _12600 = mad(_12568, _12599, mad(_12552, _12569, _1350));
    float _12604 = asfloat(_12468 ? asuint(_883) : (_2909 ? _9153 : _9144));
    float _12605 = mad(_12568, _12604, mad(_12552, _12572, _1351));
    float _12606 = mad(_12568, _9166, mad(_12552, _9169, _1352));
    float _12608 = mad(_2768.y, asfloat(_2932 ? _2900 : (_2909 ? _2886 : _2880)), _2768.w);
    float _1357 = _12525.w + mad(0.07209999859333038330078125f, asfloat(_12577 ? asuint(_1348) : asuint(_9218)), mad(0.2125000059604644775390625f, asfloat(_12577 ? asuint(_1347) : asuint(_9214)), _1356));
    float _1358 = _12581 * _1357;
    float _1359 = 1.0f - TEXCOORD_8.x;
    float _1360 = _1353 * _1359;
    float _12621 = _1360;
    float _1361 = _12621 * _12583;
    float _12625 = _1361;
    uint _12626 = asuint(_12625);
    uint _12634;
    uint _12635;
    if (_2694 <= 1.0f)
    {
        _12634 = asuint(_12608);
        _12635 = asuint(_12594);
    }
    else
    {
        _12634 = asuint(mad(0.99609375f, _12608, 0.001953125f));
        _12635 = asuint(mad(0.99609375f, _12594, 0.001953125f));
    }
    uint _12644;
    uint _12645;
    if (_2694 <= 0.0f)
    {
        _12644 = min((_2792 >> 5u), TITLE_LIMIT);
        _12645 = 67u;
    }
    else
    {
        _12644 = min((_2792 >> 5u), TITLE_LIMIT);
        _12645 = 64u;
    }
    float4 _12656 = heap_tex2d(min(_12644, NULL_SLOT)).Sample(heap_sampler(min(_12645, 2047u)), float2(asfloat(_12635), asfloat(_12634)));
    float _12665 = (((953267991u | _12626) & 2147483647u) == 0u) ? asfloat(953267991u & _12626) : max(9.9999997473787516355514526367188e-05f, _12625);
    uint _12674 = tbl_11;
    bool _12676 = (_12674 >> 31u) != 0u;
    uint _12679 = min((_12676 ? HEAP_VIEW_SLOT : _12674), NULL_SLOT);
    uint _12690 = _12676 ? (_12674 << 4u) : _9.Load(min((min(_12674, 2097151u) << 2u), 2147483584u));
    uint _12691 = 304u + _12690;
    float _12698 = asfloat(heap_bab(_12679).Load(min(((_12691 < _12690) ? 304u : _12691), 2147483584u)));
    uint _12699 = 308u + _12690;
    float _12706 = asfloat(heap_bab(_12679).Load(min(((_12699 < _12690) ? 308u : _12699), 2147483584u)));
    uint _12707 = 312u + _12690;
    float _12714 = asfloat(heap_bab(_12679).Load(min(((_12707 < _12690) ? 312u : _12707), 2147483584u)));
    uint _12715 = 316u + _12690;
    uint _12723 = 320u + _12690;
    float _12730 = asfloat(heap_bab(_12679).Load(min(((_12723 < _12690) ? 320u : _12723), 2147483584u)));
    uint _12731 = 324u + _12690;
    float _12738 = asfloat(heap_bab(_12679).Load(min(((_12731 < _12690) ? 324u : _12731), 2147483584u)));
    uint _12741 = min((_2679 + 80u), 2147483584u) >> 2u;
    float4 _12754 = asfloat(uint4(heap_bab(_2680).Load((_12741) << 2u), heap_bab(_2680).Load((_12741 + 1u) << 2u), heap_bab(_2680).Load((_12741 + 2u) << 2u), heap_bab(_2680).Load((_12741 + 3u) << 2u)));
    float _12759 = mad(_12656.y, 2.0f, -1.0f);
    float _12760 = mad(_12656.x, 2.0f, -1.0f);
    float _1362 = _12759 * _12665;
    bool _12762 = _12665 == 0.0f;
    float _12764 = _1362;
    float _1363 = _12760 * _12665;
    float _12767 = _1363;
    float _1364 = (-0.0f) - _12764;
    float _1365 = _12764 * _12605;
    bool _12771 = _12764 == 0.0f;
    float _1366 = (-0.0f) - _12767;
    float _12775 = mad(_1366, _12767, mad(_1364, _12764, 1.0f));
    uint _12776 = asuint(_12775);
    float _1367 = (-0.0f) - _12600;
    float _1368 = (-0.0f) - (_1365);
    float _1369 = 1.0f + sqrt((((953267991u | _12776) & 2147483647u) == 0u) ? asfloat(953267991u & _12776) : max(9.9999997473787516355514526367188e-05f, _12775));
    float _12786 = mad(_1369, _12606, mad(_12767, _1367, _1368));
    float _1370 = rcp(_1369);
    float _1371 = _12786 * _12764;
    bool _12787 = _12786 == 0.0f;
    float _1372 = _12786 * _12767;
    float _12793 = mad(_1371, _1370, _12605);
    float _12794 = mad(_1372, _1370, _12600);
    float _1373 = _12786 - _12606;
    float _1374 = asfloat(heap_bab(_12679).Load(min(((_12715 < _12690) ? 316u : _12715), 2147483584u))) - _12714;
    float _1375 = _2210 - _12714;
    float _1376 = _12793 * _12793;
    float _12796 = clamp(mad(_12754.y, 0.039999999105930328369140625f, 0.039999999105930328369140625f), 0.0f, 1.0f);
    float _1377 = rcp(_1374);
    uint _12797 = asuint(_1377);
    uint _12801 = (_12797 >> 23u) & 255u;
    bool _12805 = _12801 == 255u;
    bool _12806 = (_12797 & 8388607u) == 0u;
    uint _12811 = _12805 ? 9u : ((_12801 == 0u) ? (_12806 ? 6u : 7u) : 8u);
    float _12822 = rsqrt(mad(_1373, _1373, mad(_12794, _12794, _1376)));
    float _1378 = _12822 * _12793;
    bool _12823 = _12822 == 0.0f;
    float _12826 = _1378;
    float _1379 = _12822 * _12794;
    float _12830 = _1379;
    float _1380 = _12826 * _12558;
    bool _12831 = _12826 == 0.0f;
    float _1381 = _12826 * _12572;
    float _1382 = _12826 * _12604;
    float _1383 = _12822 * _1373;
    float _12845 = _1383;
    bool _12849 = _12730 > 0.0f;
    float _12854 = asfloat((((516u >> (((!_12806) && _12805) ? uint((_12797 & 4194304u) != 0u) : (((_12797 >> 31u) != 0u) ? (11u - _12811) : _12811))) & 1u) != 0u) ? (2147483647u & _12797) : _12797);
    float _1384 = _12854 * _1375;
    bool _12855 = _12854 == 0.0f;
    float _12859 = clamp(_1384, 0.0f, 1.0f);
    float _1385 = 1.0f - sqrt(abs(_12730));
    uint _12863 = asuint(_1385);
    uint _12868;
    if (_12849)
    {
        float _1386 = rcp(_1385);
        _12868 = asuint(_1386);
    }
    else
    {
        _12868 = _12863;
    }
    float _1387 = _12738 - _12859;
    float _12869 = asfloat(_12868);
    float _1388 = _1387 * _12869;
    float _12873 = _1388;
    bool _12874 = _12738 > _12859;
    float _1389 = _12873 + _12859;
    float _12875 = _12874 ? _1389 : _12869;
    float _1390 = _12738 * _12859;
    bool _12876 = _12738 == 0.0f;
    float _12880 = _12874 ? (_1390) : _12859;
    float _1391 = rcp(_12875);
    float _12881 = _12874 ? _1391 : _1387;
    float _1392 = _12880 * _12881;
    float _12886 = _12874 ? (_1392) : _12859;
    bool _12887 = !_12874;
    float _1393 = 1.00000095367431640625f - _12886;
    float _1394 = (-1.0f) + _12886;
    float _12889 = _12887 ? _1394 : _12886;
    float _1395 = (_12887 ? _1393 : _12881) - _12873;
    float _1396 = 1.0f - _12738;
    float _12891 = _12887 ? _1396 : _12881;
    float _1397 = rcp((_12887 ? _1395 : _12875));
    float _1398 = _12891 * _12889;
    float _12899 = _12887 ? mad(_12887 ? (_1398) : _12886, _12887 ? _1397 : _12845, 1.0f) : _12886;
    uint _12901 = QuadReadAcrossX(asuint(_9271));
    uint _12902 = QuadReadAcrossX(asuint(_9278));
    float _1399 = _12706 - _12698;
    precise float _1400 = (-0.0f) - _9404;
    float _1401 = _1400 * _9100;
    bool _12908 = _1400 == 0.0f;
    precise float _1402 = asfloat(_12901) + _9271;
    precise float _1403 = asfloat(_12902) + _9278;
    float _12916 = mad(_1399, clamp(((asuint(_12899) & 2147483647u) == 0u) ? _12899 : max(_12899, _12899), 0.0f, 1.0f), _12698);
    precise float _1404 = (-0.0f) - _9401;
    uint _12918 = QuadReadAcrossY(asuint(_1402));
    uint _12919 = QuadReadAcrossY(asuint(_1403));
    uint _12920 = QuadReadAcrossX(asuint(_9395));
    precise float _1405 = asfloat(QuadReadAcrossX(asuint(_9282))) + _9282;
    float _1406 = _12796 * _9271;
    precise float _1407 = asfloat(_12918) + _1402;
    precise float _1408 = asfloat(_12919) + _1403;
    precise float _1409 = (-0.0f) - _9407;
    float _12928 = mad(_1409, _9166, mad(_1404, _9169, _1401));
    uint _12929 = asuint(_12928);
    precise float _1410 = asfloat(_12920) + _9395;
    uint _12932 = QuadReadAcrossY(asuint(_1405));
    precise float _1411 = 0.25f * _1407;
    float _12934 = _1411;
    precise float _1412 = 0.25f * _1408;
    float _12937 = _1412;
    precise float _1413 = asfloat(_12932) + _1405;
    bool _12949 = _12934 > _12937;
    float _1414 = (-0.4941176474094390869140625f) + mad(_9397, asfloat(_8311), asfloat(_12464));
    precise float _1415 = asfloat(QuadReadAcrossY(asuint(_1410))) + _1410;
    precise float _1416 = 0.25f * _1413;
    float _12953 = _1416;
    uint _12954 = asuint(_12953);
    uint _12955 = _12949 ? asuint(_12934) : asuint(_12937);
    float _1417 = rcp(((((1043451567u | _12929) & 2147483647u) == 0u) ? asfloat(1043451567u & _12929) : max(0.17363999783992767333984375f, _12928)));
    float _12957 = asfloat(_8305);
    precise float _1418 = _9397 * _12957;
    float _1419 = _12916 * _1414;
    float _12965 = _1419;
    precise float _1420 = 0.25f * _1415;
    float _12967 = _1420;
    uint _12968 = asuint(_12967);
    float _12969 = asfloat(_12955);
    float _12976 = (((_12954 | _12955) & 2147483647u) == 0u) ? asfloat(_12954 & _12955) : max(_12953, _12969);
    uint _12977 = asuint(_12976);
    float _12980 = mad(_12473, asfloat(_12463), _1418);
    bool _12982 = _12967 > _12976;
    float _1421 = _12965 * _1417;
    float _12986 = _1421;
    uint _13032;
    if (((((_12968 | _12977) & 2147483647u) == 0u) ? asfloat(_12968 & _12977) : max(_12967, _12976)) > _9397)
    {
        uint _13000 = _12982 ? 3u : ((_12953 > _12969) ? 2u : uint(_12949));
        uint _13004 = min((_2679 + 448u), 2147483584u) >> 2u;
        float4 _13017 = asfloat(uint4(heap_bab(_2680).Load((_13004) << 2u), heap_bab(_2680).Load((_13004 + 1u) << 2u), heap_bab(_2680).Load((_13004 + 2u) << 2u), heap_bab(_2680).Load((_13004 + 3u) << 2u)));
        _13032 = uint(asfloat(_12982 ? asuint(_13017.w) : ((2u == _13000) ? asuint(_13017.z) : ((1u == _13000) ? asuint(_13017.y) : asuint(_13017.x)))));
    }
    else
    {
        _13032 = 0u;
    }
    uint _13042 = min(tbl_12, NULL_SLOT);
    uint _13045_dummy_parameter;
    uint _13046;
    spvTextureSize(heap_tex2d(_13042), 0u, _13046);
    uint4 _13047 = uint4(spvTextureSize(heap_tex2d(_13042), 0u, _13045_dummy_parameter), _1986, _13046);
    uint _13051 = _13047.x - 1u;
    uint _13058 = ((_13051 >> 2u) & 16383u) | ((_13047.y - 1u) << 14u);
    float _13061 = sqrt(_9285);
    float _1422 = _12980 * _2940;
    bool _13062 = _12980 == 0.0f;
    float _13064 = _1422;
    float _1423 = _12980 * _2917;
    float _13066 = _1423;
    float _1424 = _12980 * _2921;
    float _13068 = _1424;
    float _13069 = asfloat(_12461);
    precise float _1425 = _13069 * _873;
    float _13072 = _1425;
    uint _13081 = tbl_13;
    bool _13083 = (_13081 >> 31u) != 0u;
    uint _13086 = min((_13083 ? HEAP_VIEW_SLOT : _13081), NULL_SLOT);
    uint _13097 = _13083 ? (_13081 << 4u) : _9.Load(min((min(_13081, 2097151u) << 2u), 2147483584u));
    uint _13098 = 256u + _13097;
    uint _13106 = 260u + _13097;
    float _13113 = asfloat(heap_bab(_13086).Load(min(((_13106 < _13097) ? 260u : _13106), 2147483584u)));
    uint _13114 = 264u + _13097;
    uint _13122 = 268u + _13097;
    float _13129 = asfloat(heap_bab(_13086).Load(min(((_13122 < _13097) ? 268u : _13122), 2147483584u)));
    uint _13130 = 272u + _13097;
    float _13137 = asfloat(heap_bab(_13086).Load(min(((_13130 < _13097) ? 272u : _13130), 2147483584u)));
    uint _13138 = 276u + _13097;
    float _13145 = asfloat(heap_bab(_13086).Load(min(((_13138 < _13097) ? 276u : _13138), 2147483584u)));
    uint _13146 = 280u + _13097;
    float _13153 = asfloat(heap_bab(_13086).Load(min(((_13146 < _13097) ? 280u : _13146), 2147483584u)));
    uint _13154 = 236u + _13097;
    uint _13162 = 240u + _13097;
    uint _13170 = 244u + _13097;
    precise float _1426 = _13129 * (-2.0f);
    float _13179 = _1426;
    precise float _1427 = _2906 - asfloat(heap_bab(_13086).Load(min(((_13162 < _13097) ? 240u : _13162), 2147483584u)));
    precise float _1428 = _2905 - asfloat(heap_bab(_13086).Load(min(((_13154 < _13097) ? 236u : _13154), 2147483584u)));
    precise float _1429 = _13137 + _13137;
    precise float _1430 = _13129 + _13129;
    precise float _1431 = (-0.0f) - _1427;
    float _13180 = mad(_1431, asfloat(heap_bab(_13086).Load(min(((_13114 < _13097) ? 264u : _13114), 2147483584u))), 1.0f);
    precise float _1432 = _13113 * _1428;
    float _13184 = _1432;
    uint _13185 = 176u + _13097;
    float _13192 = asfloat(heap_bab(_13086).Load(min(((_13185 < _13097) ? 176u : _13185), 2147483584u)));
    uint _13193 = 180u + _13097;
    float4 _13205 = heap_tex2d(_13042).GatherRed(_11, float2(_13184, _13180));
    float _13206 = _13205.x;
    float _13207 = _13205.y;
    float _13208 = _13205.z;
    float _13209 = _13205.w;
    uint _13210 = 1852u + _12690;
    uint _13218 = 1856u + _12690;
    uint _13226 = 1860u + _12690;
    float _13233 = asfloat(heap_bab(_12679).Load(min(((_13226 < _12690) ? 1860u : _13226), 2147483584u)));
    uint _13234 = 1864u + _12690;
    float _13241 = asfloat(heap_bab(_12679).Load(min(((_13234 < _12690) ? 1864u : _13234), 2147483584u)));
    uint _13242 = 1900u + _12690;
    uint _13250 = 1904u + _12690;
    float _13257 = asfloat(heap_bab(_12679).Load(min(((_13250 < _12690) ? 1904u : _13250), 2147483584u)));
    uint _13258 = 1956u + _12690;
    uint _13266 = 1960u + _12690;
    uint _13274 = 1964u + _12690;
    float _13281 = asfloat(heap_bab(_12679).Load(min(((_13274 < _12690) ? 1964u : _13274), 2147483584u)));
    uint _13287 = heap_bab(_13086).Load(min(_13097, 2147483584u));
    uint _13288 = 160u + _13097;
    float _13295 = asfloat(heap_bab(_13086).Load(min(((_13288 < _13097) ? 160u : _13288), 2147483584u)));
    uint _13296 = 164u + _13097;
    float _13303 = asfloat(heap_bab(_13086).Load(min(((_13296 < _13097) ? 164u : _13296), 2147483584u)));
    uint _13304 = 168u + _13097;
    float _13311 = asfloat(heap_bab(_13086).Load(min(((_13304 < _13097) ? 168u : _13304), 2147483584u)));
    uint _13312 = 172u + _13097;
    float _13319 = asfloat(heap_bab(_13086).Load(min(((_13312 < _13097) ? 172u : _13312), 2147483584u)));
    uint _13329 = (((2415923116u | ((_13047.w - 1u) << 16u)) >> 12u) & 15u) & 31u;
    precise float _1433 = asfloat(heap_bab(_13086).Load(min(((_13193 < _13097) ? 180u : _13193), 2147483584u))) - _13192;
    float _1434 = rcp(_13241);
    precise float _1435 = _13257 + 1.0f;
    float _13335 = clamp(mad(asfloat(heap_bab(_12679).Load(min(((_13258 < _12690) ? 1956u : _13258), 2147483584u))), _13061, asfloat(heap_bab(_12679).Load(min(((_13266 < _12690) ? 1960u : _13266), 2147483584u)))), 0.0f, 1.0f);
    precise float _1436 = _13319 * _2894;
    precise float _1437 = _13233 * _13061;
    bool _13344 = _13061 == 0.0f;
    float _13346 = _1437;
    float _1438 = _13064 * _13335;
    bool _13348 = _13335 == 0.0f;
    float _13350 = _1438;
    float _1439 = _13066 * _13335;
    float _13353 = _1439;
    float _1440 = _13068 * _13335;
    float _13356 = _1440;
    float _1441 = rcp(_1435);
    uint _13357 = asuint(_1441);
    float _13358 = mad(_1433, clamp(_1436, 0.0f, 1.0f), _13192);
    float _1442 = _13350 * _9287;
    float _1443 = _13353 * _9287;
    float _1444 = _13356 * _9287;
    float _13368 = frac(mad(float(int((((((_13051 << 30u) >> 30u) | (_13058 << 2u)) & 65535u) + 1u) >> _13329)), _13184, -0.5f));
    float _13370 = (_13368 >= 1.0f) ? 0.999999940395355224609375f : _13368;
    float _13371 = frac(mad(float(int((((_13058 >> 14u) & 65535u) + 1u) >> _13329)), _13180, -0.5f));
    float _13373 = (_13371 >= 1.0f) ? 0.999999940395355224609375f : _13371;
    float _1445 = (-0.0f) - (_1442);
    float _13374 = mad(_1445, _13281, mad(_12845, _9169, mad(_12830, _12569, _1381)));
    float _1446 = (-0.0f) - (_1443);
    float _13375 = mad(_1446, _13281, mad(_12845, _9100, mad(_12830, _12553, _1380)));
    float _1447 = (-0.0f) - (_1444);
    float _13376 = mad(_1447, _13281, mad(_12845, _9166, mad(_12830, _12599, _1382)));
    precise float _1448 = _13346 * _1434;
    uint _13383 = (_13357 >> 23u) & 255u;
    bool _13387 = _13383 == 255u;
    bool _13388 = (_13357 & 8388607u) == 0u;
    uint _13393 = _13387 ? 9u : ((_13383 == 0u) ? (_13388 ? 6u : 7u) : 8u);
    precise float _1449 = _13257 + (_896);
    float _13405 = clamp(mad(_13061, asfloat(heap_bab(_12679).Load(min(((_13210 < _12690) ? 1852u : _13210), 2147483584u))), asfloat(heap_bab(_12679).Load(min(((_13218 < _12690) ? 1856u : _13218), 2147483584u)))), 0.0f, 1.0f);
    precise float _1450 = _13295 * _13358;
    bool _13408 = _13358 == 0.0f;
    precise float _1451 = 1.0f + floor(_1448);
    precise float _1452 = _13207 - _13208;
    precise float _1453 = _13206 - _13209;
    precise float _1454 = _13208 - _13209;
    precise float _1455 = _13145 * _13206;
    bool _13412 = _13145 == 0.0f;
    precise float _1456 = _1452 - _1453;
    precise float _1457 = _13145 * _1454;
    precise float _1458 = (-0.0f) - _13145;
    precise float _1459 = (-0.0f) - (_1455);
    precise float _1460 = _13145 * _1453;
    precise float _1461 = _1429 * _1430;
    bool _13423 = _1429 == 0.0f;
    float _13426 = _1461;
    precise float _1462 = _13145 * _1456;
    float _13430 = mad(_1454, _13370, _13209);
    precise float _1463 = _13207 - _13206;
    float _13433 = mad(_1462, _13370, _1460);
    float _1464 = _13375 * _13375;
    float _13434 = mad(mad(_13145, _13207, mad(_1458, _1454, _1459)), _13373, _1457);
    precise float _1465 = _13311 * _13358;
    precise float _1466 = _13179 * _13433;
    float _13442 = _1466;
    precise float _1467 = _1429 * _13434;
    float _13446 = _1467;
    precise float _1468 = mad(_1463, _13370, _13206) - _13430;
    precise float _1469 = _13303 * _13358;
    precise float _1470 = _13442 * _13442;
    float _13451 = asfloat((((516u >> (((!_13388) && _13387) ? uint((_13357 & 4194304u) != 0u) : (((_13357 >> 31u) != 0u) ? (11u - _13393) : _13393))) & 1u) != 0u) ? (2147483647u & _13357) : _13357);
    precise float _1471 = _13451 * _1449;
    float _13456 = clamp(_1471, 0.0f, 1.0f);
    precise float _1472 = _13241 * _1451;
    float _13463 = rsqrt(mad(_13376, _13376, mad(_13374, _13374, _1464)));
    float _13465 = rsqrt(mad(_13426, _13426, mad(_13446, _13446, _1470)));
    float _1473 = _13375 * _13463;
    bool _13467 = _13463 == 0.0f;
    float _13469 = _1473;
    float _1474 = _13376 * _13463;
    float _13472 = _1474;
    float _13473 = mad(asfloat(heap_bab(_13086).Load(min(((_13098 < _13097) ? 256u : _13098), 2147483584u))), mad(_1468, _13373, _13430), asfloat(heap_bab(_13086).Load(min(((_13170 < _13097) ? 244u : _13170), 2147483584u))));
    float _1475 = _13374 * _13463;
    float _13476 = _1475;
    precise float _1476 = _13446 * _13465;
    bool _13478 = _13465 == 0.0f;
    float _13480 = _1476;
    precise float _1477 = _13442 * _13465;
    float _13483 = _1477;
    precise float _1478 = (-0.0f) - _13426;
    precise float _1479 = _13465 * _1478;
    float _13486 = _1479;
    uint _13941;
    uint _13942;
    uint _13943;
    if (_13287 == 0u)
    {
        _13941 = 0u;
        _13942 = 0u;
        _13943 = 0u;
    }
    else
    {
        precise float _1480 = _2894 - _13473;
        precise float _1481 = _13473 - _2894;
        uint _13497;
        uint _13499;
        uint _13501;
        uint _13871;
        uint _13872;
        uint _13873;
        uint _13491 = 0u;
        uint _13494 = 0u;
        uint _13496 = 0u;
        uint _13498 = 0u;
        uint _13500 = 0u;
        float _13536;
        uint _13555;
        bool _13741;
        float _13749;
        float _13758;
        float _13767;
        float _13775;
        float _13784;
        float _13793;
        float _13802;
        float _13818;
        uint _13819;
        float _13820;
        uint _13821;
        float _13822;
        uint _13823;
    uint _13512 = tbl_14;
    bool _13514 = (_13512 >> 31u) != 0u;
    uint _13517 = min((_13514 ? HEAP_VIEW_SLOT : _13512), NULL_SLOT);
    uint _13528 = _13514 ? (_13512 << 4u) : _9.Load(min((min(_13512, 2097151u) << 2u), 2147483584u));
    ByteAddressBuffer loop_bab = heap_bab(_13517);
    SamplerState loop_sampler = heap_sampler(_8652);
        for (;;)
        {
            uint _13502 = _13494 * 144u;
            uint _13503 = _13502 + 128u;
            uint _13529 = _13503 + _13528;
            _13536 = asfloat(loop_bab.Load(min(((_13529 < _13528) ? _13503 : _13529), 2147483584u)));
            uint _13537 = _13503 + 4u;
            uint _13538 = _13537 + _13528;
            float _13545 = asfloat(loop_bab.Load(min(((_13538 < _13528) ? _13537 : _13538), 2147483584u)));
            uint _13546 = _13503 + 8u;
            uint _13547 = _13546 + _13528;
            _13555 = loop_bab.Load(min(((_13547 < _13528) ? _13546 : _13547), 2147483584u));
            uint _13556 = _13503 + 12u;
            uint _13557 = _13556 + _13528;
            uint _13566 = _13502 + _13528;
            uint _13574 = _13502 + 4u;
            uint _13575 = _13574 + _13528;
            uint _13583 = _13502 + 8u;
            uint _13584 = _13583 + _13528;
            uint _13592 = _13502 + 24u;
            uint _13593 = _13592 + _13528;
            float _13600 = asfloat(loop_bab.Load(min(((_13593 < _13528) ? _13592 : _13593), 2147483584u)));
            uint _13601 = _13592 + 4u;
            uint _13602 = _13601 + _13528;
            precise float _1482 = _2906 - asfloat(loop_bab.Load(min(((_13575 < _13528) ? _13574 : _13575), 2147483584u)));
            precise float _1483 = _2894 - asfloat(loop_bab.Load(min(((_13584 < _13528) ? _13583 : _13584), 2147483584u)));
            precise float _1484 = _2905 - asfloat(loop_bab.Load(min(((_13566 < _13528) ? _13502 : _13566), 2147483584u)));
            uint _13611 = _13502 + 64u;
            precise float _1485 = (-0.0f) - _1482;
            uint _13613 = _13611 + _13528;
            uint _13621 = _13611 + 4u;
            uint _13622 = _13621 + _13528;
            uint _13630 = _13611 + 8u;
            uint _13631 = _13630 + _13528;
            precise float _1486 = _13545 * _1483;
            precise float _1487 = _13600 * _1484;
            uint _13647 = _13502 + 80u;
            uint _13648 = _13502 + 96u;
            float4 _13656 = heap_tex2d(min(min(((loop_bab.Load(min(((_13557 < _13528) ? _13556 : _13557), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).SampleLevel(loop_sampler, float2(_1487, mad(_1485, asfloat(loop_bab.Load(min(((_13602 < _13528) ? _13601 : _13602), 2147483584u))), 1.0f)), _1486);
            uint _13660 = _13647 + _13528;
            float _13667 = asfloat(loop_bab.Load(min(((_13660 < _13528) ? _13647 : _13660), 2147483584u)));
            uint _13668 = _13647 + 4u;
            uint _13669 = _13668 + _13528;
            float _13676 = asfloat(loop_bab.Load(min(((_13669 < _13528) ? _13668 : _13669), 2147483584u)));
            uint _13677 = _13647 + 8u;
            uint _13678 = _13677 + _13528;
            float _13685 = asfloat(loop_bab.Load(min(((_13678 < _13528) ? _13677 : _13678), 2147483584u)));
            uint _13686 = _13502 + 112u;
            uint _13687 = _13686 + _13528;
            uint _13695 = _13686 + 4u;
            uint _13696 = _13695 + _13528;
            uint _13704 = _13686 + 8u;
            uint _13705 = _13704 + _13528;
            uint _13713 = _13648 + _13528;
            uint _13721 = _13648 + 4u;
            uint _13722 = _13721 + _13528;
            uint _13730 = _13648 + 8u;
            uint _13731 = _13730 + _13528;
            uint _13739 = _13502 + 36u;
            uint _13740 = _13502 + 52u;
            _13741 = _13555 != 1u;
            uint _13742 = _13740 + _13528;
            _13749 = asfloat(loop_bab.Load(min(((_13742 < _13528) ? _13740 : _13742), 2147483584u)));
            uint _13750 = _13740 + 4u;
            uint _13751 = _13750 + _13528;
            _13758 = asfloat(loop_bab.Load(min(((_13751 < _13528) ? _13750 : _13751), 2147483584u)));
            uint _13759 = _13740 + 8u;
            uint _13760 = _13759 + _13528;
            _13767 = asfloat(loop_bab.Load(min(((_13760 < _13528) ? _13759 : _13760), 2147483584u)));
            uint _13768 = _13739 + _13528;
            _13775 = asfloat(loop_bab.Load(min(((_13768 < _13528) ? _13739 : _13768), 2147483584u)));
            uint _13776 = _13739 + 4u;
            uint _13777 = _13776 + _13528;
            _13784 = asfloat(loop_bab.Load(min(((_13777 < _13528) ? _13776 : _13777), 2147483584u)));
            uint _13785 = _13739 + 8u;
            uint _13786 = _13785 + _13528;
            _13793 = asfloat(loop_bab.Load(min(((_13786 < _13528) ? _13785 : _13786), 2147483584u)));
            uint _13794 = _13739 + 12u;
            uint _13795 = _13794 + _13528;
            _13802 = asfloat(loop_bab.Load(min(((_13795 < _13528) ? _13794 : _13795), 2147483584u)));
            precise float _1488 = _13656.z - asfloat(loop_bab.Load(min(((_13631 < _13528) ? _13630 : _13631), 2147483584u)));
            precise float _1489 = _13656.x - asfloat(loop_bab.Load(min(((_13613 < _13528) ? _13611 : _13613), 2147483584u)));
            precise float _1490 = _13656.y - asfloat(loop_bab.Load(min(((_13622 < _13528) ? _13621 : _13622), 2147483584u)));
            precise float _1491 = _1488 * _13685;
            precise float _1492 = _1489 * _13667;
            precise float _1493 = _1490 * _13676;
            _13818 = mad(clamp(_1491, 0.0f, 1.0f), asfloat(loop_bab.Load(min(((_13705 < _13528) ? _13704 : _13705), 2147483584u))), asfloat(loop_bab.Load(min(((_13731 < _13528) ? _13730 : _13731), 2147483584u))));
            _13819 = asuint(_13818);
            _13820 = mad(clamp(_1492, 0.0f, 1.0f), asfloat(loop_bab.Load(min(((_13687 < _13528) ? _13686 : _13687), 2147483584u))), asfloat(loop_bab.Load(min(((_13713 < _13528) ? _13648 : _13713), 2147483584u))));
            _13821 = asuint(_13820);
            _13822 = mad(clamp(_1493, 0.0f, 1.0f), asfloat(loop_bab.Load(min(((_13696 < _13528) ? _13695 : _13696), 2147483584u))), asfloat(loop_bab.Load(min(((_13722 < _13528) ? _13721 : _13722), 2147483584u))));
            _13823 = asuint(_13822);
            if (_13741)
            {
                uint _13868;
                uint _13869;
                uint _13870;
                if (_13555 != 2u)
                {
                    _13868 = _13823;
                    _13869 = _13821;
                    _13870 = _13819;
                }
                else
                {
                    precise float _1497 = _13822 * _13822;
                    float _13849 = mad(_13818, _13818, mad(_13820, _13820, _1497));
                    float _13854 = asfloat((9.9999997473787516355514526367188e-05f < _13849) ? asuint(rsqrt(_13849)) : 0u);
                    precise float _1498 = _13854 * _13820;
                    bool _13855 = _13854 == 0.0f;
                    precise float _1499 = _13854 * _13822;
                    precise float _1500 = _13854 * _13818;
                    _13868 = asuint(_1499);
                    _13869 = asuint(_1498);
                    _13870 = asuint(_1500);
                }
                _13871 = _13868;
                _13872 = _13869;
                _13873 = _13870;
            }
            else
            {
                precise float _1494 = _13822 * _13822;
                float _13829 = mad(_13820, _13820, _1494);
                float _13834 = asfloat((9.9999997473787516355514526367188e-05f < _13829) ? asuint(rsqrt(_13829)) : 0u);
                precise float _1495 = _13834 * _13820;
                bool _13835 = _13834 == 0.0f;
                precise float _1496 = _13834 * _13822;
                _13871 = asuint(_1496);
                _13872 = asuint(_1495);
                _13873 = _13819;
            }
            precise float _1501 = _1480 - _13758;
            precise float _1502 = _13802 + _1481;
            float _13874 = asfloat(_13873);
            precise float _1503 = _13793 * _13874;
            float _13878 = _1503;
            uint _13495 = _13494 + 1u;
            precise float _1504 = _1501 * _13767;
            float _13883 = clamp(_1504, 0.0f, 1.0f);
            uint _13884 = asuint(_13883);
            precise float _1505 = _1502 * _13749;
            float _13889 = clamp(_1505, 0.0f, 1.0f);
            uint _13890 = asuint(_13889);
            precise float _1506 = _13775 * _13889;
            precise float _1507 = _13784 * _13883;
            precise float _1508 = 1.0f - ((((_13884 | _13890) & 2147483647u) == 0u) ? asfloat(_13884 & _13890) : max(_13883, _13889));
            float _13913 = asfloat((1.0f > _13883) ? 1065353216u : 0u);
            precise float _1509 = _13536 * _13913;
            float _13917 = _1509;
            precise float _1510 = _13878 * _1508;
            float _13922 = asfloat((0.0f < _13883) ? asuint(_1507) : asuint(_1506));
            float _13923 = asfloat(_13872);
            precise float _1511 = _13922 * _13923;
            bool _13924 = _13922 == 0.0f;
            float _13928 = asfloat(_13871);
            precise float _1512 = _13922 * _13928;
            _13497 = asuint(mad(_1510, _13917, asfloat(_13496)));
            _13501 = asuint(mad(_1511, _13917, asfloat(_13500)));
            _13499 = asuint(mad(_1512, _13917, asfloat(_13498)));
            uint _13492 = _13491 + 1u;
            if ((_13495 == _13287) || (_13492 >= 128u))
            {
                break;
            }
            else
            {
                _13491 = _13492;
                _13494 = _13495;
                _13496 = _13497;
                _13498 = _13499;
                _13500 = _13501;
                continue;
            }
        }
        _13941 = _13497;
        _13942 = _13499;
        _13943 = _13501;
    }
    precise float _1513 = asfloat(_13942) + (_1469);
    precise float _1514 = asfloat(_13943) + (_1450);
    precise float _1515 = asfloat(_13941) + (_1465);
    precise float _1516 = _13483 * _1513;
    precise float _1517 = (-0.0f) - mad(_13486, _1515, mad(_13480, _1514, _1516));
    float _13953 = mad(_13483, _1517, _1513);
    float _13954 = mad(_13480, _1517, _1514);
    float _13955 = mad(_13486, _1517, _1515);
    precise float _1518 = _13953 * _13953;
    float _13957 = mad(_13955, _13955, mad(_13954, _13954, _1518));
    bool _13958 = 0.001000000047497451305389404296875f < _13957;
    precise float _1519 = _1514 * _1514;
    float _13961 = _13958 ? rsqrt(_13957) : 0.0f;
    precise float _1520 = _13961 * _13954;
    bool _13966 = _13961 == 0.0f;
    float _13970 = _13958 ? (_1520) : _13954;
    precise float _1521 = _13961 * _13953;
    float _13974 = _13958 ? (_1521) : _1515;
    float _13976 = _13958 ? sqrt(_13958 ? mad(_1515, _1515, _13958 ? mad(_1513, _1513, _13958 ? _1519 : 0.0f) : 0.0f) : 0.0f) : 0.0f;
    precise float _1522 = _13970 * _13976;
    bool _13978 = _13976 == 0.0f;
    precise float _1523 = _13974 * _13976;
    precise float _1524 = 4.0f * _13456;
    bool _13986 = _13456 == 0.0f;
    float _13987 = _1524;
    precise float _1525 = _13473 - _2894;
    precise float _1526 = (_13958 ? (_1522) : 0.0f) - _1514;
    precise float _1527 = (_13958 ? (_1523) : 0.0f) - _1513;
    precise float _1528 = 0.25f * _13153;
    float _13990 = _1528;
    float _13991 = floor(_13987);
    float _1529 = rcp((_1472));
    precise float _1530 = 0.25f * _13991;
    float _13999 = _1530;
    uint _14000 = asuint(_13999);
    float _14007 = (((1036831949u | _14000) & 2147483647u) == 0u) ? asfloat(1036831949u & _14000) : max(0.100000001490116119384765625f, _13999);
    uint _14008 = 224u + _13097;
    uint _14016 = 228u + _13097;
    float _14023 = asfloat(heap_bab(_13086).Load(min(((_14016 < _13097) ? 228u : _14016), 2147483584u)));
    uint _14024 = 232u + _13097;
    float _14031 = asfloat(heap_bab(_13086).Load(min(((_14024 < _13097) ? 232u : _14024), 2147483584u)));
    uint _14032 = 1868u + _12690;
    float _14039 = asfloat(heap_bab(_12679).Load(min(((_14032 < _12690) ? 1868u : _14032), 2147483584u)));
    uint _14040 = 1872u + _12690;
    uint _14048 = 1876u + _12690;
    uint _14056 = 1880u + _12690;
    float _14063 = asfloat(heap_bab(_12679).Load(min(((_14056 < _12690) ? 1880u : _14056), 2147483584u)));
    uint _14064 = 1884u + _12690;
    uint _14072 = 1888u + _12690;
    uint _14080 = 1892u + _12690;
    float _14087 = asfloat(heap_bab(_12679).Load(min(((_14080 < _12690) ? 1892u : _14080), 2147483584u)));
    uint _14088 = 1896u + _12690;
    precise float _1531 = _13990 * _14007;
    float _14099 = _1531;
    precise float _1532 = asfloat(heap_bab(_13086).Load(min(((_14008 < _13097) ? 224u : _14008), 2147483584u))) + _1525;
    precise float _1533 = asfloat(heap_bab(_12679).Load(min(((_14040 < _12690) ? 1872u : _14040), 2147483584u))) - _14039;
    precise float _1534 = _1532 * _14023;
    float _14104 = clamp(_1534, 0.0f, 1.0f);
    float _14105 = mad(_1533, clamp(((asuint(_13987) & 2147483647u) == 0u) ? _13987 : max(_13987, _13987), 0.0f, 1.0f), _14039);
    precise float _1535 = _14031 * _14104;
    float _14109 = _1535;
    precise float _1536 = asfloat(heap_bab(_12679).Load(min(((_14048 < _12690) ? 1876u : _14048), 2147483584u))) + _14105;
    float _14112 = mad(_14099, mad(_14109, _1527, _1513), _2906);
    float _14113 = mad(_14099, mad(_14109, _1526, _1514), _2905);
    precise float _1537 = _14113 * _1529;
    bool _14115 = _1529 == 0.0f;
    precise float _1538 = _14112 * _1529;
    uint _14131 = min(tbl_15, NULL_SLOT);
    uint _14134 = min(66u, 2047u);
    float4 _14139 = heap_tex2d(_14131).SampleLevel(heap_sampler(_14134), float2(_1537, _1538), 0.0f);
    float _14142 = _14139.z;
    float _14143 = asfloat(((-0.0f) >= _9407) ? 1065353216u : 3212836864u);
    float _1539 = _14143 - _9407;
    float _1540 = _1404 * _14143;
    bool _14144 = _1404 == 0.0f;
    bool _14145 = _14143 == 0.0f;
    float _14147 = _1540;
    float _1541 = rcp(_1539);
    float _1542 = _1404 * _14147;
    float _1543 = _1400 * _1541;
    float _14153 = _1543;
    float _1544 = _1404 * _14153;
    float _14157 = _1544;
    float _1545 = _14157 * _14143;
    float _1546 = (-0.0f) - _14143;
    float _14162 = mad(_14139.x, 2.0f, -1.0f);
    float _14163 = mad(_14139.y, 2.0f, -1.0f);
    precise float _1547 = _1536 * _14142;
    bool _14165 = _14142 == 0.0f;
    precise float _1548 = _14105 * _14142;
    float _14172 = clamp(_1548, 0.0f, 1.0f);
    float _1549 = _14087 * _14162;
    bool _14173 = _14087 == 0.0f;
    float _14176 = _1549;
    float _1550 = _14087 * _14163;
    float _14179 = _1550;
    float _14183 = mad(mad(_14153, _1400, _1546), _14179, mad(_1545, _14176, _1400));
    precise float _1551 = clamp(_1547, 0.0f, 1.0f) - _14172;
    float _14184 = mad(_14179, _14157, mad(_14176, mad(_1542, _1541, -1.0f), _1404));
    float _14185 = mad(_1400, _14179, mad(_14176, _14147, _1409));
    float _1552 = _14183 * _14183;
    float _1553 = rcp(_1551);
    uint _14186 = asuint(_1553);
    uint _14191 = (_14186 >> 23u) & 255u;
    bool _14195 = _14191 == 255u;
    bool _14196 = (_14186 & 8388607u) == 0u;
    uint _14201 = _14195 ? 9u : ((_14191 == 0u) ? (_14196 ? 6u : 7u) : 8u);
    float _14212 = rsqrt(mad(_14185, _14185, mad(_14184, _14184, _1552)));
    precise float _1554 = _12980 - _14172;
    float _1555 = _13061 - _12714;
    float _14214 = asfloat((((516u >> (((!_14196) && _14195) ? uint((_14186 & 4194304u) != 0u) : (((_14186 >> 31u) != 0u) ? (11u - _14201) : _14201))) & 1u) != 0u) ? (2147483647u & _14186) : _14186);
    precise float _1556 = _14214 * _1554;
    float _14219 = clamp(_1556, 0.0f, 1.0f);
    float _1557 = (-0.0f) - _13469;
    float _1558 = (-0.0f) - _13476;
    float _1559 = (-0.0f) - _13472;
    float _1560 = rcp(asfloat(heap_bab(_12679).Load(min(((_14072 < _12690) ? 1888u : _14072), 2147483584u))));
    uint _14223 = asuint(_1560);
    float _14224 = mad(mad(_14183, _14212, _1557), _14219, _13469);
    float _14225 = mad(mad(_14184, _14212, _1558), _14219, _13476);
    float _14226 = mad(mad(_14185, _14212, _1559), _14219, _13472);
    float _1561 = _14224 * _14224;
    uint _14229 = (_14223 >> 23u) & 255u;
    bool _14233 = _14229 == 255u;
    bool _14234 = (_14223 & 8388607u) == 0u;
    uint _14239 = _14233 ? 9u : ((_14229 == 0u) ? (_14234 ? 6u : 7u) : 8u);
    float _14253 = asfloat((((516u >> (((!_14234) && _14233) ? uint((_14223 & 4194304u) != 0u) : (((_14223 >> 31u) != 0u) ? (11u - _14239) : _14239))) & 1u) != 0u) ? (2147483647u & _14223) : _14223);
    float _1562 = _14253 * _13456;
    float _14257 = clamp(_1562, 0.0f, 1.0f);
    float _14258 = rsqrt(mad(_14226, _14226, mad(_14225, _14225, _1561)));
    float _1563 = _14257 * _13405;
    bool _14260 = _13405 == 0.0f;
    float _14262 = _1563;
    float _14265 = mad(_14262, mad(_14224, _14258, _1557), _13469);
    float _14268 = mad(_14262, mad(_14225, _14258, _1558), _13476);
    float _1564 = asfloat(heap_bab(_12679).Load(min(((_14064 < _12690) ? 1884u : _14064), 2147483584u))) - _14063;
    float _1565 = _14265 * _14265;
    float _14269 = mad(_14262, mad(_14226, _14258, _1559), _13472);
    float _1566 = (-0.25f) + _13456;
    float _1567 = 1.33333337306976318359375f * _1566;
    float _14275 = mad(_1564, clamp(_1567, 0.0f, 1.0f), _14063);
    float _1568 = _12854 * _1555;
    float _14279 = clamp(_1568, 0.0f, 1.0f);
    float _14280 = rsqrt(mad(_14269, _14269, mad(_14268, _14268, _1565)));
    float _1569 = _14275 * _14219;
    bool _14282 = _14219 == 0.0f;
    float _1570 = _14268 * _14280;
    bool _14286 = _14280 == 0.0f;
    float _14288 = _1570;
    uint _14289 = asuint(_14288);
    float _1571 = _14265 * _14280;
    float _14292 = _1571;
    uint _14293 = asuint(_14292);
    float _1572 = _14269 * _14280;
    float _14296 = _1572;
    uint _14297 = asuint(_14296);
    uint _14302;
    uint _14303;
    if (_12849)
    {
        _14302 = _12863;
        _14303 = _12868;  // asuint(rcp(_1385)), computed at _1386 under the same _12849 gate
    }
    else
    {
        _14302 = asuint(_14265);
        _14303 = _12863;
    }
    float _1574 = _12738 - _14279;
    float _14304 = asfloat(_14303);
    float _1575 = _1574 * _14304;
    float _14308 = _1575;
    bool _14309 = _12738 > _14279;
    float _1576 = _14308 + _14279;
    float _14310 = asfloat(_14302);
    float _1577 = _12738 * _14279;
    float _14315 = _14309 ? (_1577) : _1574;
    float _1578 = rcp((_14309 ? _1576 : _14310));
    float _14316 = _14309 ? _1578 : _14304;
    float _1579 = _14315 * _14316;
    float _14321 = _14309 ? (_1579) : _14310;
    bool _14322 = !_14309;
    float _1580 = 1.00000095367431640625f - _14279;
    float _1581 = (_14322 ? _1580 : _14315) - _14308;
    float _1582 = (-1.0f) + _14279;
    float _14325 = _14322 ? _1582 : _14308;
    float _14326 = _14322 ? _1396 : _14315;
    float _1583 = rcp((_14322 ? _1581 : _14321));
    float _1584 = _14326 * _14325;
    float _14334 = _14322 ? mad(_14322 ? (_1584) : _14315, _14322 ? _1583 : _14279, 1.0f) : _14321;
    float _1585 = _1400 * _14292;
    float _14339 = mad(_14142, 2.0f, -1.0f);
    precise float _1586 = _13072 + _13072;
    float _14340 = clamp(_1586, 0.0f, 1.0f);
    precise float _1587 = (-0.0f) - _13456;
    precise float _1588 = 10.0f * _1587;
    precise float _1589 = (_1588) + 1.0f;
    float _14348 = clamp(_1589, 0.0f, 1.0f);
    precise float _1590 = _14339 * _13405;
    float _14352 = _1590;
    float _1591 = _1414 + (_1569);
    float _14353 = mad(_1399, clamp(((asuint(_14334) & 2147483647u) == 0u) ? _14334 : max(_14334, _14334), 0.0f, 1.0f), _12698);
    float _14354 = mad(_1409, _14296, mad(_1404, _14288, _1585));
    uint _14355 = asuint(_14354);
    precise float _1592 = _14352 * _14219;
    float _14358 = _1592;
    float _1593 = _14353 * _1591;
    float _14371 = clamp(mad(asfloat(heap_bab(_12679).Load(min(((_14088 < _12690) ? 1896u : _14088), 2147483584u))), _14358, _12980), 0.0f, 1.0f);
    uint _14372 = asuint(_14371);
    uint _14375 = 1912u + _12690;
    uint _14383 = 1916u + _12690;
    uint _14391 = 1920u + _12690;
    float _14398 = asfloat(heap_bab(_12679).Load(min(((_14391 < _12690) ? 1920u : _14391), 2147483584u)));
    uint _14399 = 1924u + _12690;
    float _14406 = asfloat(heap_bab(_12679).Load(min(((_14399 < _12690) ? 1924u : _14399), 2147483584u)));
    float _1594 = rcp(((((1043451567u | _14355) & 2147483647u) == 0u) ? asfloat(1043451567u & _14355) : max(0.17363999783992767333984375f, _14354)));
    float _14408 = clamp(mad(asfloat(heap_bab(_12679).Load(min(((_14375 < _12690) ? 1912u : _14375), 2147483584u))), _13061, asfloat(heap_bab(_12679).Load(min(((_14383 < _12690) ? 1916u : _14383), 2147483584u)))), 0.0f, 1.0f);
    bool _14409 = 0.0f < _14371;
    precise float _1595 = _14408 * _14340;
    float _14413 = _1595;
    precise float _1596 = _14413 * _14348;
    float _14417 = _1596;
    float _1597 = (-0.0f) - _12986;
    precise float _1598 = _14398 * _14417;
    float _14422 = _1598;
    float _14423 = mad(mad(_1593, _1594, _1597), _13405, _12986);
    uint _14424 = asuint(_14423);
    bool _14425 = 0.0f < _14422;
    uint _14752;
    uint _14753;
    uint _14754;
    uint _14755;
    uint _14756;
    if (_14425 ? (!_14409) : true)
    {
        _14752 = _14424;
        _14753 = _14372;
        _14754 = _14297;
        _14755 = _14293;
        _14756 = _14289;
    }
    else
    {
        uint _14438 = (12616645u * ((asuint(_2917) << 8u) >> 8u)) + 1013904223u;
        uint _14442 = (12616645u * ((asuint(_2921) << 8u) >> 8u)) + 1013904223u;
        uint _14443 = 1520u + _12690;
        uint _14454 = 1013904223u + ((ld_14 & 16777215u) * 12616645u);
        uint _14460 = (((_14438 << 8u) >> 8u) * ((_14454 << 8u) >> 8u)) + ((12616645u * ((asuint(_2940) << 8u) >> 8u)) + 1013904223u);
        uint _14462 = (_14460 << 8u) >> 8u;
        uint _14466 = (_14462 * ((_14442 << 8u) >> 8u)) + _14438;
        uint _14469 = (_14466 << 8u) >> 8u;
        uint _14477 = (_14469 * ((((_14462 * _14469) + _14442) << 8u) >> 8u)) + _14454;
        uint _14489 = uint(int(mad(6.0f, _13072, 2.0f)));
        float _14490 = float(16777215u & ((((((_14466 >> 12u) ^ _14466) << 8u) >> 8u) * ((((_14477 >> 12u) ^ _14477) << 8u) >> 8u)) + ((_14460 >> 12u) ^ _14460)));
        precise float _1599 = 5.9604644775390625e-08f * _14490;
        float _14492 = _1599;
        precise float _1600 = _14406 * _13072;
        float _14496 = _1600;
        uint _14605;
        uint _14606;
        uint _14607;
        uint _14608;
        if (int(0u) < int(_14489))
        {
            uint _14503 = asuint(_1409);
            float _1601 = rcp(float(int(_14489)));
            float _1602 = rcp(((((981668463u | _14503) & 2147483647u) == 0u) ? asfloat(981668463u & _14503) : max(0.001000000047497451305389404296875f, _1409)));
            uint _14590;
            int _14594;
            uint _14595;
            uint _14511 = 0u;
            uint _14514 = _14489;
            uint _14515;
            uint _14521;
            uint _14531;
            uint _14533;
            uint _14583;
            bool _14584;
            for (;;)
            {
                _14515 = 4294967295u + _14514;
                precise float _1603 = float(int(_14515)) + _14492;
                precise float _1604 = _1603 * _1601;
                float _14520 = _1604;
                _14521 = asuint(_14520);
                precise float _1605 = _14520 * _14496;
                float _14525 = _1605;
                precise float _1606 = _14520 * _14520;
                precise float _1607 = _14525 * _1602;
                float _14529 = _1607;
                precise float _1608 = _1606 * _1606;
                float _14530 = mad(_14529, _1404, _2940);
                _14531 = asuint(_14530);
                float _14532 = mad(_14529, _1400, _2917);
                _14533 = asuint(_14532);
                precise float _1609 = 0.039999999105930328369140625f * _1608;
                float _14535 = _1609;
                precise float _1610 = _14530 - _2725;
                precise float _1611 = _14532 - _2726;
                precise float _1612 = 0.5f * _1610;
                precise float _1613 = 0.5f * _1611;
                float4 _14542 = heap_tex2d(_14131).SampleLevel(heap_sampler(_14134), float2(_1612, _1613), 0.0f);
                precise float _1614 = (-0.5f) + _14542.x;
                precise float _1615 = (-0.5f) + _14542.y;
                precise float _1616 = mad(_14535, _1614, _1610) * 2.0f;
                precise float _1617 = mad(_14535, _1615, _1611) * 2.0f;
                float _1618 = rcp(mad(_1608, -0.5f, 1.0f));
                uint _14548 = asuint(_1618);
                uint _14554 = (_14548 >> 23u) & 255u;
                bool _14558 = _14554 == 255u;
                bool _14559 = (_14548 & 8388607u) == 0u;
                uint _14564 = _14558 ? 9u : ((_14554 == 0u) ? (_14559 ? 6u : 7u) : 8u);
                float _14576 = mad(-0.5f, _1608, heap_tex2d(_14131).SampleLevel(heap_sampler(_14134), float2(_1616, _1617), 0.0f).z);
                float _14577 = asfloat((((516u >> (((!_14559) && _14558) ? uint((_14548 & 4194304u) != 0u) : (((_14548 >> 31u) != 0u) ? (11u - _14564) : _14564))) & 1u) != 0u) ? (2147483647u & _14548) : _14548);
                precise float _1619 = _14577 * _14576;
                float _14582 = clamp(_1619, 0.0f, 1.0f);
                _14583 = asuint(_14582);
                _14584 = 0.5f < _14582;
                if (_14584)
                {
                    _14594 = 0;
                    _14595 = _1986;
                    break;
                }
                bool _14589 = int(2u) > int(_14514);
                _14590 = _14589 ? 3212836864u : _14521;
                if (_14589)
                {
                    _14594 = 1;
                    _14595 = _14590;
                    break;
                }
                else
                {
                    uint _14512 = _14511 + 1u;
                    if (_14512 < 128u)
                    {
                        _14511 = _14512;
                        _14514 = _14515;
                        continue;
                    }
                    else
                    {
                        _14594 = 2;
                        _14595 = _14590;
                        break;
                    }
                }
            }
            uint _14601;
            uint _14602;
            uint _14603;
            uint _14604;
            switch (_14594)
            {
                case 0:
                {
                    _14601 = _14521;
                    _14602 = _14583;
                    _14603 = _14533;
                    _14604 = _14531;
                    break;
                }
                case 1:
                {
                    _14601 = _14595;
                    _14602 = _14583;
                    _14603 = _14533;
                    _14604 = _14531;
                    break;
                }
                case 2:
                {
                    discard;
                    return;
                }
                default:
                {
                    _14601 = _1986;
                    _14602 = _1986;
                    _14603 = _1986;
                    _14604 = _1986;
                    break;
                }
            }
            _14605 = _14601;
            _14606 = _14602;
            _14607 = _14603;
            _14608 = _14604;
        }
        else
        {
            _14605 = 3212836864u;
            _14606 = 0u;
            _14607 = 0u;
            _14608 = 0u;
        }
        float _14609 = asfloat(_14605);
        uint _14746;
        uint _14747;
        uint _14748;
        uint _14749;
        uint _14750;
        if (0.0f <= _14609)
        {
            float _14614 = asfloat(_14607);
            float _1620 = 0.0005000000237487256526947021484375f + _14614;
            float _1621 = _14614 - _2726;
            float _1622 = _14609 * _14609;
            float _1623 = _14496 * _14422;
            bool _14616 = _14422 == 0.0f;
            float _14618 = _1623;
            float _1624 = _1620 - _2726;
            float _14619 = asfloat(_14608);
            float _1625 = 0.0005000000237487256526947021484375f + _14619;
            float _1626 = _14619 - _2725;
            float _1627 = 0.5f * _1621;
            float _1628 = _1622 * _1622;
            float _1629 = 0.5f * _1624;
            float _1630 = _1625 - _2725;
            float _1631 = 0.5f * _1626;
            float _1632 = _14618 * _14609;
            float _1633 = 0.100000001490116119384765625f - _14371;
            float _1634 = 0.5f * _1630;
            uint _14632 = 1928u + _12690;
            float _14639 = asfloat(heap_bab(_12679).Load(min(((_14632 < _12690) ? 1928u : _14632), 2147483584u)));
            float4 _14642 = heap_tex2d(_14131).SampleLevel(heap_sampler(_14134), float2(_1631, _1629), 0.0f);
            float4 _14648 = heap_tex2d(_14131).SampleLevel(heap_sampler(_14134), float2(_1634, _1627), 0.0f);
            float _1635 = 0.039999999105930328369140625f * _1628;
            float _14652 = _1635;
            float _1636 = (-0.5f) + _14642.x;
            float _1637 = (-0.5f) + _14642.y;
            float _1638 = (-0.5f) + _14648.x;
            float _1639 = mad(_14652, _1636, _1626) * 2.0f;
            float _1640 = mad(_14652, _1637, _1624) * 2.0f;
            float _1641 = (-0.5f) + _14648.y;
            float _1642 = mad(_14652, _1638, _1630) * 2.0f;
            float _1643 = mad(_14652, _1641, _1621) * 2.0f;
            float _1644 = rcp(mad(_1628, -0.5f, 1.0f));
            uint _14664 = asuint(_1644);
            uint _14667 = (_14664 >> 23u) & 255u;
            bool _14671 = _14667 == 255u;
            bool _14672 = (_14664 & 8388607u) == 0u;
            uint _14677 = _14671 ? 9u : ((_14667 == 0u) ? (_14672 ? 6u : 7u) : 8u);
            float _14691 = mad(-0.5f, _1628, heap_tex2d(_14131).SampleLevel(heap_sampler(_14134), float2(_1639, _1640), 0.0f).z);
            float _14692 = asfloat(((((516u >> (((!_14672) && _14671) ? uint((_14664 & 4194304u) != 0u) : (((_14664 >> 31u) != 0u) ? (11u - _14677) : _14677))) & 1u) != 0u) && (_14425 && _14409)) ? (2147483647u & _14664) : _14664);
            float _1645 = _14692 * _14691;
            bool _14693 = _14692 == 0.0f;
            float _14698 = mad(-0.5f, _1628, heap_tex2d(_14131).SampleLevel(heap_sampler(_14134), float2(_1642, _1643), 0.0f).z);
            float _1646 = _14692 * _14698;
            float _14703 = asfloat(_14606);
            float _1647 = _14703 - clamp(_1645, 0.0f, 1.0f);
            float _1648 = _14703 - clamp(_1646, 0.0f, 1.0f);
            float _1649 = _14639 * _1647;
            bool _14704 = _14639 == 0.0f;
            float _14707 = _1649;
            float _1650 = _14639 * _1648;
            float _14710 = _1650;
            float _1651 = _14707 * _14707;
            float _1652 = _14707 * _14422;
            float _14714 = mad(_14710, _14710, _1651);
            float _1653 = _14710 * _14422;
            float _1654 = 1.0f - sqrt(_14714);
            float _1655 = _1654 * _14422;
            float _14723 = rsqrt(mad(_1654, _1654, _14714));
            float _14724 = mad(_1652, _14723, _14292);
            float _14725 = mad(_1653, _14723, _14288);
            float _14726 = mad(_1655, _14723, _14296);
            float _1656 = _14724 * _14724;
            float _1657 = (-0.0f) - _14423;
            float _14732 = rsqrt(mad(_14726, _14726, mad(_14725, _14725, _1656)));
            float _1658 = _14726 * _14732;
            bool _14734 = _14732 == 0.0f;
            float _1659 = _14724 * _14732;
            float _1660 = _14725 * _14732;
            _14746 = asuint(mad(mad(_1632, _1417, _1657), _14422, _14423));
            _14747 = asuint(mad(_14422, _1633, _14371));
            _14748 = asuint(_1658);
            _14749 = asuint(_1659);
            _14750 = asuint(_1660);
        }
        else
        {
            _14746 = _14424;
            _14747 = _14372;
            _14748 = _14297;
            _14749 = _14293;
            _14750 = _14289;
        }
        _14752 = _14746;
        _14753 = _14747;
        _14754 = _14748;
        _14755 = _14749;
        _14756 = _14750;
    }
    uint _14757 = 1932u + _12690;
    uint _14765 = 1936u + _12690;
    float _14774 = clamp(mad(_13061, asfloat(heap_bab(_12679).Load(min(((_14757 < _12690) ? 1932u : _14757), 2147483584u))), asfloat(heap_bab(_12679).Load(min(((_14765 < _12690) ? 1936u : _14765), 2147483584u)))), 0.0f, 1.0f);
    uint _14989;
    uint _14990;
    uint _14991;
    if ((0.0f < _14774) || (0.0f > _14774))
    {
        float _1661 = _2905 + _2894;
        float _1662 = _2906 + _2894;
        float _14781 = asfloat(_14754);
        uint _14783 = 1940u + _12690;
        float _14790 = asfloat(heap_bab(_12679).Load(min(((_14783 < _12690) ? 1940u : _14783), 2147483584u)));
        uint _14791 = 1944u + _12690;
        uint _14799 = 1948u + _12690;
        float _14806 = asfloat(heap_bab(_12679).Load(min(((_14799 < _12690) ? 1948u : _14799), 2147483584u)));
        uint _14807 = 1952u + _12690;
        float _14814 = asfloat(heap_bab(_12679).Load(min(((_14807 < _12690) ? 1952u : _14807), 2147483584u)));
        float _1663 = rcp(asfloat(heap_bab(_12679).Load(min(((_14791 < _12690) ? 1944u : _14791), 2147483584u))));
        float _1664 = _14790 * _13061;
        bool _14815 = _14790 == 0.0f;
        float _14817 = _1664;
        float _1665 = _14817 * _1663;
        float _1666 = 1.0f + floor(_1665);
        float _1667 = _14790 * _1666;
        float _1668 = rcp((_1667));
        float _1669 = _1661 * _1668;
        bool _14827 = _1668 == 0.0f;
        float _1670 = _1662 * _1668;
        float4 _14836 = heap_tex2d(_14131).SampleLevel(heap_sampler(_14134), float2(_1669, _1670), 0.0f);
        float _14838 = _14836.y;
        float _14839 = _14836.z;
        float _14840 = asfloat((0.0f <= _14781) ? 1065353216u : 3212836864u);
        float _1671 = _14840 + _14781;
        float _14841 = asfloat(_14756);
        float _1672 = _14840 * _14841;
        bool _14842 = _14840 == 0.0f;
        bool _14843 = _14841 == 0.0f;
        float _14845 = _1672;
        float _1673 = rcp(_1671);
        float _1674 = _14845 * _14841;
        bool _14846 = _14845 == 0.0f;
        float _14849 = asfloat(_14755);
        float _1675 = _1673 * _14849;
        float _14853 = _1675;
        float _14854 = mad(_1674, _1673, -1.0f);
        float _1676 = _14853 * _14841;
        float _14857 = _1676;
        float _1677 = (-0.0f) - _14840;
        float _14858 = mad(_14853, _14849, _1677);
        float _1678 = _1404 * _14854;
        bool _14859 = _14854 == 0.0f;
        float _1679 = _1404 * _14857;
        bool _14862 = _14857 == 0.0f;
        float _1680 = _14857 * _14840;
        float _14866 = _1680;
        float _1681 = _1404 * _14841;
        float _14872 = mad(_14849, _1409, mad(_14858, _1400, _1679));
        float _14873 = mad(_14845, _1409, mad(_14866, _1400, _1678));
        float _14874 = mad(_14781, _1409, mad(_14849, _1400, _1681));
        float _1682 = _14872 * _14872;
        float _14877 = rsqrt(mad(_14874, _14874, mad(_14873, _14873, _1682)));
        float _1683 = _14877 * _14872;
        bool _14878 = _14877 == 0.0f;
        float _14881 = _1683;
        float _1684 = _14877 * _14873;
        float _1685 = _14877 * _14874;
        float _14887 = _1685;
        float _1686 = _14839 * _14774;
        float _14892 = _1686;
        float _1687 = _14838 - trunc(_14838);
        float _1688 = _1687 - round(_1687);
        float _14895 = (_1687 == 0.0f) ? _1687 : _1688;
        float _1689 = _14895 * 6.283185482025146484375f;
        float _14897 = abs(_14895);
        float _14899 = (_14897 == 0.5f) ? 0.0f : sin(_1689);
        float _14902 = (_14897 == 0.25f) ? 0.0f : cos(_1689);
        float _1690 = _14899 * _14881;
        bool _14903 = _14899 == 0.0f;
        float _14907 = mad(_14902, _1684, _1690);
        float _1691 = _14907 * _14907;
        float _1692 = rcp(mad(_14887, _14887, _1691));
        float _1693 = _1691 * _1692;
        float _1694 = (-0.0f) - _1691;
        float _14914 = mad(mad(_1694, _1692, 1.0f), _14836.x, _1693);
        float _1695 = 1.0f - _14914;
        float _14915 = sqrt(_14914);
        float _14916 = sqrt(_1695);
        float _1696 = _14916 * _14902;
        bool _14917 = _14916 == 0.0f;
        float _14920 = _1696;
        float _1697 = _14916 * _14899;
        float _14922 = _1697;
        float _1698 = _14920 * _14866;
        bool _14923 = _14920 == 0.0f;
        float _1699 = _14920 * _14854;
        float _1700 = _14920 * _14845;
        float _1701 = (-0.0f) - _14806;
        float _1702 = rcp(_1701);
        uint _14933 = asuint(_1702);
        float _14935 = mad(_14915, _14849, mad(_14922, _14858, _1698));
        float _14936 = mad(_14915, _14841, mad(_14922, _14857, _1699));
        float _14937 = mad(_14915, _14781, mad(_14922, _14849, _1700));
        float _1703 = asfloat(_14753) - _14806;
        float _1704 = _14935 * _14935;
        uint _14941 = (_14933 >> 23u) & 255u;
        bool _14945 = _14941 == 255u;
        bool _14946 = (_14933 & 8388607u) == 0u;
        uint _14951 = _14945 ? 9u : ((_14941 == 0u) ? (_14946 ? 6u : 7u) : 8u);
        float _14965 = asfloat((((516u >> (((!_14946) && _14945) ? uint((_14933 & 4194304u) != 0u) : (((_14933 >> 31u) != 0u) ? (11u - _14951) : _14951))) & 1u) != 0u) ? (2147483647u & _14933) : _14933);
        float _1705 = _14965 * _1703;
        float _14970 = clamp(_1705, 0.0f, 1.0f);
        float _14971 = rsqrt(mad(_14937, _14937, mad(_14936, _14936, _1704)));
        float _1706 = _14892 * _14970;
        float _14975 = _1706;
        float _1707 = _14814 * _14975;
        float _14979 = _1707;
        float _1708 = (-0.0f) - _14841;
        float _1709 = (-0.0f) - _14849;
        float _1710 = (-0.0f) - _14781;
        _14989 = asuint(mad(mad(_14971, _14937, _1710), _14979, _14781));
        _14990 = asuint(mad(mad(_14971, _14935, _1709), _14979, _14849));
        _14991 = asuint(mad(mad(_14971, _14936, _1708), _14979, _14841));
    }
    else
    {
        _14989 = _14754;
        _14990 = _14755;
        _14991 = _14756;
    }
    float _1711 = 50.0f * _9181;
    bool _14992 = _9181 == 0.0f;
    float _1712 = (-0.0f) - clamp(_1711, 0.0f, 1.0f);
    float _1713 = 0.5f * _9181;
    float _14997 = asfloat(_14989);
    float _15004 = (((_9167 | _14989) & 2147483647u) == 0u) ? asfloat(_9167 & _14989) : max(_9166, _14997);
    float _15005 = mad(mad(_1712, _873, 1.0f), 0.60000002384185791015625f, 0.4000000059604644775390625f);
    uint _15014 = tbl_16;
    bool _15016 = (_15014 >> 31u) != 0u;
    uint _15019 = min((_15016 ? HEAP_VIEW_SLOT : _15014), NULL_SLOT);
    uint _15030 = _15016 ? (_15014 << 4u) : _9.Load(min((min(_15014, 2097151u) << 2u), 2147483584u));
    uint _15031 = 800u + _15030;
    float _15038 = asfloat(heap_bab(_15019).Load(min(((_15031 < _15030) ? 800u : _15031), 2147483584u)));
    uint _15039 = 384u + _15030;
    uint _15047 = 388u + _15030;
    uint _15055 = 392u + _15030;
    uint _15063 = 396u + _15030;
    uint _15071 = 400u + _15030;
    uint _15079 = 404u + _15030;
    float _15086 = asfloat(heap_bab(_15019).Load(min(((_15079 < _15030) ? 404u : _15079), 2147483584u)));
    uint _15087 = 408u + _15030;
    uint _15095 = 412u + _15030;
    uint _15105 = min((_2679 + 480u), 2147483584u) >> 2u;
    float3 _15115 = asfloat(uint3(heap_bab(_2680).Load((_15105) << 2u), heap_bab(_2680).Load((_15105 + 1u) << 2u), heap_bab(_2680).Load((_15105 + 2u) << 2u)));
    float _15116 = _15115.x;
    uint _15118 = asuint(_15115.y);
    float _15119 = _15115.z;
    float _1714 = _15038 * _2905;
    bool _15120 = _15038 == 0.0f;
    float _15123 = _1714;
    float _1715 = _15038 * _2906;
    float _15126 = _1715;
    float _1716 = _15119 * _15123;
    bool _15129 = _15119 == 0.0f;
    float _1717 = _15119 * _15126;
    float _1718 = asfloat(heap_bab(_15019).Load(min(((_15087 < _15030) ? 408u : _15087), 2147483584u))) - _15086;
    float4 _15150 = heap_tex2d(min(tbl_17, NULL_SLOT)).SampleLevel(heap_sampler(_8652), float2(mad(asfloat(heap_bab(_15019).Load(min(((_15047 < _15030) ? 388u : _15047), 2147483584u))), _2905, asfloat(heap_bab(_15019).Load(min(((_15063 < _15030) ? 396u : _15063), 2147483584u)))), mad(asfloat(heap_bab(_15019).Load(min(((_15055 < _15030) ? 392u : _15055), 2147483584u))), _2906, asfloat(heap_bab(_15019).Load(min(((_15071 < _15030) ? 400u : _15071), 2147483584u))))), 0.0f);
    float _15151 = _15150.x;
    uint _15161 = min(tbl_18, NULL_SLOT);
    precise float _1719 = asfloat(_8310) - TEXCOORD_4.w;
    float _15170 = mad(_9397, _1719, TEXCOORD_4.w);
    uint _15182;
    if (_15118 != 4785u)
    {
        _15182 = 0u;
    }
    else
    {
        float _1720 = (-0.125f) + _15170;
        float _1721 = 8.0f * _1720;
        _15182 = asuint(clamp(_1721, 0.0f, 1.0f));
    }
    float _15183 = asfloat(_15182);
    float _15184 = mad(_15183, 2.0f, -1.0f);
    float _1722 = 20.0f * _15151;
    float _15188 = clamp(_1722, 0.0f, 1.0f);
    float _1723 = 0.5f - (_1713);
    bool _15191 = (_8828 < 0.0f) || (_8828 > 0.0f);
    float _15195 = ((asuint(_15184) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _15184);
    float _1724 = _15116 * _15170;
    bool _15196 = _15116 == 0.0f;
    bool _15197 = _15170 == 0.0f;
    uint _15201 = 500u + _15030;
    uint _15210 = 504u + _15030;
    uint _15219 = 536u + _15030;
    float _15226 = asfloat(heap_bab(_15019).Load(min(((_15219 < _15030) ? 536u : _15219), 2147483584u)));
    uint _15227 = 540u + _15030;
    float _15234 = asfloat(heap_bab(_15019).Load(min(((_15227 < _15030) ? 540u : _15227), 2147483584u)));
    uint _15235 = 544u + _15030;
    uint _15243 = heap_bab(_15019).Load(min(((_15235 < _15030) ? 544u : _15235), 2147483584u));
    uint _15244 = 548u + _15030;
    uint _15252 = heap_bab(_15019).Load(min(((_15244 < _15030) ? 548u : _15244), 2147483584u));
    uint _15253 = 764u + _15030;
    float _15260 = asfloat(heap_bab(_15019).Load(min(((_15253 < _15030) ? 764u : _15253), 2147483584u)));
    uint _15261 = 768u + _15030;
    float _15268 = asfloat(heap_bab(_15019).Load(min(((_15261 < _15030) ? 768u : _15261), 2147483584u)));
    uint _15269 = 772u + _15030;
    uint _15277 = 776u + _15030;
    float _15284 = asfloat(heap_bab(_15019).Load(min(((_15277 < _15030) ? 776u : _15277), 2147483584u)));
    uint _15285 = 780u + _15030;
    float _15292 = asfloat(heap_bab(_15019).Load(min(((_15285 < _15030) ? 780u : _15285), 2147483584u)));
    uint _15293 = 784u + _15030;
    float _15300 = asfloat(heap_bab(_15019).Load(min(((_15293 < _15030) ? 784u : _15293), 2147483584u)));
    float _1725 = (-0.0f) - spvUnpackHalf2x16(heap_bab(_15019).Load(min(((_15201 < _15030) ? 500u : _15201), 2147483584u)) >> 16u).x;
    float _15304 = mad(_14997, 1.0f, _1725);
    float _1726 = 1.0f - _15234;
    float2 _15309 = spvUnpackHalf2x16(_15243 & 65535u);
    float _15310 = _15309.x;
    float2 _15313 = spvUnpackHalf2x16((_15243 >> 16u) & 65535u);
    float _15314 = _15313.x;
    float4 _15330 = heap_tex2d(min(tbl_19, NULL_SLOT)).SampleLevel(heap_sampler(_14134), float2(mad(_15226, _2905, 0.5f), mad(_15226, _2906, 0.5f)), 0.0f);
    float _15331 = _15330.x;
    float _15333 = _15330.y;
    float _1727 = rcp(_1726);
    uint _15335 = asuint(_1727);
    float _1728 = 1.0f - _15260;
    float _1729 = 1.0f - _15268;
    float _1730 = _15004 - _15260;
    float _1731 = _15004 - _15268;
    float2 _15338 = spvUnpackHalf2x16(_15252 & 65535u);
    float _15339 = _15338.x;
    float _1732 = rcp(_1729);
    uint _15341 = asuint(_1732);
    float2 _15343 = spvUnpackHalf2x16((_15252 >> 16u) & 65535u);
    float _15344 = _15343.x;
    float _1733 = 5.0f * _15304;
    float _15348 = clamp(_1733, 0.0f, 1.0f);
    uint _15351 = (_15335 >> 23u) & 255u;
    bool _15355 = _15351 == 255u;
    bool _15356 = (_15335 & 8388607u) == 0u;
    uint _15361 = _15355 ? 9u : ((_15351 == 0u) ? (_15356 ? 6u : 7u) : 8u);
    float _1734 = rcp(_1728);
    uint _15372 = asuint(_1734);
    float _1735 = _15300 * _1723;
    float _15377 = clamp(_1735, 0.0f, 1.0f);
    uint _15378 = heap_bab(_15019).Load(min(((_15210 < _15030) ? 504u : _15210), 2147483584u)) >> 16u;
    float _1736 = (-0.0f) - spvUnpackHalf2x16(_15378).x;
    float _15381 = mad(0.503921568393707275390625f, 1.0f, _1736);
    uint _15385 = (_15341 >> 23u) & 255u;
    bool _15389 = _15385 == 255u;
    bool _15390 = (_15341 & 8388607u) == 0u;
    uint _15395 = _15389 ? 9u : ((_15385 == 0u) ? (_15390 ? 6u : 7u) : 8u);
    uint _15408 = (_15372 >> 23u) & 255u;
    bool _15412 = _15408 == 255u;
    bool _15413 = (_15372 & 8388607u) == 0u;
    uint _15418 = _15412 ? 9u : ((_15408 == 0u) ? (_15413 ? 6u : 7u) : 8u);
    float _15431 = asfloat((((516u >> (((!_15390) && _15389) ? uint((_15341 & 4194304u) != 0u) : (((_15341 >> 31u) != 0u) ? (11u - _15395) : _15395))) & 1u) != 0u) ? (2147483647u & _15341) : _15341);
    float _1737 = _15431 * _1731;
    float _15436 = clamp(_1737, 0.0f, 1.0f);
    float _15440 = asfloat((((516u >> (((!_15413) && _15412) ? uint((_15372 & 4194304u) != 0u) : (((_15372 >> 31u) != 0u) ? (11u - _15418) : _15418))) & 1u) != 0u) ? (2147483647u & _15372) : _15372);
    float _1738 = _15440 * _1730;
    float _15445 = clamp(_1738, 0.0f, 1.0f);
    uint _15446 = asuint(_15445);
    float _1739 = _15377 * _15436;
    bool _15447 = _15377 == 0.0f;
    float _15450 = _1739;
    uint _15451 = asuint(_15450);
    float _15458 = (((_15446 | _15451) & 2147483647u) == 0u) ? asfloat(_15446 & _15451) : max(_15445, _15450);
    float _15459 = min(_15333, _15310);
    float _15473 = min(_15331, _15339);
    float _15486 = ((((asuint(_15331) & 2147483647u) > 2139095040u) || ((asuint(_15339) & 2147483647u) > 2139095040u)) || ((asuint(_15344) & 2147483647u) > 2139095040u)) ? min(_15473, _15344) : max(_15473, min(max(_15331, _15339), _15344));
    float _1740 = (((((asuint(_15333) & 2147483647u) > 2139095040u) || ((asuint(_15310) & 2147483647u) > 2139095040u)) || ((asuint(_15314) & 2147483647u) > 2139095040u)) ? min(_15459, _15314) : max(_15459, min(max(_15333, _15310), _15314))) - _15234;
    float _1741 = _15348 * _15486;
    float _15490 = _1741;
    float _15491 = asfloat((((516u >> (((!_15356) && _15355) ? uint((_15335 & 4194304u) != 0u) : (((_15335 >> 31u) != 0u) ? (11u - _15361) : _15361))) & 1u) != 0u) ? (2147483647u & _15335) : _15335);
    float _1742 = _15491 * _1740;
    float _15496 = clamp(_1742, 0.0f, 1.0f);
    float _1743 = _15490 * _15381;
    bool _15498 = _15381 == 0.0f;
    float _1744 = _15195 * _15496;
    float _1745 = _15496 * _15496;
    uint _15507 = _15191 ? 0u : asuint(_1743);
    float _15508 = mad(asfloat(heap_bab(_15019).Load(min(((_15039 < _15030) ? 384u : _15039), 2147483584u))), _1744, mad(asfloat(heap_bab(_15019).Load(min(((_15095 < _15030) ? 412u : _15095), 2147483584u))), mad(heap_tex2d(_15161).SampleLevel(heap_sampler(_14134), float2(_1716, _1717), 0.0f).x, 2.0f, -1.0f), mad(_1718, _15151, _15086)));
    float _1746 = (-0.0f) - _15496;
    float _1747 = _15508 * _15188;
    float _15514 = clamp(_1747, 0.0f, 1.0f);
    float _15515 = mad(mad(_1746, _15496, sqrt(_15496)), _15183, _1745);
    float _1748 = _15515 * _15514;
    float _15519 = _1748;
    float _1749 = _15519 * _15458;
    uint _15525 = _15191 ? 0u : asuint(_1749);
    uint _15612;
    uint _15613;
    if (4785u == _15118)
    {
        float _1750 = (-0.25f) + _15170;
        float _1751 = 1.33333337306976318359375f * _1750;
        float _15531 = clamp(_1751, 0.0f, 1.0f);
        float _1752 = _15116 * _15531;
        uint _15535 = asuint(_1752);
        uint _15610;
        uint _15611;
        if (0.125f >= _15170)
        {
            float _1753 = 8.0f * _15170;
            float _15541 = clamp(_1753, 0.0f, 1.0f);
            uint _15542 = asuint(_15541);
            float _1754 = (-1.0f) + _15541;
            uint _15543 = 860u + _15030;
            uint _15551 = heap_bab(_15019).Load(min(((_15543 < _15030) ? 860u : _15543), 2147483584u));
            float2 _15553 = spvUnpackHalf2x16(_15551 >> 16u);
            float _15554 = _15553.x;
            float _15559 = mad(_1754, 1.0f, spvUnpackHalf2x16(_15551).x);
            float _1755 = rcp(spvUnpackHalf2x16(_15551 & 65535u).x);
            uint _15567 = asuint(_1755);
            uint _15570 = (_15567 >> 23u) & 255u;
            bool _15574 = _15570 == 255u;
            bool _15575 = (_15567 & 8388607u) == 0u;
            uint _15580 = _15574 ? 9u : ((_15570 == 0u) ? (_15575 ? 6u : 7u) : 8u);
            float _15592 = asfloat((((516u >> (((!_15575) && _15574) ? uint((_15567 & 4194304u) != 0u) : (((_15567 >> 31u) != 0u) ? (11u - _15580) : _15580))) & 1u) != 0u) ? (2147483647u & _15567) : _15567);
            float _1756 = _15592 * _15559;
            float _15599 = clamp(mad(heap_tex2d(_15161).SampleLevel(heap_sampler(_14134), float2(mad(_15554, _2905, 0.0f), mad(_15554, _2906, 0.0f)), 0.0f).x, clamp(_1756, 0.0f, 1.0f), _15541), 0.0f, 1.0f);
            uint _15600 = asuint(_15599);
            _15610 = asuint((((_15542 | _15600) & 2147483647u) == 0u) ? asfloat(_15542 & _15600) : max(_15541, _15599));
            _15611 = _15535;
        }
        else
        {
            _15610 = 1065353216u;
            _15611 = _15535;
        }
        _15612 = _15610;
        _15613 = _15611;
    }
    else
    {
        _15612 = 1065353216u;
        _15613 = asuint(_1724);
    }
    float _1757 = 1.0f - _15292;
    float _1758 = _9166 - _15292;
    float _1759 = rcp(_1757);
    uint _15616 = asuint(_1759);
    float _1760 = asfloat(heap_bab(_15019).Load(min(((_15269 < _15030) ? 772u : _15269), 2147483584u))) + clamp(mad(_9166, 64.0f, -63.0f), 0.0f, 1.0f);
    float _15617 = asfloat(_14990);
    float _1761 = _9100 - _15617;
    float _15618 = asfloat(_14991);
    float _1762 = _9169 - _15618;
    float _1763 = _1760 * _15284;
    float _15623 = clamp(_1763, 0.0f, 1.0f);
    uint _15624 = asuint(_15623);
    float _1764 = _9166 - _14997;
    uint _15627 = (_15616 >> 23u) & 255u;
    bool _15631 = _15627 == 255u;
    bool _15632 = (_15616 & 8388607u) == 0u;
    uint _15637 = _15631 ? 9u : ((_15627 == 0u) ? (_15632 ? 6u : 7u) : 8u);
    uint _15648 = 836u + _15030;
    uint _15656 = 840u + _15030;
    uint _15664 = 852u + _15030;
    uint _15672 = heap_bab(_15019).Load(min(((_15664 < _15030) ? 852u : _15664), 2147483584u));
    uint _15673 = 856u + _15030;
    uint _15681 = heap_bab(_15019).Load(min(((_15673 < _15030) ? 856u : _15673), 2147483584u));
    uint _15682 = 824u + _15030;
    float _15689 = asfloat(heap_bab(_15019).Load(min(((_15682 < _15030) ? 824u : _15682), 2147483584u)));
    uint _15690 = 828u + _15030;
    uint _15698 = 832u + _15030;
    uint _15707 = 352u + _15030;
    float _15714 = asfloat(heap_bab(_15019).Load(min(((_15707 < _15030) ? 352u : _15707), 2147483584u)));
    uint _15715 = asuint(_15714);
    uint _15716 = 12u + _8823;
    uint _15724 = heap_bab(_8812).Load(min(((_15716 < _8823) ? 12u : _15716), 2147483584u));
    float _15725 = asfloat((((516u >> (((!_15632) && _15631) ? uint((_15616 & 4194304u) != 0u) : (((_15616 >> 31u) != 0u) ? (11u - _15637) : _15637))) & 1u) != 0u) ? (2147483647u & _15616) : _15616);
    float _1765 = _15725 * _1758;
    float _15730 = clamp(_1765, 0.0f, 1.0f);
    float _1766 = _15377 * _15730;
    float _15733 = _1766;
    uint _15734 = asuint(_15733);
    float _15741 = (((_15624 | _15734) & 2147483647u) == 0u) ? asfloat(_15624 & _15734) : max(_15623, _15733);
    float _1767 = rcp(asfloat(heap_bab(_15019).Load(min(((_15656 < _15030) ? 840u : _15656), 2147483584u))));
    float _1768 = (-0.0f) - spvUnpackHalf2x16(_15681).x;
    float _15748 = asfloat(_15613);
    float _1769 = _15748 - asfloat(heap_bab(_15019).Load(min(((_15698 < _15030) ? 832u : _15698), 2147483584u)));
    float _1770 = _15748 - asfloat(heap_bab(_15019).Load(min(((_15690 < _15030) ? 828u : _15690), 2147483584u)));
    float _1771 = rcp(asfloat(heap_bab(_15019).Load(min(((_15648 < _15030) ? 836u : _15648), 2147483584u))));
    float _1772 = rcp(mad(spvUnpackHalf2x16(_15681 >> 16u).x, 1.0f, _1768));
    uint _15749 = asuint(_1772);
    float _1773 = _1769 * _1767;
    float2 _15758 = spvUnpackHalf2x16(_15672);
    float _15759 = _15758.x;
    float _1774 = (-0.0f) - _15759;
    float _1775 = _1770 * _1771;
    float _15766 = mad(clamp(_1773, 0.0f, 1.0f), 1.0f, _1768);
    float2 _15768 = spvUnpackHalf2x16(_15672 & 65535u);
    float _15769 = _15768.x;
    uint _15770 = asuint(_15769);
    uint _15773 = (_15749 >> 23u) & 255u;
    bool _15777 = _15773 == 255u;
    bool _15778 = (_15749 & 8388607u) == 0u;
    uint _15783 = _15777 ? 9u : ((_15773 == 0u) ? (_15778 ? 6u : 7u) : 8u);
    float _15794 = mad(mad(spvUnpackHalf2x16(_15672 >> 16u).x, 1.0f, _1774), clamp(_1775, 0.0f, 1.0f), _15759);
    uint _15795 = asuint(_15794);
    float _15804 = clamp((((_15770 | _15795) & 2147483647u) == 0u) ? asfloat(_15770 & _15795) : max(_15769, _15794), 0.0f, 1.0f);
    float _15805 = asfloat((((516u >> (((!_15778) && _15777) ? uint((_15749 & 4194304u) != 0u) : (((_15749 >> 31u) != 0u) ? (11u - _15783) : _15783))) & 1u) != 0u) ? (2147483647u & _15749) : _15749);
    float _1776 = _15805 * _15766;
    float _15810 = clamp(_1776, 0.0f, 1.0f);
    float _1777 = _15381 * _15804;
    float _15813 = _1777;
    uint _15814 = asuint(_15813);
    float _1778 = _15689 * _15810;
    float _15819 = clamp(_1778, 0.0f, 1.0f);
    uint _15820 = 1520u + _12690;
    float _15836 = (((_15507 | _15814) & 2147483647u) == 0u) ? asfloat(_15507 & _15814) : max(asfloat(_15507), _15813);
    float _1779 = (-0.0f) - _15381;
    float _15838 = mad(mad(_15804, _1779, _15819), _15819, _15813);
    float _1780 = _15741 * _15838;
    float _15843 = _1780;
    uint _15844 = asuint(_15843);
    uint _15845 = QuadReadAcrossX(0u);
    float _15853 = (((_15525 | _15844) & 2147483647u) == 0u) ? asfloat(_15525 & _15844) : max(asfloat(_15525), _15843);
    float _15856 = float(_15724 & 255u);
    float _15859 = asfloat(_15612);
    uint _15861 = _15612 | asuint(_15853);
    float _15865 = ((_15861 & 2147483647u) == 0u) ? asfloat(_15861) : min(_15859, _15853);
    float _1781 = 0.0039215688593685626983642578125f * _15856;
    float _15868 = _1781;
    float _15871 = float(((ld_14 + 19u) & 63u) & 255u);
    bool _15872 = (1u & (_15724 >> 11u)) == 1u;
    float _1782 = _15836 * _15859;
    float _15878 = clamp(_1782, 0.0f, 1.0f);
    uint _15879 = asuint(_15878);
    float _1783 = _15868 * _15381;
    float _1784 = _15865 * _15005;
    float _15887 = _1784;
    uint _15888 = asuint(_15887);
    float _15889 = mad(5.588237762451171875f, _15871, gl_FragCoord.y);
    float _1785 = mad(_15865, _15005, -0.503921568393707275390625f) + spvUnpackHalf2x16(_15378 & 65535u).x;
    float _1786 = _1785 * 2.0f;
    float _15890 = clamp(_1786, 0.0f, 1.0f);
    uint _15892 = _15872 ? 0u : asuint(_1783);
    float _15893 = mad(_15890, _1761, _15617);
    float _15894 = mad(_15890, _1762, _15618);
    float _15902 = clamp((((_15879 | _15888) & 2147483647u) == 0u) ? asfloat(_15879 & _15888) : max(_15878, _15887), 0.0f, 1.0f);
    uint _15903 = asuint(_15902);
    float _15904 = mad(_15890, _1764, _14997);
    float _1787 = 0.005837149918079376220703125f * _15889;
    float _1788 = _15893 * _15893;
    uint _15907 = _15872 ? asuint(_15868) : 0u;
    float _15915 = (((_15903 | _15892) & 2147483647u) == 0u) ? asfloat(_15903 & _15892) : max(_15902, asfloat(_15892));
    float _1789 = rcp(TEXCOORD_7.w);
    uint _15918 = QuadReadAcrossY(_15845);
    float _1790 = (-0.0f) - _15915;
    float _1791 = 10.0f * _1790;
    float _1792 = (_1791) + 1.0f;
    float _15930 = frac(mad(0.067110560834407806396484375f, mad(5.588237762451171875f, _15871, gl_FragCoord.x), _1787));
    float _15932 = (_15930 >= 1.0f) ? 0.999999940395355224609375f : _15930;
    float _1793 = (-0.0f) - clamp(_1792, 0.0f, 1.0f);
    float _15935 = mad(_1793, (((_15715 | _15907) & 2147483647u) == 0u) ? asfloat(_15715 & _15907) : max(_15714, asfloat(_15907)), _15915);
    float _1794 = 52.98291778564453125f * _15932;
    float _15939 = rsqrt(mad(_15904, _15904, mad(_15894, _15894, _1788)));
    float _1795 = TEXCOORD_7.x * _1789;
    bool _15941 = _1789 == 0.0f;
    float _1796 = TEXCOORD_7.y * _1789;
    float _1797 = _2476 * 0.5f;
    float _1798 = _2484 * 0.5f;
    float _15952 = min(_15935, -1.0f);
    float _15960 = frac(_1794);
    float _15962 = (_15960 >= 1.0f) ? 0.999999940395355224609375f : _15960;
    float _1799 = _15894 * _15939;
    bool _15964 = _15939 == 0.0f;
    float _15966 = _1799;
    uint _15967 = asuint(_15966);
    float _1800 = _15893 * _15939;
    float _15970 = _1800;
    uint _15971 = asuint(_15970);
    float _1801 = _15904 * _15939;
    float _15974 = _1801;
    uint _15975 = asuint(_15974);
    uint _15996;
    bool _15997;
    if (_15845 != (-_15918))
    {
        _15996 = uint(0.0f < asfloat(_14753));
        _15997 = 0u != _13032;
    }
    else
    {
        float _1802 = asfloat(QuadReadAcrossX(_14753)) + asfloat(_14753);
        uint _15984 = QuadReadAcrossX(_13032) + _13032;
        float _1803 = _1802 + asfloat(QuadReadAcrossY(asuint(_1802)));
        _15996 = uint(0.0f < _1803);
        _15997 = _15984 != (-QuadReadAcrossY(_15984));
    }
    float _1804 = abs(_15970) + abs(_15966);
    float _1805 = _1804 + abs(_15974);
    float _1806 = rcp(_1805);
    float _1807 = ddx(_15970);
    float _1808 = ddy(_15970);
    uint _16014 = 1568u + _12690;
    float _1809 = ddx(_15966);
    float _1810 = _1807 * _1807;
    float _1811 = ddy(_15966);
    float _1812 = _1808 * _1808;
    float _1813 = ddx(_15974);
    float _1814 = ddy(_15974);
    float _1815 = (-0.0f) - _1806;
    float _1816 = _15974 * _1815;
    float _16033 = clamp(_1816, 0.0f, 1.0f);
    float _1817 = _15966 * _1806;
    bool _16036 = _1806 == 0.0f;
    float _1818 = _15970 * _1806;
    float _1819 = mad(_1814, _1814, mad(_1811, _1811, _1812)) + mad(_1813, _1813, mad(_1809, _1809, _1810));
    float _1820 = (-0.0f) - _16033;
    float _1821 = asfloat(heap_bab(_12679).Load(min(((_16014 < _12690) ? 1568u : _16014), 2147483584u))) + 1.0f;
    float _1822 = 0.15915493667125701904296875f * _1819;
    float _16048 = _1822;
    bool _16051 = 0u != _15996;
    float _1823 = _16048 * _1821;
    float _16055 = _1823;
    uint _16061 = 1043878380u | asuint(_16055);
    uint _16067 = uint(mad(2047.5f, mad(_15966, _1806, (0.0f <= (_1817)) ? _16033 : _1820), 2047.5f));
    float _16068 = sqrt(((_16061 & 2147483647u) == 0u) ? asfloat(_16061) : min(0.180000007152557373046875f, _16055));
    uint _16071 = (uint(mad(2047.5f, mad(_15970, _1806, (0.0f <= (_1818)) ? _16033 : _1820), 2047.5f)) << 12u) | _16067;
    float _16073 = float(_16067 & 255u);
    float _1824 = _16068 + clamp(mad(asfloat(heap_bab(_12679).Load(min(((_13242 < _12690) ? 1900u : _13242), 2147483584u))), _14358, clamp(mad(_1358, mad(_12510.z, _9282, mad(_12510.w, _9395, mad(_12510.x, _9278, _1354))), mad(_9397, asfloat(_8309), asfloat(_12460))), 0.0f, 1.0f)), 0.0f, 1.0f);
    float _16076 = float((_16071 >> 8u) & 255u);
    float _16079 = float((_16071 >> 16u) & 255u);
    float _1825 = 0.0039215688593685626983642578125f * _16073;
    float _1826 = 0.0039215688593685626983642578125f * _16076;
    float _1827 = 0.0039215688593685626983642578125f * _16079;
    float _1828 = 1.0f - _1824;
    uint _16087 = _16051 ? _14753 : 0u;
    uint _16123;
    uint _16124;
    if (0u != uint(_15997))
    {
        float _16092 = asfloat(_14753);
        float _1829 = (-0.066666670143604278564453125f) + _16092;
        float _16097 = _16051 ? clamp(mad(0.13333334028720855712890625f, _15962, _16051 ? _1829 : _16068), 0.0f, 1.0f) : _16068;
        float _1830 = 15.0f * _16097;
        float _16100 = _16051 ? (_1830) : _16092;
        uint _16101 = asuint(_16100);
        uint _16106 = _16051 ? (((_16051 ? uint(_16100) : _16101) << 4u) | _13032) : _16101;
        float _16110 = _16051 ? float(_16106 & 255u) : asfloat(_16106);
        float _1831 = 0.0039215688593685626983642578125f * _16110;
        bool _16115 = !_16051;
        float _16117 = _16115 ? float(_13032) : _16110;
        float _1832 = 0.0039215688593685626983642578125f * _16117;
        _16123 = _16115 ? 26u : (_16051 ? 27u : 0u);
        _16124 = asuint(_16115 ? (_1832) : (_16051 ? (_1831) : asfloat(_16087)));
    }
    else
    {
        _16123 = _16051 ? 5u : 0u;
        _16124 = _16087;
    }
    float _16132 = (((_12487 | _12549) & 2147483647u) == 0u) ? asfloat(_12487 & _12549) : max(_12486, _12548);
    uint _16134 = asuint(_16132);
    float _1833 = 2.879520893096923828125f * _12706;
    float _1834 = (_1796) - gl_FragCoord.y;
    float _1835 = (_1795) - gl_FragCoord.x;
    float _1836 = _1834 + (_1798);
    uint _16143 = 1728u + _12690;
    float _16150 = asfloat(heap_bab(_12679).Load(min(((_16143 < _12690) ? 1728u : _16143), 2147483584u)));
    uint _16151 = 1732u + _12690;
    float _1837 = asfloat(heap_bab(_12679).Load(min(((_16151 < _12690) ? 1732u : _16151), 2147483584u))) - _16150;
    float _1838 = ((((_16134 | _12540) & 2147483647u) == 0u) ? asfloat(_16134 & _12540) : max(_16132, _12539)) - _16150;
    float _16159 = mad(_15962, 0.007843137718737125396728515625f, -0.0039215688593685626983642578125f);
    float _1839 = rcp(_1837);
    uint _16160 = asuint(_1839);
    uint _16163 = (_16160 >> 23u) & 255u;
    bool _16167 = _16163 == 255u;
    bool _16168 = (_16160 & 8388607u) == 0u;
    uint _16173 = _16167 ? 9u : ((_16163 == 0u) ? (_16168 ? 6u : 7u) : 8u);
    float _1840 = rcp((_1833));
    float _16186 = asfloat((((516u >> (((!_16168) && _16167) ? uint((_16160 & 4194304u) != 0u) : (((_16160 >> 31u) != 0u) ? (11u - _16173) : _16173))) & 1u) != 0u) ? (2147483647u & _16160) : _16160);
    float _1841 = _16186 * _1838;
    float _1842 = _1835 + (_1797);
    float _1843 = (-0.0f) - clamp(_1841, 0.0f, 1.0f);
    float _16194 = asfloat(_14752);
    float _1844 = _16194 * _1840;
    float _16198 = _1844;
    float _16201 = float(_16123 & 255u);
    float _1845 = _16159 + (((asuint(_15935) & 2147483647u) > 2139095040u) ? min(_15952, 1.0f) : max(_15952, min(max(_15935, -1.0f), 1.0f)));
    float _1846 = 0.0039215688593685626983642578125f * _16201;
    SV_Target.x = _12486;
    SV_Target.y = _12548;
    SV_Target.z = _12539;
    SV_Target.w = _1846;
    SV_Target_1.x = clamp(_1828, 0.0f, 1.0f);
    SV_Target_1.y = _1825;
    SV_Target_1.z = _1826;
    SV_Target_1.w = _1827;
    float _1847 = 1.0f - sqrt(mad(_1843, mad(0.039999999105930328369140625f, _9397, mad(clamp(mad(_12754.z, 0.039999999105930328369140625f, 0.039999999105930328369140625f), 0.0f, 1.0f), _9282, mad(clamp(mad(_12754.w, 0.039999999105930328369140625f, 0.039999999105930328369140625f), 0.0f, 1.0f), _9395, mad(clamp(mad(_12754.x, 0.039999999105930328369140625f, 0.039999999105930328369140625f), 0.0f, 1.0f), _9278, _1406)))), 1.0f));
    float _16217 = sqrt(_1847);
    float _1848 = clamp(mad(asfloat((2147483648u & asuint(_16198)) | (2147483647u & asuint(sqrt(abs(_16198))))), 0.5f, 0.5f), 0.0f, 1.0f) + _16159;
    SV_Target_2.x = _16217;
    SV_Target_2.y = _16217;
    SV_Target_2.z = _16217;
    SV_Target_2.w = asfloat((0u != _16123) ? _16124 : 1056964608u);
    SV_Target_3.x = clamp(_1848, 0.0f, 1.0f);
    SV_Target_3.y = clamp(_1845, 0.0f, 1.0f);
    SV_Target_3.z = 1.0f;
    SV_Target_3.w = 1.0f;
    SV_Target_4.x = _1842;
    SV_Target_4.y = _1836;
}

[earlydepthstencil]
SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = rcp(gl_FragCoord.w);
    TEXCOORD = stage_input.TEXCOORD;
    TEXCOORD_1 = stage_input.TEXCOORD_1;
    TEXCOORD_2 = stage_input.TEXCOORD_2;
    TEXCOORD_3 = stage_input.TEXCOORD_3;
    TEXCOORD_4 = stage_input.TEXCOORD_4;
    TEXCOORD_5 = stage_input.TEXCOORD_5;
    TEXCOORD_6 = stage_input.TEXCOORD_6;
    TEXCOORD_7 = stage_input.TEXCOORD_7;
    TEXCOORD_8 = stage_input.TEXCOORD_8;
    TEXCOORD_9 = stage_input.TEXCOORD_9;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.SV_Target = SV_Target;
    stage_output.SV_Target_1 = SV_Target_1;
    stage_output.SV_Target_2 = SV_Target_2;
    stage_output.SV_Target_3 = SV_Target_3;
    stage_output.SV_Target_4 = SV_Target_4;
    return stage_output;
}
