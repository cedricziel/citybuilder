// Winter's snow (#867): every part of the richer look takes it on its upward faces. A build with
// `Snow.isFalling` off is the summer build, untouched.

/// How much snow a part holds.
enum SnowCover {
    /// Lies on every upward face.
    case settles
    /// A ledge too narrow for more than a dusting: a joint in a wall, a window bar.
    case dusted
}

public enum Snow {
    /// Set round a render to build winter's art.
    @TaskLocal public static var isFalling = false

    /// Marks a vertex that no snow lies on, in its texture coordinate's y.
    static let bare: Float = -100
    /// Marks a roof covering, whose texture coordinate then runs up the slope, so its eaves stay clear.
    static let roof: Float = 7
    /// Linear albedo, matched to the lit winter ground under the game's own light.
    static let albedo = "float3(0.26, 0.35, 0.56)"

    /// The thin cooler line under a ridge, so a roof's outline reads against snowy ground.
    static let ridge = "float3(0.11, 0.18, 0.36)"

    /// The shader's snow for `skin`, empty in summer.
    static func surface(_ skin: Skin, _ cover: SnowCover) -> String {
        guard isFalling, skin != .figure else { return "" }
        let threshold = skin == .leaf ? "0.40" : skin == .straw ? "0.30" : "0.42"
        let brown = skin == .leaf
            ? "float grey = dot(_surface.diffuse.rgb, float3(0.33));\n"
            + "_surface.diffuse.rgb = mix(_surface.diffuse.rgb, grey * float3(1.25, 0.95, 0.65), 0.75);"
            : ""
        let eaves = skin == .tile || skin == .straw || skin == .wood ? """
        if (_surface.diffuseTexcoord.y > \(roof - 1)) {
            cover *= smoothstep(0.26, 0.46, _surface.diffuseTexcoord.x + (isoFbm(sp * float3(1.5, 0.8, 1.5) + 9.0) - 0.5) * 0.85);
        }
        """ : ""
        let edge = eaves.isEmpty ? "" : """
        if (_surface.diffuseTexcoord.y > \(roof - 1)) {
            _surface.diffuse.rgb = mix(_surface.diffuse.rgb, \(ridge), cover * smoothstep(0.90, 0.95, _surface.diffuseTexcoord.x));
        }
        """
        let ice = skin == .cloth ? "if (_surface.diffuseTexcoord.y < \(bare / 2)) { cover = 0.0; }" : ""
        let thin = cover == .dusted ? "cover *= 0.12;" : ""
        let trodden = skin == .earth ? "cover *= 0.72 + 0.28 * smoothstep(0.36, 0.52, isoFbm(sp * 0.9 + 3.0));" : ""
        return """

        \(brown)
        float3 sp = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
        float3 sn = (scn_frame.inverseViewTransform * float4(_surface.normal, 0.0)).xyz;
        float cover = smoothstep(\(threshold), \(threshold) + 0.22, sn.y + (isoFbm(sp * 2.6 + 5.0) - 0.5) * 0.55);
        \(eaves)
        \(ice)
        \(thin)
        \(trodden)
        _surface.diffuse.rgb = mix(_surface.diffuse.rgb, \(albedo), cover);
        \(edge)
        """
    }
}
