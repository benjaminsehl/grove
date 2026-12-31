#include <metal_stdlib>
using namespace metal;

struct PictureTile {
    uint2 corner;
    float side;
    float step;
};

/// Copies one tile of a picture to its place, smaller when the picture is.
kernel void layPictureTile(texture2d<float> tile [[texture(0)]],
                           texture2d<float, access::write> picture [[texture(1)]],
                           constant PictureTile &place [[buffer(0)]],
                           uint2 at [[thread_position_in_grid]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    uint2 target = place.corner + at;
    // The 10 bits sit at the top of 16, so the largest value comes out just under 1.
    float4 value = tile.sample(smooth, (float2(at) + 0.5) / place.side, level(0)) * (65535.0 / 65472.0);
    float grain = fract(52.9829189 * fract(dot(float2(target), float2(0.06711056, 0.00583715)))) - 0.5;
    picture.write(value + grain * place.step, target);
}
