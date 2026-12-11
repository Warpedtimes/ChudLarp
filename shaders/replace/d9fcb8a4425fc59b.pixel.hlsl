// d9fcb8a4425fc59b, pixel: a material program (three render targets, discard,
// barycentrics in the signature). What the values mean is not read
// here; the arithmetic is the translation's, which is the console's.
//
// Near-duplicate variant: this translation and 43fc2af1f70920f1 are
// byte-identical except the 16-byte hash header and one constant --
// the view-table offset _270 + 320u here, _270 + 288u there
// (disassembly diff: that one line). This file is the one rewrite;
// the other is the same file with that constant changed, verified by
// diff. Everything below applies to both.
//
// The code: the translation decompiled in two steps (dxil-spirv, then
// SPIRV-Cross), with one change to the SPIR-V between them: dxil-spirv's
// helper for a first-lane read (a ballot of the lanes that are no
// helpers, its lowest bit, a shuffle), which SPIRV-Cross cannot write,
// is OpGroupNonUniformBroadcastFirst, written WaveReadLaneFirst, the
// translation's own operation. The translation's own ballot sequence
// (first non-helper lane, WaveReadLaneAt) is kept as written.
// Bindings restored as the translation makes them: user data b0
// space0, 16 dwords, rows 2 and 3 read (dwords 8, 9, 10, 14; 8 and 9
// are view-table bases through t252, 10 a table offset, 14 an offset
// added to a shifted view base); t252 and t253 space1; no immediate
// samplers (two sampler-heap reads); heap views typed as the
// translation's handles (ByteAddressBuffer, Texture2D<float4>,
// SamplerState). The signature is the translation's, register for
// register: SV_ClipDistance0 (register 0, x, unused), SV_Position
// (1, noperspective, xy and w used), TEXCOORD0 (2, nointerpolation,
// uint xyzw), TEXCOORD1 (3), TEXCOORD2 (4), TEXCOORD4 (5 xy),
// TEXCOORD5 (5 zw), TEXCOORD6 (6 xyz), TEXCOORD7 (6 w),
// SV_IsFrontFace (7, nointerpolation), SV_Barycentrics (special,
// declared, unread -- the translation marks it used, this file does
// not); SV_Target0 xyzw, SV_Target1 xyz (w written 0 here, not
// stored by the translation), SV_Target2 xy. No depth output, no
// loops, no UAV writes.
//
// Changes from the translation, marked where they are:
// - Vector raw loads recombined: the decompile scalarized two of
//   them; one Load3 and one Load2 replace the scalar loads (same
//   receiver, consecutive dwords). No duplicate table reads or
//   duplicate loads exist to dedup (7 t252 reads, all distinct).
//   Compiled rawBufferLoads 31, the translation's count.
// - SV_Position.w read directly. SPIRV-Cross writes 1.0/w into
//   gl_FragCoord.w and the body read 1.0f/gl_FragCoord.w; the
//   translation subtracts a load from w itself. Both reciprocals
//   removed, restoring the translation's value exactly.
// - The 8 manual float-to-half sequences (truncate and saturate)
//   are f32tof16(). Not bit-identical: rounding to nearest even
//   instead of truncation (at most one half-ulp) and overflow to
//   infinity instead of saturating to 65504. Inputs are TEXCOORD1
//   and TEXCOORD2 components, unpacked again right after.
// - 6 manual quad derivatives (lane 1 minus lane 0, lane 2 minus
//   lane 0 of the same value) are ddx()/ddy(). The 8 QuadReadLaneAt
//   in the two quad-any discard guards stay, as do the lane reads
//   whose values are used directly.
// - 16 of 38 zero-guarded multiplies dropped to the plain product.
//   Kept: every guard whose product can reach an if or discard
//   condition, a Load/Sample/CalculateLevelOfDetail/heap argument,
//   or a QuadReadLaneAt/Wave/ddx/ddy argument (22 kept). Dropping
//   changes only 0 x inf/NaN (0 becomes NaN).
// - Both divisions (1.0f/TEXCOORD7 and the reciprocal feeding the
//   final color/alpha math) are rcp(), with precise dropped from
//   the 13 declarations forward-reachable from them. Neither result
//   reaches a branch, discard, address, quad or derivative argument
//   (audited); both compile to fdiv fast. Approximate reciprocal:
//   about 1-2 ulp, shading values only.
//
// Not established:
// - The decompile is taken to compute what the translation computes
//   (dxil-spirv and SPIRV-Cross); the results were not compared by
//   running either. Compiled samples (3), CalculateLevelOfDetail
//   (1), discards (4), raw loads (31), heap handles (12), first-lane
//   reads (2), lane reads (2) and ballot (1) match the translation's
//   in number; output stores are 10 against 9 (SV_Target1.w above).
// - No pipeline was made of this file offline; the signature was
//   compared part for part with the translation's and matches apart
//   from the two used-flag differences above, and the resource
//   bindings match (cb0, t252/t253 space1, heap samplers).

#include "view_heap_layout.hlsli"

static uint _217;

cbuffer UserData : register(b0, space0) { uint4 ud_raw[5]; };
// NVIDIA USER_ZERO (larp shader.rs): rows read at row + a dword the host sets to 0
// (dword 17, Other(266)), so the driver cannot name the row at compile time.
uint4 udz(uint r) { return ud_raw[r + ud_raw[4].y]; }


ByteAddressBuffer _6 : register(t252, space1);   // the tables' lists of view slots
ByteAddressBuffer _7 : register(t253, space1);   // per slot, the raw view's shift

ByteAddressBuffer heap_bab(uint i) { ByteAddressBuffer r = ResourceDescriptorHeap[i]; return r; }
Texture2D<float4> heap_tex2d(uint i) { Texture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
SamplerState heap_sampler(uint i) { SamplerState r = SamplerDescriptorHeap[i]; return r; }

static float4 gl_FragCoord;
static bool gl_FrontFacing;
static uint4 TEXCOORD;
static float4 TEXCOORD_1;
static float4 TEXCOORD_2;
static float2 TEXCOORD_4;
static float2 TEXCOORD_5;
static float3 TEXCOORD_6;
static float TEXCOORD_7;
static float4 SV_Target = 0.0f.xxxx;
static float4 SV_Target_1 = 0.0f.xxxx;
static float2 SV_Target_2 = 0.0f.xx;

struct SPIRV_Cross_Input
{
    float SV_ClipDistance : SV_ClipDistance0;
    noperspective float4 gl_FragCoord : SV_Position;
    nointerpolation uint4 TEXCOORD : TEXCOORD0;
    float4 TEXCOORD_1 : TEXCOORD1;
    float4 TEXCOORD_2 : TEXCOORD2;
    float2 TEXCOORD_4 : TEXCOORD4;
    float2 TEXCOORD_5 : TEXCOORD5;
    float3 TEXCOORD_6 : TEXCOORD6;
    float TEXCOORD_7 : TEXCOORD7;
    nointerpolation bool gl_FrontFacing : SV_IsFrontFace;
    float3 gl_BaryCoordEXT : SV_Barycentrics;
};

struct SPIRV_Cross_Output
{
    float4 SV_Target : SV_Target0;
    float4 SV_Target_1 : SV_Target1;
    float2 SV_Target_2 : SV_Target2;
};

uint spvPackHalf2x16(float2 value)
{
    uint2 Packed = f32tof16(value);
    return Packed.x | (Packed.y << 16);
}

float2 spvUnpackHalf2x16(uint value)
{
    return f16tof32(uint2(value & 0xffff, value >> 16));
}

uint WaveReadFirstLane(uint _1434, bool _1435)
{
    return WaveReadLaneFirst(_1434);
}

void demote_cond(bool _1438)
{
    if (_1438)
    {
        discard;
    }
}

void frag_main()
{
    uint4 _269 = udz(2);
    uint _270 = _269.y;
    uint _273 = _269.x;
    uint _283 = _6.Load(min((((_273 + 1760u) >> 5u) << 2u), 2147483584u));
    bool _285 = (_283 >> 31u) != 0u;
    uint _288 = min((_285 ? HEAP_VIEW_SLOT : _283), NULL_SLOT);
    uint _300 = _285 ? (_283 << 4u) : _7.Load(min((min(_283, 2097151u) << 2u), 2147483584u));
    uint _301 = 1520u + _300;
    float _313 = float(((heap_bab(_288).Load(min(((_301 < _300) ? 1520u : _301), 2147483584u)) + 9u) & 63u) & 255u);
    float _315 = mad(5.588237762451171875f, _313, gl_FragCoord.y);
    precise float _28 = 0.005837149918079376220703125f * _315;
    float _320 = frac(mad(0.067110560834407806396484375f, mad(5.588237762451171875f, _313, gl_FragCoord.x), (_315 == 0.0f) ? 0.0f : _28));
    float _322 = (_320 >= 1.0f) ? 0.999999940395355224609375f : _320;
    precise float _29 = 52.98291778564453125f * _322;
    float _325 = frac((_322 == 0.0f) ? 0.0f : _29);
    float _327 = (_325 >= 1.0f) ? 0.999999940395355224609375f : _325;
    float2 _329 = spvUnpackHalf2x16(TEXCOORD.y >> 16u);
    float _330 = _329.x;
    bool _333 = !(_327 > mad(_330, _330, 0.0f));
    bool _334 = IsHelperLane();
    uint _337 = uint(_333 && (!_334));
    uint _351 = asuint(TEXCOORD_1.x);
    uint _354 = asuint(TEXCOORD_2.y);
    uint _357 = asuint(TEXCOORD_2.x);
    uint4 _364 = udz(3);
    uint _365 = _364.z;
    uint _369 = asuint(TEXCOORD_1.y);
    uint _374 = asuint(TEXCOORD_2.z);
    uint _379 = asuint(TEXCOORD_1.z);
    uint _385 = asuint(TEXCOORD_2.w);
    uint _388 = asuint(TEXCOORD_1.w);
    bool _956;
    if (((((_337 | QuadReadLaneAt(_337, 0u)) | QuadReadLaneAt(_337, 1u)) | QuadReadLaneAt(_337, 2u)) | QuadReadLaneAt(_337, 3u)) != 0u)
    {
        float _402 = mad(spvUnpackHalf2x16(TEXCOORD.z).x, 2.0f, -1.0f);
        float _406 = mad(spvUnpackHalf2x16(TEXCOORD.z >> 16u).x, 2.0f, -1.0f);
        precise float _30 = 1.0f - abs(_402);
        precise float _31 = _30 - abs(_406);
        uint _412 = _351 & 2147483647u;
        uint _419 = _412 >> 23u;
        uint _438 = (_351 & 4294901760u) | (f32tof16(TEXCOORD_1.x));
        uint _441 = _354 & 2147483647u;
        uint _448 = _441 >> 23u;
        precise float _32 = (-0.0f) - _31;
        float _471 = clamp(((asuint(_32) & 2147483647u) == 0u) ? _32 : max(_32, _32), 0.0f, 1.0f);
        uint _480 = _6.Load(min((((_273 + 2752u) >> 5u) << 2u), 2147483584u));
        bool _482 = (_480 >> 31u) != 0u;
        uint _485 = min((_482 ? HEAP_VIEW_SLOT : _480), NULL_SLOT);
        uint _496 = _482 ? (_480 << 4u) : _7.Load(min((min(_480, 2097151u) << 2u), 2147483584u));
        uint _497 = _365 + _496;
        uint _514 = _6.Load(min((((_270 + 128u) >> 5u) << 2u), 2147483584u));
        bool _516 = (_514 >> 31u) != 0u;
        uint _519 = min((_516 ? HEAP_VIEW_SLOT : _514), NULL_SLOT);
        uint _530 = _516 ? (_514 << 4u) : _7.Load(min((min(_514, 2097151u) << 2u), 2147483584u));
        uint _531 = 68u + _530;
        float _538 = asfloat(heap_bab(_519).Load(min(((_531 < _530) ? 68u : _531), 2147483584u)));
        uint _539 = 72u + _530;
        float _546 = asfloat(heap_bab(_519).Load(min(((_539 < _530) ? 72u : _539), 2147483584u)));
        uint _549 = _357 & 2147483647u;
        uint _556 = _549 >> 23u;
        precise float _33 = (-0.0f) - _471;
        uint _576 = _365 + 4u;
        precise float _34 = ((0.0f <= _406) ? _33 : _471) + _406;
        uint _578 = _365 + 8u;
        precise float _35 = ((0.0f <= _402) ? _33 : _471) + _402;
        precise float _36 = _34 * _34;
        uint _581 = _369 & 2147483647u;
        uint _588 = _581 >> 23u;
        uint _607 = (_354 & 4294901760u) | (f32tof16(TEXCOORD_1.y));
        float _37 = rcp(TEXCOORD_7);
        precise float _38 = _546 * 0.5f;
        uint _612 = asuint((_546 == 0.0f) ? 0.0f : _38);
        uint _613 = _576 + _496;
        uint _622 = _578 + _496;
        bool _632 = IsHelperLane();
        uint _633 = WaveReadFirstLane(_612, _632);
        bool _634 = IsHelperLane();
        uint4 _637 = WaveActiveBallot(true && (!_634));
        uint _638 = _637.x;
        uint _639 = _637.y;
        bool _643 = _638 != 0u;
        bool _645 = _643 || (_639 != 0u);
        uint _648 = _645 ? (_643 ? firstbitlow(_638) : (firstbitlow(_639) + 32u)) : WaveGetLaneIndex();
        uint _649 = WaveReadLaneAt(_612, _648);
        bool _651 = IsHelperLane();
        float2 _653 = spvUnpackHalf2x16(_438);
        float _654 = _653.x;
        float2 _655 = spvUnpackHalf2x16(f32tof16(TEXCOORD_2.y));
        float _656 = _655.x;
        float _658 = rsqrt(mad(_31, _31, mad(_35, _35, _36)));
        uint _662 = _374 & 2147483647u;
        uint _669 = _662 >> 23u;
        float2 _689 = spvUnpackHalf2x16(_607);
        float _690 = _689.x;
        float2 _691 = spvUnpackHalf2x16(f32tof16(TEXCOORD_2.x));
        float _692 = _691.x;
        precise float _39 = (-0.0f) - mad(_654, _656, 0.0f);
        uint _701 = _6.Load(min(((_269.z >> 5u) << 2u), 2147483584u));
        bool _703 = (_701 >> 31u) != 0u;
        uint _706 = _703 ? (_701 << 4u) : 0u;
        uint _707 = min((_703 ? HEAP_VIEW_SLOT : _701), NULL_SLOT);
        float4 _717 = asfloat(uint4(_217, _217, _217, heap_bab(_707).Load(((min((_706 + 32u), 2147483584u) >> 2u) + 3u) << 2u)));
        float _718 = _717.w;
        float _40 = TEXCOORD_4.x * _37;
        float2 _723 = spvUnpackHalf2x16((_374 & 4294901760u) | (f32tof16(TEXCOORD_2.z)));
        float _724 = _723.x;
        uint _728 = _379 & 2147483647u;
        uint _735 = _728 >> 23u;
        uint _754 = (_379 & 4294901760u) | (f32tof16(TEXCOORD_1.z));
        precise float _41 = _34 * _658;
        bool _766 = _658 == 0.0f;
        precise float _42 = _538 * 0.5f;
        uint _771 = asuint((_538 == 0.0f) ? 0.0f : _42);
        float _43 = TEXCOORD_4.y * _37;
        float2 _778 = spvUnpackHalf2x16(TEXCOORD.w >> 16u);
        float _779 = _778.x;
        float _780 = mad(_779, mad(_690, _692, _39), 0.0f);
        uint _783 = min(min(((heap_bab(_485).Load(min(((_497 < _496) ? _365 : _497), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT);
        uint _786 = min(82u, 2047u);
        float _791_tmp = heap_tex2d(_783).CalculateLevelOfDetail(heap_sampler(_786), float2(TEXCOORD_5.x, TEXCOORD_5.y));
        float2 _791 = _791_tmp.xx;
        float2 _793 = spvUnpackHalf2x16(_754);
        float _794 = _793.x;
        precise float _44 = (-0.0f) - mad(_690, _724, 0.0f);
        float _795 = mad(_794, _656, _44);
        float _798 = mad(_779, _795, 0.0f);
        bool _799 = IsHelperLane();
        uint _800 = WaveReadFirstLane(_771, _799);
        uint _801 = WaveReadLaneAt(_771, _648);
        precise float _45 = _35 * _658;
        precise float _46 = (-0.0f) - mad(_794, _692, 0.0f);
        precise float _47 = _658 * _31;
        float2 _812 = spvUnpackHalf2x16(_754 & 65535u);
        float _813 = _812.x;
        precise float _48 = _718 * _780;
        bool _815 = _718 == 0.0f;
        float _818 = (_815 || (_780 == 0.0f)) ? 0.0f : _48;
        float _819 = mad(_779, mad(_654, _724, _46), 0.0f);
        float2 _822 = spvUnpackHalf2x16(TEXCOORD.y & 65535u);
        float _823 = _822.x;
        float2 _825 = spvUnpackHalf2x16(_438 & 65535u);
        float _826 = _825.x;
        float2 _828 = spvUnpackHalf2x16(_607 & 65535u);
        float _829 = _828.x;
        precise float _49 = _718 * _798;
        float _833 = (_815 || (_798 == 0.0f)) ? 0.0f : _49;
        precise float _50 = _718 * _819;
        float _836 = (_815 || (_819 == 0.0f)) ? 0.0f : _50;
        bool _838 = 0.0f >= _791.x;
        uint _842 = _385 & 2147483647u;
        uint _849 = _842 >> 23u;
        uint _871 = _388 & 2147483647u;
        uint _878 = _871 >> 23u;
        float2 _899 = spvUnpackHalf2x16(TEXCOORD.x & 65535u);
        float _900 = _899.x;
        float2 _903 = spvUnpackHalf2x16((TEXCOORD.x >> 16u) & 65535u);
        float _904 = _903.x;
        uint _930;
        if ((uint3(_217, _217, heap_bab(_707).Load(((min((_706 + 192u), 2147483584u) >> 2u) + 2u) << 2u))).z == 0u)
        {
            _930 = 1065353216u;
        }
        else
        {
            uint _908 = 1512u + _300;
            uint _916 = 1516u + _300;
            float _923 = asfloat(heap_bab(_288).Load(min(((_916 < _300) ? 1516u : _916), 2147483584u)));
            precise float _51 = gl_FragCoord.w - asfloat(heap_bab(_288).Load(min(((_908 < _300) ? 1512u : _908), 2147483584u)));
            precise float _52 = _923 * _51;
            _930 = asuint(clamp(((_923 == 0.0f) || (_51 == 0.0f)) ? 0.0f : _52, 0.0f, 1.0f));
        }
        uint _933 = 1065353216u | _930;
        bool _939 = (_327 > (((_933 & 2147483647u) == 0u) ? asfloat(_933) : min(1.0f, asfloat(_930)))) ? false : _333;
        bool _940 = IsHelperLane();
        uint _943 = uint(_939 && (!_940));
        if (((((_943 | QuadReadLaneAt(_943, 0u)) | QuadReadLaneAt(_943, 1u)) | QuadReadLaneAt(_943, 2u)) | QuadReadLaneAt(_943, 3u)) != 0u)
        {
            bool _960 = 0u != (gl_FrontFacing ? 4294967295u : 0u);
            uint _969 = _6.Load(min((((_273 + 2528u) >> 5u) << 2u), 2147483584u));
            bool _971 = (_969 >> 31u) != 0u;
            uint _974 = min((_971 ? HEAP_VIEW_SLOT : _969), NULL_SLOT);
            uint _985 = _971 ? (_969 << 4u) : _7.Load(min((min(_969, 2097151u) << 2u), 2147483584u));
            uint _986 = 24u + _985;
            float _993 = asfloat(heap_bab(_974).Load(min(((_986 < _985) ? 24u : _986), 2147483584u)));
            precise float _53 = (-0.0f) - _826;
            precise float _54 = (-0.0f) - _829;
            uint _1002 = min(67u, 2047u);
            float4 _1007 = heap_tex2d(min(min(((heap_bab(_485).Load(min(((_622 < _496) ? _578 : _622), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_1002), float2(TEXCOORD_5.x, TEXCOORD_5.y));
            float _1010 = mad(_1007.y, 2.0f, -1.0f);
            float _1011 = mad(_1007.x, 2.0f, -1.0f);
            precise float _55 = (-0.0f) - _1010;
            precise float _56 = (-0.0f) - _1011;
            float _1013 = mad(_56, _1011, mad(_55, _1010, 1.0f));
            uint _1014 = asuint(_1013);
            precise float _57 = _833 * _1010;
            bool _1026 = _1010 == 0.0f;
            float _1030 = asfloat(532487669u + uint(int(asuint((((953267991u | _1014) & 2147483647u) == 0u) ? asfloat(953267991u & _1014) : max(9.9999997473787516355514526367188e-05f, _1013))) >> int(1u)));
            float _1031 = mad(_1030, _960 ? _826 : _53, mad(mad(_718, _692, 0.0f), _1011, ((_833 == 0.0f) || _1026) ? 0.0f : _57));
            precise float _58 = _836 * _1010;
            precise float _59 = _818 * _1010;
            float4 _1046 = heap_tex2d(min(min(((heap_bab(_485).Load(min(((_613 < _496) ? _576 : _613), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_1002), float2(TEXCOORD_5.x, TEXCOORD_5.y));
            precise float _60 = (-0.0f) - _813;
            float _1059 = mad(_1030, _960 ? _829 : _54, mad(mad(_718, _656, 0.0f), _1011, ((_836 == 0.0f) || _1026) ? 0.0f : _58));
            float4 _1062 = heap_tex2d(_783).Sample(heap_sampler(_786), float2(TEXCOORD_5.x, TEXCOORD_5.y));
            float _1063 = _1062.x;
            float _1064 = _1062.y;
            float _1065 = _1062.z;
            float _1066 = _1062.w;
            float _1068 = mad(_1030, _960 ? _813 : _60, mad(mad(_718, _724, 0.0f), _1011, ((_818 == 0.0f) || _1026) ? 0.0f : _59));
            uint _1069 = 1u & heap_bab(_974).Load(min(_985, 2147483584u));
            uint _1080 = _6.Load(min((((_270 + 320u) >> 5u) << 2u), 2147483584u));
            bool _1082 = (_1080 >> 31u) != 0u;
            uint _1086 = min((_1082 ? HEAP_VIEW_SLOT : _1080), NULL_SLOT);
            uint _1091 = min(((_1082 ? (_1080 << 4u) : 0u) + 192u), 2147483584u) >> 2u;
            float3 _1101 = asfloat(heap_bab(_1086).Load3((_1091) << 2u));
            precise float _61 = 1.0f - _1046.x;
            precise float _62 = _1101.z + TEXCOORD_6.z;
            precise float _63 = _1101.y + TEXCOORD_6.y;
            precise float _64 = _1101.x + TEXCOORD_6.x;
            uint _1115;
            if (_993 >= 0.0f)
            {
                _1115 = asuint(_993);
            }
            else
            {
                _1115 = heap_bab(_707).Load(min((_706 + 176u), 2147483584u));
            }
            float _1120 = clamp(mad(spvUnpackHalf2x16((asuint(_658) & 4294901760u) | (f32tof16(TEXCOORD_1.w))).x, 1.0f, asfloat(_1115)), 0.0f, 1.0f);
            precise float _65 = (((_34 == 0.0f) || _766) ? 0.0f : _41) - _1059;
            precise float _66 = (((_35 == 0.0f) || _766) ? 0.0f : _45) - _1031;
            precise float _67 = ((_766 || (_31 == 0.0f)) ? 0.0f : _47) - _1068;
            uint _1123 = min((_706 + 176u), 2147483584u) >> 2u;
            float4 _1131 = asfloat(uint4(_217, _217, heap_bab(_707).Load2((_1123 + 2u) << 2u)));
            float _1132 = _1131.z;
            float _1133 = _1131.w;
            uint _1134 = asuint(_1133);
            bool _1135 = _1069 == 0u;
            float _1136 = mad(_1120, _65, _1059);
            float _1137 = mad(_1120, _66, _1031);
            float _1138 = mad(_1120, _67, _1068);
            float _68 = (_43) - gl_FragCoord.y;
            precise float _69 = _1136 * _1136;
            float _1142 = clamp(mad(spvUnpackHalf2x16((asuint(_795) & 4294901760u) | (f32tof16(TEXCOORD_2.w))).x, 1.0f, _1046.y), 0.0f, 1.0f);
            float _70 = asfloat(_651 ? _612 : (_645 ? _649 : _633)) + _68;
            float _1147 = rsqrt(mad(_1138, _1138, mad(_1137, _1137, _69)));
            uint _1156 = _1135 ? _1134 : ((_1134 != 0u) ? ((_1069 == 1u) ? asuint(_1046.z) : 1056767229u) : _1134);
            precise float _71 = _1137 * _1147;
            bool _1158 = _1147 == 0.0f;
            float _1160 = ((_1137 == 0.0f) || _1158) ? 0.0f : _71;
            uint _1161 = asuint(_1160);
            precise float _72 = _1136 * _1147;
            float _1164 = ((_1136 == 0.0f) || _1158) ? 0.0f : _72;
            uint _1165 = asuint(_1164);
            precise float _73 = _1138 * _1147;
            float _1168 = ((_1138 == 0.0f) || _1158) ? 0.0f : _73;
            uint _1169 = asuint(_1168);
            float _74 = (_40) - gl_FragCoord.x;
            precise float _75 = _63 * _63;
            float _76 = asfloat(_651 ? _771 : (_645 ? _801 : _800)) + _74;
            float _1173 = rsqrt(mad(_62, _62, mad(_64, _64, _75)));
            precise float _77 = _63 * _1173;
            float _1177 = _77;
            precise float _78 = _64 * _1173;
            precise float _79 = _62 * _1173;
            precise float _80 = _1164 * _1177;
            bool _1184 = _1164 == 0.0f;
            precise float _81 = (-0.0f) - (_78);
            precise float _82 = (-0.0f) - (_80);
            precise float _83 = (-0.0f) - _1168;
            precise float _84 = asfloat(heap_bab(_707).Load(min((_706 + 256u), 2147483584u))) + 1.0f;
            precise float _85 = 1.0f - mad(_83, _79, mad(_1160, _81, _82));
            float _1190 = clamp(_85, 0.0f, 1.0f);
            precise float _86 = (-0.0f) - _1142;
            precise float _87 = _1190 * _1190;
            precise float _88 = _87 * _87;
            precise float _89 = _88 * _88;
            precise float _90 = _89 * _87;
            uint _1242;
            uint _1243;
            uint _1244;
            if ((_1134 == 0u) ? false : (_1135 ? false : true))
            {
                precise float _97 = 0.7153999805450439453125f * _1064;
                precise float _98 = 16.0f * _1133;
                float _1224 = _98;
                float _1226 = mad(0.07209999859333038330078125f, _1065, mad(0.2125000059604644775390625f, _1063, _97));
                precise float _99 = _1224 * _1226;
                float _1231 = clamp(_99, 0.0f, 1.0f);
                precise float _100 = (-0.0f) - _1064;
                precise float _101 = (-0.0f) - _1063;
                precise float _102 = (-0.0f) - _1065;
                float _1235 = asfloat(_1156);
                _1242 = asuint(mad(mad(_1231, _900, _101), _1235, _1063));
                _1243 = asuint(mad(mad(_1231, _904, _100), _1235, _1064));
                _1244 = asuint(mad(mad(_1231, _823, _102), _1235, _1065));
            }
            else
            {
                precise float _91 = (-1.0f) + _900;
                precise float _92 = (-1.0f) + _904;
                precise float _93 = (-1.0f) + _823;
                float _1202 = asfloat(_1156);
                float _1203 = mad(_1202, _91, 1.0f);
                float _1204 = mad(_1202, _92, 1.0f);
                float _1205 = mad(_1202, _93, 1.0f);
                precise float _94 = _1203 * _1063;
                precise float _95 = _1204 * _1064;
                precise float _96 = _1205 * _1065;
                _1242 = asuint(_94);
                _1243 = asuint(_95);
                _1244 = asuint(_96);
            }
            uint _1253 = _6.Load(min((((_273 + 1600u) >> 5u) << 2u), 2147483584u));
            bool _1255 = (_1253 >> 31u) != 0u;
            uint _1258 = min((_1255 ? HEAP_VIEW_SLOT : _1253), NULL_SLOT);
            uint _1269 = _1255 ? (_1253 << 4u) : _7.Load(min((min(_1253, 2097151u) << 2u), 2147483584u));
            uint _1270 = 628u + _1269;
            float _1277 = asfloat(heap_bab(_1258).Load(min(((_1270 < _1269) ? 628u : _1270), 2147483584u)));
            precise float _103 = _1132 * _1066;
            float _1281 = ((_1132 == 0.0f) || (_1066 == 0.0f)) ? 0.0f : _103;
            precise float _104 = _1281 * _1277;
            float _1286 = clamp(((_1281 == 0.0f) || (_1277 == 0.0f)) ? 0.0f : _104, 0.0f, 1.0f);
            uint _1300;
            bool _1301;
            bool _1302;
            if (_838 ? false : true)
            {
                _1300 = asuint(_1286);
                _1301 = _939;
                _1302 = _838;
            }
            else
            {
                float _1292 = asfloat(_838 ? 1073741824u : 0u);
                precise float _105 = _1286 * _1292;
                _1300 = asuint(_313);
                _1301 = (_327 > (((_1286 == 0.0f) || (_1292 == 0.0f)) ? 0.0f : _105)) ? false : _939;
                _1302 = true;
            }
            bool _1319;
            if (_1301 ? _1302 : true)
            {
                _1319 = _1301;
            }
            else
            {
                uint _1307 = 12u + _1269;
                _1319 = (asfloat(heap_bab(_1258).Load(min(((_1307 < _1269) ? 12u : _1307), 2147483584u))) > asfloat(_1300)) ? false : true;
            }
            uint _1321 = QuadReadLaneAt(_1161, 0u);
            uint _1326 = QuadReadLaneAt(_1169, 0u);
            uint _1328 = QuadReadLaneAt(_1165, 2u);
            uint _1329 = QuadReadLaneAt(_1169, 2u);
            float _1331 = asfloat(_1321);
            precise float _106 = ddx(asfloat(_1161));
            precise float _107 = ddy(asfloat(_1161));
            float _1334 = asfloat(QuadReadLaneAt(_1165, 0u));
            precise float _108 = ddx(asfloat(_1165));
            float _1336 = asfloat(_1326);
            precise float _109 = ddx(asfloat(_1169));
            float _1337 = asfloat(_1328);
            precise float _110 = ddy(asfloat(_1165));
            precise float _111 = _108 * _108;
            precise float _112 = _110 * _110;
            uint _1340 = 1568u + _300;
            precise float _113 = abs(_1164) + abs(_1160);
            float _1351 = asfloat(_1329);
            precise float _114 = ddy(asfloat(_1169));
            float _1352 = _1319 ? _114 : _1351;
            precise float _115 = (_1319 ? _113 : _1331) + abs(_1168);
            float _116 = rcp((_1319 ? _115 : _1331));
            float _1363 = _1319 ? _116 : _109;
            precise float _117 = (_1319 ? mad(_1352, _1352, _1319 ? mad(_107, _107, _1319 ? _112 : _110) : _110) : _110) + (_1319 ? mad(_109, _109, _1319 ? mad(_106, _106, _1319 ? _111 : _108) : _108) : _108);
            float _1364 = _1319 ? _117 : _106;
            precise float _118 = 0.15915493667125701904296875f * _1364;
            float _1367 = _1319 ? (_118) : _106;
            precise float _119 = asfloat(heap_bab(_288).Load(min(((_1340 < _300) ? 1568u : _1340), 2147483584u))) + 1.0f;
            float _1368 = _1319 ? _119 : _110;
            float _120 = _1164 * _1363;
            bool _1369 = _1363 == 0.0f;
            float _121 = (-0.0f) - _1363;
            float _122 = _1168 * _121;
            float _1378 = _1319 ? clamp(_122, 0.0f, 1.0f) : _1168;
            precise float _123 = _1367 * _1368;
            float _1383 = _1319 ? (_123) : _106;
            float _124 = _1160 * _1363;
            uint _1390 = 1043878380u | asuint(_1383);
            float _125 = (-0.0f) - _1378;
            precise float _126 = mad(_90, mad(_84, _1142, _86), _1142) + (_1319 ? sqrt(_1319 ? (((_1390 & 2147483647u) == 0u) ? asfloat(_1390) : min(0.180000007152557373046875f, _1383)) : _106) : _1331);
            precise float _127 = 1.0f - (_1319 ? _126 : _106);
            bool _1418 = !_1319;
            demote_cond(_1418);
            SV_Target.x = asfloat(_1242);
            SV_Target.y = asfloat(_1243);
            SV_Target.z = asfloat(_1244);
            SV_Target.w = _1319 ? clamp(_127, 0.0f, 1.0f) : asfloat(_1156);
            demote_cond(_1418);
            SV_Target_1.x = _1319 ? mad(_1319 ? mad(_1160, _1363, _1319 ? (((0.0f <= (_1319 ? (((_1160 == 0.0f) || _1369) ? 0.0f : _124) : _110)) && _1319) ? _1378 : _125) : _1337) : _1337, 0.5f, 0.5f) : _109;
            SV_Target_1.y = _1319 ? mad(_1319 ? mad(_1164, _1363, _1319 ? (((0.0f <= (_1319 ? ((_1184 || _1369) ? 0.0f : _120) : _108)) && _1319) ? _1378 : _125) : _1168) : _1168, 0.5f, 0.5f) : _1336;
            SV_Target_1.z = _61;
            demote_cond(_1418);
            SV_Target_2.x = _76;
            SV_Target_2.y = _70;
            return;
        }
        _956 = _939;
    }
    else
    {
        _956 = _333;
    }
    demote_cond(!_956);
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FrontFacing = stage_input.gl_FrontFacing;
    TEXCOORD = stage_input.TEXCOORD;
    TEXCOORD_1 = stage_input.TEXCOORD_1;
    TEXCOORD_2 = stage_input.TEXCOORD_2;
    TEXCOORD_4 = stage_input.TEXCOORD_4;
    TEXCOORD_5 = stage_input.TEXCOORD_5;
    TEXCOORD_6 = stage_input.TEXCOORD_6;
    TEXCOORD_7 = stage_input.TEXCOORD_7;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.SV_Target = SV_Target;
    stage_output.SV_Target_1 = SV_Target_1;
    stage_output.SV_Target_2 = SV_Target_2;
    return stage_output;
}
