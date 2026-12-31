#include <metal_stdlib>
using namespace metal;

/// Matches `Frame` in HouseReliefRenderer.swift.
struct ReliefFrame {
    float4 eye, forward, right, up;   // the view now
    float4 lens;                      // its reach, then its shift
    float4 from, ahead, across, above; // the camera that took the picture; ahead also holds its focal length
    float4 place;                     // the picture in metres from that camera's middle
    float2 depths;                    // the nearest and farthest depth in the file
};

struct ReliefPoint {
    float4 clip [[position]];
    float2 at;
    float isHouse;
};

/// Two triangles for each cell of the depth picture, put back where they were in the house.
vertex ReliefPoint reliefVertex(uint id [[vertex_id]], constant ReliefFrame &frame [[buffer(0)]],
                                texture2d<float> depths [[texture(0)]]) {
    const uint2 corners[6] = {uint2(0, 0), uint2(1, 0), uint2(0, 1), uint2(1, 0), uint2(1, 1), uint2(0, 1)};
    uint2 size = uint2(depths.get_width(), depths.get_height());
    uint2 cell = uint2(id / 6 % (size.x - 1), id / 6 / (size.x - 1)) + corners[id % 6];
    float2 stored = depths.read(cell).rg;
    float share = (stored.r * 65280 + stored.g * 255) / 65535;

    ReliefPoint out;
    // It has every third pixel of the picture.
    out.at = (float2(cell) + 1.0 / 6) / float2(size);
    out.isHouse = share < 0.99 ? 1 : 0;
    float2 metres = (frame.place.xy + frame.place.zw * out.at) / frame.ahead.w;
    float3 ray = frame.ahead.xyz + frame.across.xyz * metres.x - frame.above.xyz * metres.y;
    float3 from = frame.from.xyz + ray * mix(frame.depths.x, frame.depths.y, share) - frame.eye.xyz;
    float away = dot(from, frame.forward.xyz);
    float2 screen = float2(dot(from, frame.right.xyz), dot(from, frame.up.xyz)) * frame.lens.xy + frame.lens.zw * away;
    out.clip = float4(screen, 0.05, away);
    return out;
}

fragment float4 reliefFragment(ReliefPoint in [[stage_in]], texture2d<float> picture [[texture(0)]]) {
    constexpr sampler smooth(filter::linear, mip_filter::linear, address::clamp_to_edge);
    if (in.isHouse < 0.5) discard_fragment();
    return float4(picture.sample(smooth, in.at).rgb, 1);
}
