#include <metal_stdlib>
using namespace metal;

// The outside of the house. Its light was worked out ahead of time, with that of the sky, the sun and the lamps apart, so
// any time of day is only a mix of the three.

/// Matches `HouseModelRenderer.Frame`.
struct HouseFrame {
    float4x4 view;
    float4 eye;
    float4 sky, sun, lamps;   // how much of each there is; `lamps.w` is how lit the lamps themselves look
    float4 ground;            // its middle, then how wide it is
    float4 car;               // where it stands, which way it faces, and 1 if it is there
    float4 lot[4];            // the corners of the property
    float4 back;              // the color that the edges fade into
    float glow;               // the size of a lamp's glow
};

/// Matches `HouseModelRenderer.Piece`.
struct HousePiece {
    float4x4 place;
    float isSmooth;
};

constexpr sampler tiled(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(8));
constexpr sampler once(filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(8));

static float3 lit(float3 light, constant HouseFrame &frame) {
    light *= light;
    return light.x * 1.2 * frame.sky.rgb + light.y * 4.0 * frame.sun.rgb + light.z * 4.0 * frame.lamps.rgb;
}

static float3 fromScreen(float3 color) { return color * color * (color * 0.305 + 0.695); }

/// From light to what a screen shows, softly at the bright end.
static float3 toned(float3 light) {
    float3 y = max(light, float3(0));
    y = mix(float3(dot(y, float3(0.25, 0.6, 0.15))), y, 0.8) * 0.92;
    y = saturate((y * (2.35 * y + 0.10)) / (y * (2.35 * y + 0.60) + 0.16));
    return select(1.055 * pow(y, float3(1 / 2.4)) - 0.055, 12.92 * y, y < 0.0031308);
}

/// The sky that glass and paint mirror.
static float3 mirrored(float3 ray, constant HouseFrame &frame) {
    float height = saturate(ray.z);
    float3 color = mix(float3(0.80, 0.86, 0.95), float3(0.42, 0.60, 0.95), pow(height, 0.6));
    return color * frame.sky.rgb * 0.8 * mix(0.25, 1.0, smoothstep(-0.25, 0.1, ray.z));
}

static float grain(float2 at) { return fract(sin(dot(at, float2(127.1, 311.7))) * 43758.5453); }

static float patches(float2 at) {
    float2 corner = floor(at), f = fract(at);
    f = f * f * (3 - 2 * f);
    return mix(mix(grain(corner), grain(corner + float2(1, 0)), f.x), mix(grain(corner + float2(0, 1)), grain(corner + 1), f.x), f.y);
}

static float3 saturated(float3 color, float amount) { return mix(float3(dot(color, float3(0.3, 0.55, 0.15))), color, amount); }

// MARK: House and car

struct SolidPoint {
    float4 clip [[position]];
    float3 world;
    float3 normal;
    float2 baked;
    float2 tile;
    int kind [[flat]];
};

vertex SolidPoint houseSolidVertex(
    uint id [[vertex_id]],
    const device packed_float3 *points [[buffer(0)]], const device ushort2 *baked [[buffer(1)]],
    const device packed_float2 *tiles [[buffer(2)]], const device uchar *kinds [[buffer(3)]],
    const device packed_char4 *normals [[buffer(4)]],
    constant HouseFrame &frame [[buffer(5)]], constant HousePiece &piece [[buffer(6)]]
) {
    SolidPoint out;
    float4 world = piece.place * float4(float3(points[id]), 1);
    out.world = world.xyz;
    out.normal = piece.isSmooth > 0.5 ? (piece.place * float4(float3(char4(normals[id]).xyz) / 127, 0)).xyz : float3(0);
    out.baked = float2(baked[id]) / 65535;
    out.tile = float2(tiles[id]);
    out.kind = kinds[id];
    out.clip = frame.view * world;
    return out;
}

fragment float4 houseSolidFragment(
    SolidPoint in [[stage_in]], constant HouseFrame &frame [[buffer(5)]], constant HousePiece &piece [[buffer(6)]],
    texture2d<float> color [[texture(0)]], texture2d<float> light [[texture(1)]],
    texture2d<float> brick [[texture(2)]], texture2d<float> slate [[texture(3)]]
) {
    float3 toEye = normalize(frame.eye.xyz - in.world);
    float3 normal = piece.isSmooth > 0.5 ? normalize(in.normal) : normalize(cross(dfdx(in.world), dfdy(in.world)));
    if (dot(normal, toEye) < 0) normal = -normal;
    float mottle = 0.88 + 0.144 * patches(in.tile * 1.6 + 3) + 0.12 * patches(in.tile * 6);
    float3 brickColor = fromScreen(brick.sample(tiled, in.tile).rgb), slateColor = fromScreen(slate.sample(tiled, in.tile).rgb);
    float3 own;
    switch (in.kind) {
        case 1: own = saturated(brickColor, 0.85) * float3(0.98, 0.75, 0.70) * mottle; break;
        case 2: own = saturated(brickColor, 0.8) * float3(1.22, 0.90, 0.83) * mottle; break;
        case 3: own = saturated(brickColor, 0.5) * float3(0.42, 0.36, 0.36) * mottle; break;
        case 4: own = saturated(slateColor, 0.5) * float3(0.66, 0.70, 0.76) * mottle; break;
        default: own = fromScreen(color.sample(once, in.baked).rgb);
    }
    float3 out = own * lit(light.sample(once, in.baked).rgb, frame);
    float lamp = frame.lamps.w;
    if (in.kind == 5) out = float3(1, 0.62, 0.30) * (0.25 + lamp * 5);
    if (in.kind == 6 || in.kind == 7) {
        bool isPaint = in.kind == 7;
        float shine = 0.04 + 0.96 * pow(1 - max(dot(normal, toEye), 0.0), 5.0);
        float3 sky = mirrored(reflect(-toEye, normal), frame);
        if (isPaint) sky = saturated(sky, 0.35);
        out += sky * (isPaint ? shine * 0.55 + 0.012 : shine + 0.05);
        // Somebody is home.
        if (!isPaint) out += float3(1, 0.60, 0.28) * lamp * 0.07;
    }
    return float4(toned(out), 1);
}

// MARK: Ground

struct GroundPoint {
    float4 clip [[position]];
    float3 world;
};

vertex GroundPoint houseGroundVertex(uint id [[vertex_id]], const device packed_float3 *points [[buffer(0)]], constant HouseFrame &frame [[buffer(5)]]) {
    GroundPoint out;
    out.world = float3(points[id]);
    out.clip = frame.view * float4(out.world, 1);
    return out;
}

static float2 onGround(float2 world, constant HouseFrame &frame) {
    float2 at = (world - frame.ground.xy) / frame.ground.z;
    return float2(at.x + 0.5, 0.5 - at.y);
}

/// How far a point is outside the property. Inside it is below 0.
static float beyond(float2 at, constant HouseFrame &frame) {
    float nearest = 1e9, side = 1;
    for (int i = 0, j = 3; i < 4; j = i, i++) {
        float2 edge = frame.lot[j].xy - frame.lot[i].xy, to = at - frame.lot[i].xy;
        float2 away = to - edge * saturate(dot(to, edge) / dot(edge, edge));
        nearest = min(nearest, dot(away, away));
        bool3 crosses(at.y >= frame.lot[i].y, at.y < frame.lot[j].y, edge.x * to.y > edge.y * to.x);
        if (all(crosses) || !any(crosses)) side = -side;
    }
    return side * sqrt(nearest);
}

fragment float4 houseGroundFragment(
    GroundPoint in [[stage_in]], constant HouseFrame &frame [[buffer(5)]],
    texture2d<float> color [[texture(0)]], texture2d<float> light [[texture(1)]]
) {
    float2 at = onGround(in.world.xy, frame);
    float3 falling = light.sample(once, at).rgb;
    if (frame.car.w > 0) {
        // The shadow right under the car.
        float2 to = in.world.xy - frame.car.xy;
        float s = sin(frame.car.z), c = cos(frame.car.z);
        float2 out = abs(float2(to.x * c + to.y * s, to.y * c - to.x * s)) - float2(2.25, 0.82);
        falling *= mix(0.18, 1.0, smoothstep(-0.45, 0.75, length(max(out, float2(0))) + min(max(out.x, out.y), 0.0)));
    }
    float3 own = fromScreen(color.sample(once, at).rgb);
    own *= mix(float3(1), float3(0.60, 0.72, 0.80), smoothstep(1.35, 2.2, own.g / (own.b + 0.004)));
    return float4(mix(toned(own * lit(falling, frame)), frame.back.rgb, smoothstep(-1.0, 6.5, beyond(in.world.xy, frame))), 1);
}

// MARK: Trees and bushes

struct LeafPoint {
    float4 clip [[position]];
    float3 normal;
    float3 light;
    float2 at;
    float shade;
};

/// Where a plant stands, how it is turned and how large it is.
struct Plant {
    packed_float3 place;
    float turn;
    float size;
};

vertex LeafPoint houseLeafVertex(
    uint id [[vertex_id]], uint which [[instance_id]],
    const device packed_float3 *points [[buffer(0)]], const device packed_char4 *normals [[buffer(1)]],
    const device ushort2 *places [[buffer(2)]], const device uchar *shades [[buffer(3)]], const device Plant *plants [[buffer(4)]],
    constant HouseFrame &frame [[buffer(5)]], texture2d<float> light [[texture(0)]]
) {
    Plant plant = plants[which];
    float s = sin(plant.turn), c = cos(plant.turn);
    float3x3 turn(float3(c, s, 0), float3(-s, c, 0), float3(0, 0, 1));
    float3 world = float3(plant.place) + turn * float3(points[id]) * plant.size;
    LeafPoint out;
    out.normal = turn * float3(char4(normals[id]).xyz) / 127;
    out.at = float2(places[id]) / 65535;
    out.shade = float(shades[id]) / 255;
    // Low leaves are as lit as the ground below them, high ones stand in the open.
    float3 low = light.sample(once, onGround(world.xy, frame), level(3)).rgb;
    out.light = mix(low, float3(max(low.x, 0.8), max(low.y, 0.62), low.z * 0.6), saturate((world.z - plant.place[2]) / 2));
    out.clip = frame.view * float4(world, 1);
    return out;
}

fragment float4 houseLeafFragment(
    LeafPoint in [[stage_in]], constant HouseFrame &frame [[buffer(5)]],
    texture2d<float> color [[texture(0)]], texture2d<float> shape [[texture(1)]]
) {
    if (shape.sample(once, in.at).r < 0.38) discard_fragment();
    float3 light = in.light;
    light.y *= sqrt(0.28 + 0.72 * max(dot(normalize(in.normal), float3(-0.669, -0.324, 0.669)), 0.0));
    light *= sqrt(in.shade);
    // The second quarter of the picture has the firs, which are darker.
    float3 tint = in.at.x > 0.25 && in.at.x < 0.5 ? float3(0.34, 0.42, 0.40) : float3(0.62, 0.70, 0.62);
    return float4(toned(fromScreen(color.sample(once, in.at).rgb) * tint * lit(light, frame)), 1);
}

// MARK: The glow around lamps

struct GlowPoint {
    float4 clip [[position]];
    float size [[point_size]];
};

vertex GlowPoint houseGlowVertex(uint id [[vertex_id]], const device packed_float3 *lamps [[buffer(0)]], constant HouseFrame &frame [[buffer(5)]]) {
    float3 lamp = float3(lamps[id]);
    GlowPoint out;
    // A little closer than the lamp, so its own glass doesn't cut into the glow.
    out.clip = frame.view * float4(lamp + normalize(frame.eye.xyz - lamp) * 0.45, 1);
    out.size = frame.glow / out.clip.w;
    return out;
}

fragment float4 houseGlowFragment(float2 at [[point_coord]], constant HouseFrame &frame [[buffer(5)]]) {
    float near = max(0.0, 1 - length(at - 0.5) * 2);
    return float4(float3(1, 0.60, 0.26) * near * near * near * frame.lamps.w * 0.62, 0);
}
