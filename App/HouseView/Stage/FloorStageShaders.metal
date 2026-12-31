#include <metal_stdlib>
using namespace metal;

// MARK: - Textures

/// A print keeps how bright each dot is, and its color at half the size, as a photo does. That takes little more than half
/// the memory, and an eye sees no difference.
struct Picture {
    texture2d<half> brightness, color, solidity;
    float2 size;
};

/// The color of a floor's picture. There is nothing around it.
static half4 seen(Picture picture, float2 at) {
    constexpr sampler smooth(filter::linear, address::clamp_to_zero), edge(filter::linear, address::clamp_to_edge);
    const float2 place = at / picture.size;
    const half light = picture.brightness.sample(smooth, place).r, solid = picture.solidity.sample(smooth, place).r;
    const half2 color = picture.color.sample(edge, place).rg - half(128.0 / 255);
    const half3 shown = light + half3(1.402h * color.y, -0.344136h * color.x - 0.714136h * color.y, 1.772h * color.x);
    return half4(clamp(shown, half3(0), half3(solid)), solid);
}

struct Heights {
    texture2d<half> tops, reach;
    float2 size;
};

static half4 look(Heights heights, float2 at) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    const float2 place = at / heights.size;
    return half4(heights.tops.sample(smooth, place).rg, heights.reach.sample(smooth, place).r, 1);
}

// MARK: - Growth

// Every floor's picture is from one camera, so they line up to the pixel. That makes it possible to work out where a
// wall's top is seen while the wall is lower than in the picture.
//
// lens:    where the middle of the camera's view is in the picture, points for each metre, and how far away the camera is
// rise:    the height of the cut through the floor below, of the cut through this one, and of this floor, then the share
// tilt:    how the camera looks down, as a cosine and a sine
// heights: red is how high everything is between the two cuts, green is where walls are cut, and blue is how much
//          of the way to the floor above those walls go. It is lower for the garage than for any room, and 0 for the garden.

/// How high the house has grown at a point of the picture that is this high itself. The back is ahead of the front, so the
/// growth follows a finger down the screen. The house reaches from 4.5 metres above the middle to 9 below. A wall grows at one pace from its foot to its top.
static float grown(float y, float height, float4 lens, float4 rise, float2 tilt) {
    float toFront = clamp(((y - lens.y) / lens.z + height * tilt.x + 4.5) / 13.5, 0.0, 1.0);
    return mix(rise.x, rise.y, clamp(rise.w * 2 - toFront, 0.0, 1.0));
}

/// Where the picture shows the point that is seen here once it is this much lower.
static float2 before(float2 at, float lower, float4 lens, float2 tilt) {
    float2 metres = (at - lens.xy) / lens.z;
    return lens.xy + float2(metres.x, metres.y - lower * tilt.x) * ((lens.w + lower * tilt.y) / lens.w) * lens.z;
}

static bool isOutside(half4 there) { return there.b < 0.18; }

/// How much of the garden's new light has come: a taller house has a longer shadow.
static float relit(float y, float4 lens, float4 rise, float2 tilt) {
    return (grown(y, rise.x, lens, rise, tilt) - rise.x) / (rise.y - rise.x);
}

/// What is left of a garden while the same one in another light comes over it. Where both fade out, they must not add up.
static half givesWay(half alpha, float light) { return half((1 - light) / max(1 - float(alpha) * light, 0.001f)); }

static float arrived(float grown, float floor) { return smoothstep(0.0, 0.5, grown - floor); }

/// A floor without walls or furniture, which arrives from the back to the front.
static half4 floorArrives(float2 at, half4 color, float4 lens, float4 rise, float2 tilt) {
    return color * half(arrived(grown(at.y, rise.z, lens, rise, tilt), rise.z));
}

/// The ground around a floor that lies in it.
static half4 groundGivesWay(float2 at, half4 color, float4 lens, float4 rise, float2 tilt) {
    return color * givesWay(color.a, relit(at.y, lens, rise, tilt));
}

/// The upper floor. What is higher than the house has grown isn't there yet, and the dark tops ride up on the walls.
static half4 wallsRise(float2 at, Picture picture, float4 lens, float4 rise, float2 tilt, float buries, Heights heights) {
    half4 here = look(heights, at);
    // Above a floor in the ground, the garden and the garage are already there, and only fall into the shadow of the house.
    if (buries > 0 && isOutside(here)) { return seen(picture, at) * half(relit(at.y, lens, rise, tilt)); }
    if (grown(at.y, rise.y, lens, rise, tilt) >= rise.y) { return seen(picture, at); }
    // What was there before only gets the light of the taller house.
    if (buries == 0 && (here.b < 0.07 || here.r <= 0)) { return seen(picture, at) * half(relit(at.y, lens, rise, tilt)); }
    float height = mix(rise.x, rise.y, float(here.r)), now = grown(at.y, height, lens, rise, tilt);
    // All of a bed or a table would be there at once, so what lies flat takes longer than the face of a wall.
    float slope = abs(look(heights, at + float2(0, 3)).r - here.r) * (rise.y - rise.x) * lens.z * tilt.x / 3;
    float soft = mix(0.6, 0.05, saturate(slope * 2));
    float shown = abs(height - rise.z) < 0.2 ? arrived(now, rise.z) : smoothstep(-soft, 0.0, now - height);
    if (now < rise.y - 0.02) { shown *= 1 - float(here.g); }
    half4 color = shown > 0 ? seen(picture, at) * half(shown) : half4(0);

    // The growth differs along the screen, so the height that a top has here takes a few steps to find.
    float2 from = at;
    float top = now;
    for (int i = 0; i < 4; i++) {
        top = grown(from.y, rise.y, lens, rise, tilt);
        from = before(at, rise.y - top, lens, tilt);
    }
    half4 there = look(heights, from);
    float cap = buries > 0 && isOutside(there) ? 0 : there.g * saturate((top - rise.z) / 0.2);
    return cap > 0 ? mix(color, seen(picture, from), half(cap)) : color;
}

/// The lower floor. Its cut walls reach up to the floor that is coming, with their own faces drawn out.
static half4 wallsReachUp(float2 at, Picture picture, float4 lens, float4 rise, float2 tilt, float buries, Heights heights) {
    half4 color = seen(picture, at);
    // What is seen here is no closer than this, so nothing has grown yet.
    if (grown(at.y, rise.x, lens, rise, tilt) <= rise.x) { return color; }
    if (look(heights, at).b < 0.07 && buries == 0) {
        color *= givesWay(color.a, relit(at.y, lens, rise, tilt));
    }

    const int steps = 12;
    float stride = (rise.z - rise.x) / steps, face = 0, highest = rise.x;
    bool isWall = false;
    for (int i = 1; i <= steps; i++) {
        float height = rise.x + stride * i;
        float2 from = before(at, rise.x - height, lens, tilt);
        if (grown(from.y, rise.x, lens, rise, tilt) < height) { continue; }
        half4 there = look(heights, from);
        if (height > mix(rise.x, rise.z, float(there.b)) + 0.01) { continue; }
        float covered = there.g;
        if (covered > 0.5) {
            highest = height;
            isWall = true;
        }
        face = max(face, covered);
    }
    if (isWall) {
        // The exact edge of the wall, and its face right under the cut.
        float reach = stride;
        for (int i = 0; i < 5; i++) {
            reach /= 2;
            if (look(heights, before(at, rise.x - highest - reach, lens, tilt)).g > 0.5) { highest += reach; }
        }
        color = mix(color, seen(picture, before(at, rise.x - highest - 0.08, lens, tilt)), half(face));
    }
    float2 from = at;
    float top = rise.x;
    for (int i = 0; i < 4; i++) {
        top = min(grown(from.y, rise.x, lens, rise, tilt), mix(rise.x, rise.z, float(look(heights, from).b)));
        from = before(at, rise.x - top, lens, tilt);
    }
    float cap = top > rise.x ? float(look(heights, from).g) : 0;
    return cap > 0 ? mix(color, seen(picture, from), half(cap)) : color;
}

// MARK: - Drawing

/// Where a picture goes, from 0 to 1 across the canvas, and its size in the units that `at` counts in.
struct SheetPlace {
    float4 frame;
    float2 size;
};

/// A moment of the growth. Matches `FloorCanvasView.Moment`.
struct SheetMoment {
    float4 lens, rise;
    float2 tilt, size;
    float buries;
};

struct SheetDot {
    float4 position [[position]];
    float2 at;
};

vertex SheetDot sheetVertex(uint corner [[vertex_id]], constant SheetPlace &place [[buffer(0)]]) {
    const float2 share = float2(corner & 1, corner >> 1), spot = place.frame.xy + share * place.frame.zw;
    return { float4(spot.x * 2 - 1, 1 - spot.y * 2, 0, 1), share * place.size };
}

/// The textures of a print.
#define PRINT texture2d<half> brightness [[texture(0)]], texture2d<half> color [[texture(1)]], texture2d<half> solidity [[texture(2)]]
#define HEIGHTS texture2d<half> tops [[texture(3)]], texture2d<half> reach [[texture(4)]]

fragment half4 floorArrivesFragment(SheetDot dot [[stage_in]], constant SheetMoment &now [[buffer(0)]], PRINT) {
    const Picture picture = { brightness, color, solidity, now.size };
    return floorArrives(dot.at, seen(picture, dot.at), now.lens, now.rise, now.tilt);
}

fragment half4 groundGivesWayFragment(SheetDot dot [[stage_in]], constant SheetMoment &now [[buffer(0)]], PRINT) {
    const Picture picture = { brightness, color, solidity, now.size };
    return groundGivesWay(dot.at, seen(picture, dot.at), now.lens, now.rise, now.tilt);
}

fragment half4 wallsRiseFragment(SheetDot dot [[stage_in]], constant SheetMoment &now [[buffer(0)]], PRINT, HEIGHTS) {
    const Picture picture = { brightness, color, solidity, now.size };
    return wallsRise(dot.at, picture, now.lens, now.rise, now.tilt, now.buries, Heights { tops, reach, now.size });
}

fragment half4 wallsReachUpFragment(SheetDot dot [[stage_in]], constant SheetMoment &now [[buffer(0)]], PRINT, HEIGHTS) {
    const Picture picture = { brightness, color, solidity, now.size };
    return wallsReachUp(dot.at, picture, now.lens, now.rise, now.tilt, now.buries, Heights { tops, reach, now.size });
}

// MARK: - Printing

static half4 part(texture2d<half> picture, float2 at) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    return picture.sample(smooth, at);
}

/// A part of a floor's picture on its way into the print.
fragment half4 stampFragment(SheetDot dot [[stage_in]], constant float4 &light [[buffer(0)]], texture2d<half> picture [[texture(0)]]) {
    return part(picture, dot.at) * half4(light);
}

fragment half4 shadeFragment(constant float4 &color [[buffer(0)]]) { return half4(color); }

// Take a finished picture apart. `seen` and `look` put it together again.

fragment half brightnessFragment(SheetDot spot [[stage_in]], texture2d<half> picture [[texture(0)]]) {
    return dot(part(picture, spot.at).rgb, half3(0.299, 0.587, 0.114));
}

fragment half2 colorFragment(SheetDot spot [[stage_in]], texture2d<half> picture [[texture(0)]]) {
    const half3 color = part(picture, spot.at).rgb;
    return half(128.0 / 255) + half2(dot(color, half3(-0.168736, -0.331264, 0.5)), dot(color, half3(0.5, -0.418688, -0.081312)));
}

fragment half solidityFragment(SheetDot spot [[stage_in]], texture2d<half> picture [[texture(0)]]) { return part(picture, spot.at).a; }

fragment half2 topsFragment(SheetDot spot [[stage_in]], texture2d<half> picture [[texture(0)]]) { return part(picture, spot.at).rg; }

fragment half reachFragment(SheetDot spot [[stage_in]], texture2d<half> picture [[texture(0)]]) { return part(picture, spot.at).b; }
