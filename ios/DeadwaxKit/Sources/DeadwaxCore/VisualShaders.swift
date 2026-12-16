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
}
