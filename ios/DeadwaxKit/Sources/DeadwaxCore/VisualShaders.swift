/// The visualizers' Metal shaders (notes/ios.md "Mac visualizers, V3b: the Metal host and the Spectrograph (16 Dec)"),
/// compiled by the App at run time with `makeLibrary(source:options:)` (ruled, way A: no .metal file, nothing
/// installed) - kept here as strings, so Linux pins them and DeadwaxAudioTests compiles them.
public enum VisualShaders {
    /// The Spectrograph (index.html:478-479, its triangle :450-452): each pixel's column `head - (1 - x) * span` of the
    /// wrapped picture (`u`: SpectrographColumn's `shader`), its row the pixel's height, through the ramp.
    public static let spectrograph = """
    #include <metal_stdlib>
    using namespace metal;
    struct Place { float4 position [[position]]; float2 uv; };
    vertex Place spectrographVertex(uint id [[vertex_id]]) {
        float2 a = float2(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0);
        Place p; p.position = float4(a, 0.0, 1.0); p.uv = a * 0.5 + 0.5; return p;
    }
    fragment float4 spectrographFragment(Place in [[stage_in]], texture2d<float> picture [[texture(0)]],
                                         texture2d<float> ramp [[texture(1)]], constant float2 &u [[buffer(0)]]) {
        constexpr sampler wrap(filter::linear, s_address::repeat, t_address::clamp_to_edge);
        constexpr sampler edge(filter::linear, address::clamp_to_edge);
        float v = picture.sample(wrap, float2(fract(u.x - (1.0 - in.uv.x) * u.y), in.uv.y)).r;
        return ramp.sample(edge, float2(v, 0.5));
    }
    """

    /// (V3c) The Mandala's feed and show (index.html:611-656): GLSL's floored `mod` and either-way `smoothstep` written
    /// out, a picture read at `1 - y` (Metal's rows run down), WaveRows' bytes read as index's LINEAR, CLAMP_TO_EDGE
    /// texture reads them, at each row's centre.
    public static let mandala = """
    #include <metal_stdlib>
    using namespace metal;
    struct Place { float4 position [[position]]; float2 uv; };
    struct Bend { float zoom, rot, swirl, petal, ripple, time, n; };
    struct Feed { float4 c0, c1, c2; float2 res; Bend b; float decay, cut, thin, waveR, waveAmp, waveGain, specAmp, polyR, polyA, polyGain, dotR, dotA, dotGain; };
    struct Show { float2 res; Bend b; float gain, fade, na, nb, mix; };
    constant float PI = 3.14159265;
    float floorMod(float x, float y) { return x - y * floor(x / y); }
    float ease(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }
    constexpr sampler edge(filter::linear, address::clamp_to_edge);
    float3 picture(texture2d<float> t, float2 uv) { return t.sample(edge, float2(uv.x, 1.0 - uv.y)).rgb; }
    float row(constant uchar *sound, int at, float u) {
        float x = clamp(u * 256.0 - 0.5, 0.0, 255.0), i = floor(x);
        int j = clamp(int(i), 0, 255);
        return mix(float(sound[at + j]), float(sound[at + min(j + 1, 255)]), x - i) / 255.0;
    }
    float angle(float2 p) { return p.x == 0.0 && p.y == 0.0 ? 0.0 : atan2(p.y, p.x); }
    float2 warp(float2 p, Bend b) {
        float r = length(p), a = angle(p), z = b.zoom * (1.0 + b.petal * cos(b.n * a) + b.ripple * sin(r * 9.0 - b.time));
        float th = b.rot + b.swirl * (0.7 - r), cs = cos(th), sn = sin(th);
        return float2(cs * p.x - sn * p.y, sn * p.x + cs * p.y) * z;
    }
    vertex Place mandalaVertex(uint id [[vertex_id]]) {
        float2 a = float2(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0);
        Place p; p.position = float4(a, 0.0, 1.0); p.uv = a * 0.5 + 0.5; return p;
    }
    fragment float4 mandalaFeed(Place in [[stage_in]], texture2d<float> prev [[texture(0)]], constant Feed &u [[buffer(0)]],
                                constant uchar *sound [[buffer(1)]]) {
        float m = min(u.res.x, u.res.y); float2 p = (in.uv * 2.0 - 1.0) * u.res / m, uv = warp(p, u.b) * m / u.res * 0.5 + 0.5;
        float r = length(p), W = PI / u.b.n, x = 1.0 - abs(floorMod(angle(p), 2.0 * W) - W) / W, ang = x * W;
        float3 col = uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0 ? max(picture(prev, uv) * u.decay - u.cut, 0.0) : float3(0.0);
        float wav = row(sound, 0, 0.02 + x * 0.36) * 2.0 - 1.0, sp = row(sound, 256, x);
        col += ease(u.thin, 0.0, abs(r - (u.waveR * (1.0 + u.specAmp * (sp - 0.4)) + u.waveAmp * wav))) * u.waveGain * mix(u.c0.rgb, u.c1.rgb, x);
        col += ease(u.thin * 1.3, 0.0, abs(r * cos(ang - u.polyA) - u.polyR)) * u.polyGain * mix(u.c1.rgb, float3(1.0), 0.35);
        col += ease(u.thin * 2.5, 0.0, length(r * float2(cos(ang - u.dotA), sin(ang - u.dotA)) - float2(u.dotR, 0.0))) * u.dotGain * u.c2.rgb;
        return float4(min(col, 1.0), 1.0);
    }
    float3 look(float2 p, float n, constant Show &u, texture2d<float> prev) {
        float m = min(u.res.x, u.res.y), W = PI / n, r = length(p), ang = W - abs(floorMod(angle(p), 2.0 * W) - W);
        float2 q = r * float2(cos(ang), sin(ang)); if (u.res.y > u.res.x) q = q.yx;
        return picture(prev, clamp(warp(q, u.b) * m / u.res * 0.5 + 0.5, 0.0, 1.0));
    }
    fragment float4 mandalaShow(Place in [[stage_in]], texture2d<float> prev [[texture(0)]], constant Show &u [[buffer(0)]]) {
        float2 p = (in.uv * 2.0 - 1.0) * u.res / min(u.res.x, u.res.y);
        if (u.res.y > u.res.x) p = p.yx;
        float3 lit = u.mix >= 1.0 ? look(p, u.nb, u, prev) : u.mix <= 0.0 ? look(p, u.na, u, prev) : mix(look(p, u.na, u, prev), look(p, u.nb, u, prev), u.mix);
        float3 c = 1.0 - exp(-max(lit * u.fade - 0.035, 0.0) * u.gain), page = float3(9.0, 8.0, 13.0) / 255.0;
        return float4(page + c * (1.0 - page), 1.0);
    }
    """
}
