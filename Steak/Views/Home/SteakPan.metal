#include <metal_stdlib>
using namespace metal;

// The Home steak in its pan: two signed distance fields, ray marched and shaded as a cartoon sticker.
// Units: the pan radius is about 1.4, y points up. `PanUniforms` mirrors the Swift struct in SteakPan.swift.

struct PanUniforms {
    float3x3 steakRotation;
    float3x3 panRotation;
    float4 steakPosition;
    float4 panPosition;
    float4 meat;    // cooking of the +y face, cooking of the -y face, bend, squash
    float4 effects; // flame, steam, smoke darkness, time
    float4 camera;  // yaw, pitch, pan center x and y in points from the bottom left
    float4 canvas;  // width and height in points, pixels per point, points per unit
    int4 counts;    // samples per pixel, oil drops
    float4 touch;   // red-hot spot: x, y in units from the pan center, heat
};

constant float3 cream = float3(1, .96, .90);
constant float3 burgundy = float3(.16, .03, .05);
constant float rimWidth = .105;

// MARK: Noise

static float hash1(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float noise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(hash1(i), hash1(i + float2(1, 0)), f.x), mix(hash1(i + float2(0, 1)), hash1(i + float2(1, 1)), f.x), f.y);
}

static float fbm(float2 p) {
    float a = .5, s = 0;
    for (int i = 0; i < 4; i++) { s += a * noise(p); p = p * 2.03 + 17.1; a *= .5; }
    return s;
}

static float glmod(float x, float y) { return x - y * floor(x / y); }

// MARK: Shapes

static float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * .25;
}

/// Outline of the cut of meat, seen from above.
static float cut(float2 q) {
    float a = length((q - float2(-.26, -.05)) * float2(.95, 1)) - .66;
    float b = length(q - float2(.5, .12)) - .47;
    float c = length(q - float2(.2, .42)) - .33;
    float d = length(q - float2(-.62, .34)) - .27;
    return smin(smin(smin(a, b, .34), c, .3), d, .3);
}

/// World point to steak space, undoing rotation, squash and bend.
static float3 steakSpace(float3 p, constant PanUniforms &u) {
    float3 l = (p - u.steakPosition.xyz) * u.steakRotation / 1.12;
    l.y /= u.meat.w;
    l.xz *= sqrt(u.meat.w);
    l.y += u.meat.z * (dot(l.xz, l.xz) - .3);
    return l;
}

/// Distance from the strip of fat that crosses the cut.
static float seam(float2 q) {
    return abs(length(q - float2(-.42, -.16)) - .68 - .05 * sin(q.y * 6 + 1)) + max(0.0, -.1 - q.x) * .6;
}

static float steak(float3 p, constant PanUniforms &u) {
    float bound = length(p - u.steakPosition.xyz) - 1.42;
    if (bound > .25) return bound;
    float3 l = steakSpace(p, u);
    float s = cut(l.xz) + .13;
    float h = .2 + .018 * sin(l.x * 5 + 1) * sin(l.z * 4.6) + .014 * smoothstep(-.2, -.06, s - .13)
        - .03 * (1 - smoothstep(0.0, .09, seam(l.xz)));
    float2 w = float2(s, abs(l.y) - h + .13);
    float d = length(max(w, 0.0)) + min(max(w.x, w.y), 0.0) - .13;
    return d * .9 * min(1.0, u.meat.w);
}

static float segment(float2 p, float2 a, float2 b) {
    float2 q = p - a, d = b - a;
    return length(q - d * saturate(dot(q, d) / dot(d, d)));
}

static float pan(float3 p, constant PanUniforms &u) {
    const float2 handle = float2(.866, -.5);
    float3 q = (p - u.panPosition.xyz) * u.panRotation;
    float2 a = float2(length(q.xz), q.y);
    float2 b = abs(a - float2(0, -.05)) - float2(1.2, .05);
    float d = length(max(b, 0.0)) + min(max(b.x, b.y), 0.0) - .02;
    d = smin(d, segment(a, float2(1.22, -.03), float2(1.41, .25)) - .05, .08);
    float2 h = float2(dot(q.xz, handle), dot(q.xz, float2(-handle.y, handle.x)));
    float s = saturate((h.x - 1.4) / .85);
    float3 e = float3(max(h.x - 2.18, 0.0) + min(h.x - 1.4, 0.0), q.y - mix(.2, .4, s), max(abs(h.y) - mix(.06, .1, s), 0.0));
    float g = max(length(e) - .062, .055 - length(float2(max(abs(h.x - 2.08) - .06, 0.0), h.y)));
    return smin(d, g, .06);
}

static float3 steakNormal(float3 p, constant PanUniforms &u) {
    float2 e = float2(1, -1) * .006;
    return normalize(e.xyy * steak(p + e.xyy, u) + e.yyx * steak(p + e.yyx, u) + e.yxy * steak(p + e.yxy, u) + e.xxx * steak(p + e.xxx, u));
}

static float3 panNormal(float3 p, constant PanUniforms &u) {
    float2 e = float2(1, -1) * .004;
    return normalize(e.xyy * pan(p + e.xyy, u) + e.yyx * pan(p + e.yyx, u) + e.yxy * pan(p + e.yxy, u) + e.xxx * pan(p + e.xxx, u));
}

// MARK: Meat

/// Color at a cooking level: raw, rare, medium, well done, burnt.
static float3 ramp(float d, float3 raw, float3 rare, float3 medium, float3 done, float3 burnt) {
    float3 c = mix(raw, rare, smoothstep(.02, .32, d));
    c = mix(c, medium, smoothstep(.28, .62, d));
    c = mix(c, done, smoothstep(.6, 1.0, d));
    return mix(c, burnt, smoothstep(1.02, 1.3, d));
}

struct Meat { float3 color; float gloss; float3 ember; };

static Meat meat(float3 l, float3 n3, constant PanUniforms &u) {
    float up = step(0.0, l.y), face = up > .5 ? u.meat.x : u.meat.y;
    float side = 1 - smoothstep(.35, .7, abs(n3.y)), most = max(u.meat.x, u.meat.y);
    float core = clamp((most - .35) * 1.05, 0.0, 1.4) + max(most - 1, 0.0) * 1.6;
    float d = mix(face, mix(core, face, smoothstep(.2, 1.0, abs(l.y) / .2)), side);
    float2 q = l.xz + up * .37;
    float n = fbm(q * 4.5);
    d = max(0.0, d + (n - .47) * .3 * smoothstep(0.0, .2, d));

    float3 lean = ramp(d, float3(.80, .075, .12), float3(.70, .25, .17), float3(.60, .27, .115), float3(.40, .165, .07), float3(.10, .06, .06));
    lean *= .84 + .36 * fbm(float2(q.x * 5 + n * 2, q.y * 13));
    float3 fat = ramp(d, float3(1, .86, .79), float3(1, .84, .66), float3(.97, .70, .36), float3(.80, .46, .17), float3(.17, .10, .085));

    // Fat: the rim, the seam and the marbling.
    float inside = -cut(l.xz);
    float width = .035 + .12 * smoothstep(-.75, .35, dot(normalize(l.xz + 1e-4), float2(.75, .66)));
    float rim = 1 - smoothstep(width - .02, width + .02, inside + (n - .5) * .09);
    float2 w = q + .16 * float2(noise(q * 3.1), noise(q * 3.1 + 9));
    float v1 = abs(fbm(w * 3.1 + 3) - .47), v2 = abs(fbm(w * 5.6 + 21) - .47);
    float marbling = max(1 - smoothstep(.012, .042, v1), .8 * (1 - smoothstep(.006, .032, v2)));
    marbling *= smoothstep(.3, .5, noise(q * 2.4 + 4));
    float strip = 1 - smoothstep(.022, .045, seam(l.xz) + (n - .5) * .05);
    float f = max(max(rim, strip * (1 - side)), marbling * mix(1.0, .45, side) * mix(1.0, .6, smoothstep(.3, 1.0, d)));
    float3 color = mix(lean, fat, f);

    // Sear marks, only on a face that has been in the pan.
    float bar = abs(glmod(dot(l.xz, float2(.8, .6)) + .14, .28) - .14);
    bar = 1 - smoothstep(.034, .062, bar + (n - .5) * .03);
    bar *= (1 - side) * smoothstep(.1, .42, face);
    color = mix(color, mix(float3(.26, .095, .05), float3(.06, .035, .035), smoothstep(.95, 1.25, d)), bar * .86);

    float gloss = mix(1.0, .6, smoothstep(0.0, .6, d)) * (1 - .75 * smoothstep(1.0, 1.25, d)) * (1 - bar * .5);
    float crack = 1 - smoothstep(0.0, .03, abs(fbm(q * 5 + 40) - .47));
    float3 ember = float3(1, .33, .06) * crack * (1 - side) * smoothstep(1.03, 1.3, d) * (.55 + .45 * sin(u.effects.w * 2.6 + n * 18));
    return { color, gloss, ember };
}

// MARK: Compositing (premultiplied)

static float4 over(float4 a, float4 b) { return a + b * (1 - a.a); }
static float4 premultiplied(float3 c, float a) { return float4(c * a, a); }

static float4 flame(float2 q, float h, float time) {
    float n = fbm(float2(q.x * 3.4, q.y * 2.4 - time * 2.6)), m = noise(float2(q.x * 5.5, time * 2.2 - q.y * 1.5));
    float y = q.y / max(h, .01) + (n - .45) * 1.1 + (m - .5) * .5;
    float3 c = mix(float3(1, .90, .50), float3(1, .62, .13), smoothstep(.12, .2, y));
    return float4(mix(c, float3(1, .36, .10), smoothstep(.5, .58, y)), 1 - smoothstep(.80, .86, y));
}

static float4 scene(float2 px, constant PanUniforms &u) {
    float unit = u.canvas.w, time = u.effects.w, fire = u.effects.x;
    float2 s = (px - u.camera.zw) / unit;
    float cy = cos(u.camera.x), sy = sin(u.camera.x), cp = cos(u.camera.y), sp = sin(u.camera.y);
    float3 right = float3(cy, 0, -sy), forward = float3(-sy * cp, -sp, -cy * cp), top = float3(-sy * sp, cp, -cy * sp);
    float3 o = right * s.x * .72 + top * s.y * .72 - forward * 6;
    float3 rd = normalize(forward + (right * s.x + top * s.y) * .0467);
    float3 light = normalize(right * -.55 + float3(0, 1, 0) - forward * float3(1, 0, 1) * .32);

    // March, remembering the closest approach to each shape for the outlines.
    float t = 2.6, nearSteak = 9, nearPan = 9, ds = 9, dp = 9;
    bool hit = false;
    float3 p = o;
    for (int i = 0; i < 90; i++) {
        p = o + rd * t;
        ds = steak(p, u);
        dp = pan(p, u);
        nearSteak = min(nearSteak, ds);
        nearPan = min(nearPan, dp);
        float d = min(ds, dp);
        if (d < .0025) { hit = true; break; }
        t += dp < .35 ? d * .55 : d; // short steps near the pan keep the cream rim smooth
        if (t > 9.8) break;
    }

    float4 c = 0;
    float aa = 1.1 / (unit * u.canvas.z);
    float3 halfway = normalize(light - rd);
    bool isSteak = hit && ds < dp;

    if (isSteak) {
        float3 n = steakNormal(p, u), l = steakSpace(p, u);
        Meat m = meat(l, n * u.steakRotation, u);
        float occlusion = smoothstep(-.02, .16, pan(p + n * .12, u)) * .45 + .55;
        float3 lit = mix(float3(.50, .36, .42), float3(1.10, 1.04, .98), smoothstep(.22, .82, dot(n, light) * .5 + .5)) * occlusion;
        float bump = noise(l.xz * 13) * .5 + noise(l.xz * 27) * .3;
        float shine = pow(max(dot(normalize(n + (bump - .4) * .22), halfway), 0.0), 46.0);
        float3 k = m.color * lit + float3(1, .95, .88) * smoothstep(.22, .7, shine) * m.gloss * .62;
        k += m.color * float3(1, .5, .35) * pow(1 - max(dot(n, -rd), 0.0), 3.0) * .45;
        k += float3(1, .38, .08) * max(-n.y, 0.0) * (.16 + .45 * fire) + m.ember;
        c = float4(k, 1);
    } else if (hit) {
        float3 n = panNormal(p, u), q = (p - u.panPosition.xyz) * u.panRotation;
        float3 base = float3(.215, .135, .15);
        float gloss = .5;
        if (length(q.xz) < 1.19 && q.y > -.05) { // ridges of the grill pan
            float w = dot(q.xz, float2(.8, .6)) * 22.4;
            n = normalize(n + float3(.8, 0, .6) * cos(w) * -.32);
            base *= .72 + .5 * smoothstep(-.5, .6, sin(w));
            gloss = .8;
        }
        float shadow = 1, st = .04;
        for (int i = 0; i < 12; i++) {
            float d = steak(p + light * st, u);
            shadow = min(shadow, 7 * d / st);
            st += clamp(d, .05, .35);
            if (shadow < .02 || st > 3.6) break;
        }
        shadow = saturate(shadow);
        float occlusion = .45 + .55 * smoothstep(0.0, .22, steak(p + n * .04, u));
        float df = smoothstep(.2, .95, dot(n, light) * .5 + .5);
        float3 k = base * mix(float3(.55, .42, .48), float3(1.75, 1.55, 1.5), df * mix(.25, 1.0, shadow)) * occlusion;
        k += float3(1, .86, .8) * smoothstep(.2, .9, pow(max(dot(n, halfway), 0.0), 30.0)) * gloss * .42 * shadow;
        k += float3(1, .5, .4) * pow(1 - max(dot(n, -rd), 0.0), 3.0) * .13;
        float hot = u.touch.z * exp(-dot(s - u.touch.xy, s - u.touch.xy) * 9);
        k = mix(k, mix(float3(.95, .12, .03), float3(1, .78, .30), hot * hot), saturate(hot * 1.5));
        c = float4(k, 1);
    }

    if (!isSteak) {
        if (!hit) {
            c = premultiplied(burgundy, 1 - smoothstep(.030 - aa, .030 + aa, nearPan));
            c = over(c, premultiplied(cream, 1 - smoothstep(rimWidth - aa, rimWidth + aa, nearPan)));
        }
        float edge = 1 - pow(abs(s.x) / 1.22, 2.0), lit = smoothstep(.12, .4, fire);
        if (edge > 0 && lit > 0) {
            float2 f = float2(s.x, s.y - .36 * sqrt(edge) + .06);
            float4 z = flame(f, .8 * (.25 + 1.05 * fire) * (.35 + .65 * edge), time);
            float a = z.a * lit * smoothstep(0.0, .4, edge) * smoothstep(-.16, .3, f.y + .12 * noise(float2(s.x * 7, time * 2)));
            c = min(over(float4(z.rgb * float3(1, mix(.45, 1.0, a), mix(.2, 1.0, a)) * a, a * a), c), 1.0);
        }
        if (!hit) { // glow of the burner on the card, below the pan
            float r = length((o + rd * ((-.7 - o.y) / rd.y)).xz);
            float heat = (.30 + .12 * sin(time * 7) * sin(time * 4.3) + .5 * fire) * (1 - smoothstep(.9, 1.4, r));
            float3 glow = mix(float3(.50, .045, .10), float3(1, .42, .08), heat);
            c = over(c, premultiplied(glow, .85 * (1 - smoothstep(1.05, 1.36, r)) * smoothstep(2.0, 26.0, px.y)));
        }
        // The steak sticker outline, over the pan.
        c = over(premultiplied(cream, 1 - smoothstep(.046 - aa, .046 + aa, nearSteak)), c);
    }
    return c;
}

// MARK: Entry points

vertex float4 steakPanVertex(uint id [[vertex_id]]) {
    return float4(id == 1 ? 3 : -1, id == 2 ? 3 : -1, 0, 1); // one triangle covering the canvas
}

fragment float4 steakPanFragment(float4 position [[position]], constant PanUniforms &u [[buffer(0)]], constant float4 *drops [[buffer(1)]]) {
    const float2 offsets[4] = { float2(-.125, -.375), float2(.125, .375), float2(.375, -.125), float2(-.375, .125) };
    float2 px = float2(position.x, u.canvas.y * u.canvas.z - position.y) / u.canvas.z;
    float4 c = 0;
    for (int i = 0; i < u.counts.x; i++) c += scene(px + offsets[i] / u.canvas.z, u);
    c /= float(u.counts.x);

    // Steam: three rising wisps.
    float2 s = (px - u.camera.zw) / u.canvas.w;
    float time = u.effects.w, a = 0;
    for (int i = 0; i < 3; i++) {
        float k = float(i), y = (s.y - .12 - .1 * k) / 1.75;
        if (y < 0 || y > 1) continue;
        float x = (k - 1) * .46 + .1 + sin(y * 7 - time * 1.5 + k * 2.1) * .13 * y + .1 * sin(y * 3 - time * .7 + k);
        float b = 1 - smoothstep(0.0, .035 + .11 * y, abs(s.x - x));
        a += b * smoothstep(0.0, .2, y) * (1 - smoothstep(.35, 1.0, y)) * (.6 + .4 * sin(time * .9 + k * 2.4 + y * 4));
    }
    c = over(premultiplied(mix(float3(1, .95, .9), float3(.24, .17, .19), u.effects.z), clamp(a * u.effects.y, 0.0, .75)), c);

    // Oil drops: x, y, radius.
    float aa = .6 / u.canvas.z;
    for (int i = 0; i < u.counts.y; i++) {
        float d = length(px - drops[i].xy) - drops[i].z;
        if (d > 2.5) continue;
        c = over(premultiplied(float3(.25, .055, .075), 1 - smoothstep(1.6 - aa, 1.6 + aa, d)), c);
        c = over(premultiplied(float3(1, .784, .341), 1 - smoothstep(-aa, aa, d)), c);
    }
    return c;
}
