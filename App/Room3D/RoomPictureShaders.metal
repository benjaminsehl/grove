#include <metal_stdlib>
using namespace metal;

struct PictureFrame {
    float4 forward, right, up;
    float4 white;   // white balance, then exposure
    float4 lights[8];
    int count;
    int doorways;
    int changed;       // how many layers have a part that looks different
    float moment;      // how far what is going on has come into view
    float4 box;        // left, top, width and height of that part
    float4 screen[3];  // a direction's place on the screen, then the red, green and blue light of white on it
    float4 glow;       // how strong the light of what is going on is
    float4 outside;    // clouds, fog, snow on the ground, and trees without leaves
    float4 falling;    // snow, rain, the time in seconds, and how bright the sky is
};

struct PictureFragment {
    float4 clip [[position]];
    float2 screen;
};

/// One triangle that covers the screen.
vertex PictureFragment pictureVertex(uint id [[vertex_id]]) {
    PictureFragment out;
    out.screen = float2(id & 1, id >> 1) * 4 - 1;
    out.clip = float4(out.screen, 0, 1);
    return out;
}

constexpr sampler around(filter::linear, s_address::repeat, t_address::clamp_to_edge);

/// A sharper way to enlarge a picture than a straight line between its pixels: Catmull-Rom, in five samples.
static float sharp(texture2d<float> picture, float2 at) {
    float2 size = float2(picture.get_width(), picture.get_height());
    float2 pixel = at * size, middle = floor(pixel - 0.5) + 0.5, f = pixel - middle;
    float2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f)), w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
    float2 w2 = f * (0.5 + f * (2.0 - 1.5 * f)), w3 = f * f * (-0.5 + 0.5 * f), w12 = w1 + w2;
    float2 before = (middle - 1.0) / size, between = (middle + w2 / w12) / size, after = (middle + 2.0) / size;
    float above = w12.x * w0.y, below = w12.x * w3.y, left = w0.x * w12.y, right = w3.x * w12.y, inside = w12.x * w12.y;
    float sum = picture.sample(around, between, level(0)).r * inside
        + picture.sample(around, float2(between.x, before.y), level(0)).r * above
        + picture.sample(around, float2(between.x, after.y), level(0)).r * below
        + picture.sample(around, float2(before.x, between.y), level(0)).r * left
        + picture.sample(around, float2(after.x, between.y), level(0)).r * right;
    return sum / (inside + above + below + left + right);
}

/// The light a layer holds. Brightness and color are on scales that double at even steps, from nothing to 64 times white.
static float3 light(texture2d<float> brightness, texture2d<float> color, float2 at) {
    float2 share = exp2(color.sample(around, at, level(0)).rg * 5.5 - 3.5);
    float green = max((1.0 - 0.2126 * share.x - 0.0722 * share.y) / 0.7152, 0.0);
    return max(exp2(sharp(brightness, at) * 20.0 - 14.0) - exp2(-14.0), 0.0) * float3(share.x, green, share.y);
}

static float3 film(float3 x) {
    return (x * (0.22 * x + 0.03) + 0.0024) / (x * (0.22 * x + 0.30) + 0.06) - 0.04;
}

static float3 shown(float3 light) {
    float3 x = saturate(film(light) / film(float3(7.0)));
    x = select(1.055 * pow(x, float3(1.0 / 2.4)) - 0.055, x * 12.92, x < 0.0031308);
    return x + 0.36 * (x * x * (3.0 - 2.0 * x) - x);
}

/// The light in the room beyond the nearest doorway. Each has four sides that face inward. It isn't cut off at the sides,
/// because that light also falls on this side of the opening. The layer is black everywhere else.
static float3 beyond(float3 ray, constant float4 *sides, int doorways) {
    float nearest = -2;
    float3 light = 0;
    for (int door = 0; door < doorways; door++) {
        constant float4 *side = sides + door * 4;
        float inside = min(min(dot(ray, side[0].xyz), dot(ray, side[1].xyz)), min(dot(ray, side[2].xyz), dot(ray, side[3].xyz)));
        if (inside > nearest) {
            nearest = inside;
            light = float3(side[0].w, side[1].w, side[2].w);
        }
    }
    return light;
}

/// The film on the room's screen: how much of this direction it covers, and its picture there.
static float4 screened(texture2d<float> film, constant float4 *screen, float3 ray) {
    constexpr sampler smooth(filter::linear, mip_filter::linear, address::clamp_to_edge);
    float3 place = float3(dot(ray, screen[0].xyz), dot(ray, screen[1].xyz), dot(ray, screen[2].xyz));
    float2 at = place.xy / max(place.z, 1e-4);
    // A film fills the screen. A tall poster is shown whole, with black beside it.
    float shape = float(film.get_width()) / float(film.get_height()) * 9.0 / 16.0;
    bool isTall = shape < 0.7;
    float2 inside = (at - 0.5) * (isTall ? float2(1.0 / shape, 1.0) : float2(min(1.0 / shape, 1.0), min(shape, 1.0))) + 0.5;
    float2 edge = min(at, 1.0 - at) / max(fwidth(at), 1e-5) + 0.5;
    float cover = place.z > 1e-4 ? saturate(edge.x) * saturate(edge.y) : 0.0;
    float3 color = film.sample(smooth, inside).rgb;
    return float4(isTall && abs(inside.x - 0.5) > 0.5 ? float3(0.0) : color, cover);
}

static float2 chance(float2 cell) {
    float3 p = fract(float3(cell.x, cell.y, cell.x) * float3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yzx + 33.33);
    return fract(float2((p.x + p.y) * p.z, (p.x + p.z) * p.y));
}

/// How much of a direction is covered by snow that falls, in three distances.
static float flakes(float2 at, float time) {
    float cover = 0;
    for (int layer = 0; layer < 3; layer++) {
        float depth = layer + 1.0;
        float2 place = at * 32.0 * depth;
        place += float2(sin(time * 0.7 + at.y * 5.0 + depth * 2.0) * 0.35 + time * 0.5, time * 7.0) + depth * 17.3;
        float2 cell = floor(place), luck = chance(cell);
        float size = 0.07 + 0.09 * luck.y;
        cover += smoothstep(size, size * 0.4, length(fract(place) - 0.2 - 0.6 * luck)) * step(0.35, fract(luck.x * 7.0)) * (1.1 - 0.2 * depth);
    }
    return saturate(cover);
}

/// The same for rain, which is too fast to be more than a line.
static float drops(float2 at, float time, float amount) {
    float cover = 0;
    for (int layer = 0; layer < 2; layer++) {
        float depth = layer + 1.0;
        float2 place = float2((at.x + at.y * 0.06) * 110.0 * depth, at.y * 5.0 * depth);
        float column = floor(place.x);
        place.y += time * (11.0 + 4.0 * chance(float2(column, depth)).x) + chance(float2(depth, column)).y * 9.0;
        float2 luck = chance(float2(column, floor(place.y)) + depth * 31.0), part = fract(place);
        float line = smoothstep(0.12, 0.02, abs(part.x - 0.2 - 0.6 * luck.x)) * smoothstep(0.0, 0.25, part.y) * smoothstep(0.6, 0.35, part.y);
        cover += line * step(luck.y, 0.2 + 0.4 * amount);
    }
    return saturate(cover) * (0.11 + 0.09 * amount);
}

/// What someone sees through a window: the garden of the picture, which was drawn on a clear summer day, in today's weather.
static float3 weathered(float3 light, float3 ray, float4 outside, float4 falling) {
    float3 eye = float3(0.2126, 0.7152, 0.0722);
    float sky = falling.w, below = smoothstep(0.03, -0.1, ray.z);
    float bright = dot(light, eye);
    float green = saturate((light.g - max(light.r, light.b)) / max(bright, 1e-4) * 5.0);
    light = mix(light, bright * float3(1.16, 0.98, 0.78), green * outside.w * 0.75);
    light = mix(light, bright * float3(0.97, 1.0, 1.04), outside.x * 0.7 * (1.0 - below));
    // Snow lies on the ground, and a little on everything that sticks out.
    float3 snow = sky * float3(0.92, 0.97, 1.05) * (0.45 + 0.4 * saturate(bright / (sky * 0.3)));
    light = mix(light, snow, outside.z * mix(0.12, 0.88, below));
    light = mix(light, float3(sky * 0.6), outside.y * 0.75);
    float2 at = float2(atan2(ray.x, ray.y), ray.z / max(length(ray.xy), 1e-3));
    if (falling.x > 0) light = mix(light, float3(sky * 1.1), flakes(at, falling.z) * 0.85 * falling.x);
    if (falling.y > 0) light = mix(light, float3(sky * 0.95), drops(at, falling.z, falling.y));
    return light;
}

fragment float4 pictureFragment(PictureFragment in [[stage_in]],
                                constant PictureFrame &frame [[buffer(0)]],
                                constant float4 *sides [[buffer(1)]],
                                array<texture2d<float>, 9> brightness [[texture(0)]],
                                array<texture2d<float>, 9> color [[texture(9)]],
                                array<texture2d<float>, 5> changedBrightness [[texture(18)]],
                                array<texture2d<float>, 5> changedColor [[texture(23)]],
                                texture2d<float> film [[texture(28)]],
                                texture2d<float> air [[texture(29)]]) {
    float3 ray = normalize(frame.forward.xyz + frame.right.xyz * in.screen.x + frame.up.xyz * in.screen.y);
    float2 at = float2(0.5 + atan2(ray.x, ray.y) / (2 * M_PI_F), 0.5 - asin(clamp(ray.z, -1.0, 1.0)) / M_PI_F);

    // The part that looks different fades into the rest at its edges. A film is only looked up here, because it has
    // smaller copies, which need the pixels next to each other.
    float2 within = (at - frame.box.xy) / max(frame.box.zw, 1e-5);
    float2 rim = smoothstep(0.0, 0.02, min(within, 1.0 - within));
    float part = frame.changed > 0 ? rim.x * rim.y * frame.moment : 0.0;
    float4 shows = screened(film, frame.screen, ray);

    // The sky darkens faster than the room at dusk, so windows don't glow at night.
    float3 first = frame.lights[0].rgb;
    float dusk = clamp(1.0 - max3(first.r, first.g, first.b) / 0.05, 0.0, 1.0);
    float3 day = light(brightness[0], color[0], at);
    if (part > 0) day = mix(day, light(changedBrightness[1], changedColor[1], within), part);
    float window = frame.falling.w > 0 ? air.sample(around, at, level(0)).r : 0.0;
    if (window > 0) day = mix(day, weathered(day, ray, frame.outside, frame.falling), window);
    float3 total = day * first / (1.0 + day * 0.6 * dusk);
    for (int i = 1; i < frame.count; i++) {
        float3 strength = frame.lights[i].rgb;
        if (any(strength > 0)) {
            float3 layer = light(brightness[i], color[i], at);
            if (part > 0 && i < frame.changed) layer = mix(layer, light(changedBrightness[i + 1], changedColor[i + 1], within), part);
            total += layer * strength;
        }
    }
    if (frame.moment > 0) {
        float3 glow = 0;
        if (any(frame.glow.rgb > 0)) glow = light(changedBrightness[0], changedColor[0], at) * frame.glow.rgb * frame.moment;
        float3 white = float3(frame.screen[0].w, frame.screen[1].w, frame.screen[2].w);
        // The smallest copy of the film is its average, which is what lights the room.
        if (any(white > 0)) {
            // The lamps leave less light on the screen than on a wall, as an eye sees it, so the film keeps its blacks.
            total *= 1.0 - 0.7 * shows.a * frame.moment;
            constexpr sampler average(filter::linear, mip_filter::nearest);
            glow = glow * film.sample(average, float2(0.5), level(16)).rgb + shows.rgb * shows.a * white * frame.moment;
        }
        total += glow;
    }
    // The last layer holds the light of the rooms beyond the doorways.
    float3 through = beyond(ray, sides, frame.doorways);
    if (any(through > 0)) total += light(brightness[8], color[8], at) * through;
    float corner = 1 - 0.08 * dot(in.screen, in.screen);
    float3 result = shown(total * frame.white.rgb * frame.white.a * 1.6 * corner);
    float grain = fract(sin(dot(in.clip.xy, float2(12.9898, 78.233))) * 43758.5453) - 0.5;
    return float4(result + grain * 0.012 * (1 - result * 0.7), 1);
}
