#include <metal_stdlib>
using namespace metal;

/// How much of the sky and of each sun there is, as red, green and blue.
struct FloorLight {
    float4 sky, morning, noon, evening;
};

/// The pictures hold the square root of the light, for more steps in the dark. White is twice the light of a gray day.
static float3 light(float3 stored) { return stored * stored * 2; }

/// Turns light into the colors of a photo, the same way as the scripts that made the light of the lamps.
static float3 toned(float3 light) {
    const float3x3 mixing = float3x3(float3(0.90, 0.04, 0.03), float3(0.07, 0.92, 0.09), float3(0.03, 0.04, 0.88));
    const float3 y = mixing * light * 0.82;
    const float3 shown = saturate(y * (2.51 * y + 0.03) / (y * (2.43 * y + 0.59) + 0.14));
    const float3 color = saturate(mix(float3(dot(shown, float3(0.21, 0.72, 0.07))), shown, 1.02));
    return select(1.055 * pow(max(color, 1e-9), 1 / 2.4) - 0.055, 12.92 * color, color <= 0.0031308);
}

/// Each dot in memory is blue, green, red and how solid it is.
static float3 stored(uchar4 dot) { return float3(dot.zyx) / 255; }

kernel void mixFloor(
    constant FloorLight &now [[buffer(0)]], device const uchar4 *sky [[buffer(1)]], device const uchar4 *morning [[buffer(2)]],
    device const uchar4 *noon [[buffer(3)]], device const uchar4 *evening [[buffer(4)]], device uchar4 *result [[buffer(5)]],
    uint place [[thread_position_in_grid]]
) {
    const float solid = float(sky[place].w) / 255;
    if (solid == 0) {
        result[place] = uchar4(0);
        return;
    }
    const float3 sum = light(stored(sky[place]) / solid) * now.sky.rgb + light(stored(morning[place])) * now.morning.rgb
        + light(stored(noon[place])) * now.noon.rgb + light(stored(evening[place])) * now.evening.rgb;
    result[place] = uchar4(round(float4(toned(sum).bgr, 1) * solid * 255));
}
