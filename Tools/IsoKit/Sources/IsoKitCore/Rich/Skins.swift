// The richer look's surfaces: colours, and fine noise in world space so no two walls match.
import AppKit
import SceneKit

/// How a surface answers light; one material each.
enum Skin: String {
    case stone, plaster, wood, straw, tile, metal, cloth, leaf, earth
    /// Plain dyed matter with no world-space grain, for things that walk.
    case figure

    /// Follows `Finish.namePrefix` in a material's name.
    static let namePrefix = "rich-"

    private var roughness: CGFloat {
        switch self {
        case .metal: 0.45
        case .tile: 0.7
        case .leaf: 0.75
        case .wood: 0.8
        default: 0.95
        }
    }

    /// `faded` honours the vertex alpha, for ground that thins out into the grass.
    func material(faded: Bool = false, snow: SnowCover = .settles) -> SCNMaterial {
        let material = SCNMaterial()
        material.name = Finish.namePrefix + Self.namePrefix + rawValue
        material.lightingModel = .physicallyBased
        material.diffuse.contents = Self.white
        material.roughness.contents = roughness
        material.metalness.contents = self == .metal ? 0.5 : 0.0
        material.isDoubleSided = true
        let body = surface + Snow.surface(self, snow) + (faded ? "\n" + Self.fade : "")
        material.shaderModifiers = [.surface: Self.noise + "\n#pragma body\n" + body]
        return material
    }

    /// Winter's snow on a roof that keeps its painted material, or nil in summer.
    static func snowOnly(_ skin: Skin) -> [SCNShaderModifierEntryPoint: String]? {
        guard Snow.isFalling else { return nil }
        return [.surface: noise + "\n#pragma body\n" + Snow.surface(skin, .settles)]
    }

    private static let white = Tex.bitmap(seed: 1) { ctx, _ in
        Tex.fill(ctx, RGB(1, 1, 1), CGRect(x: 0, y: 0, width: Tex.size, height: Tex.size))
    }

    private static let noise = """
    float isoHash(float3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
    float isoNoise(float3 x) {
        float3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
        float near = mix(mix(isoHash(i), isoHash(i + float3(1,0,0)), f.x),
                         mix(isoHash(i + float3(0,1,0)), isoHash(i + float3(1,1,0)), f.x), f.y);
        float far = mix(mix(isoHash(i + float3(0,0,1)), isoHash(i + float3(1,0,1)), f.x),
                        mix(isoHash(i + float3(0,1,1)), isoHash(i + float3(1,1,1)), f.x), f.y);
        return mix(near, far, f.z);
    }
    float isoFbm(float3 p) { return isoNoise(p) * 0.5 + isoNoise(p * 2.1 + 7.3) * 0.3 + isoNoise(p * 4.3 + 3.1) * 0.2; }
    """

    private static let world = "float3 p = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;\n"

    private static func bump(_ scale: Double, _ amount: Double) -> String {
        """
        float3 q = p * \(scale); float e = 0.35; float b0 = isoFbm(q);
        float3 g = float3(isoFbm(q + float3(e,0,0)), isoFbm(q + float3(0,e,0)), isoFbm(q + float3(0,0,e))) - b0;
        _surface.normal = normalize(_surface.normal - (scn_frame.viewTransform * float4(g, 0.0)).xyz * \(amount));
        """
    }

    private var surface: String {
        switch self {
        case .plaster:
            Self.world + Self.bump(5, 0.9) + """
            float stain = isoFbm(p * float3(2.2, 0.7, 2.2));
            float damp = smoothstep(1.3, 0.3, p.y + 0.8 * isoNoise(p * 3.0));
            _surface.diffuse.rgb *= (0.86 + 0.26 * stain) * mix(float3(1.0), float3(0.66, 0.62, 0.52), damp * 0.7);
            """
        case .stone, .earth:
            Self.world + Self.bump(9, 1.0) + """
            _surface.diffuse.rgb *= 0.72 + 0.5 * isoFbm(p * 7.0);
            float moss = smoothstep(0.55, 0.8, isoFbm(p * 1.7 + 4.0)) * smoothstep(1.2, 0.1, p.y);
            _surface.diffuse.rgb = mix(_surface.diffuse.rgb, float3(0.10, 0.13, 0.04), moss * 0.45);
            """
        case .wood:
            Self.world + """
            float2 t = _surface.diffuseTexcoord;
            float streak = isoFbm(float3(t.x * 2.0, t.y * 34.0, 1.0)); float wear = isoFbm(p * 1.9);
            _surface.diffuse.rgb *= 0.58 + 0.62 * streak + 0.22 * wear;
            float grey = dot(_surface.diffuse.rgb, float3(0.33));
            _surface.diffuse.rgb = mix(_surface.diffuse.rgb, grey * float3(1.05, 1.0, 0.92), 0.25 * wear);
            """
        case .tile, .straw:
            Self.world + """
            float age = isoFbm(p * 0.9 + 11.0); _surface.diffuse.rgb *= 0.70 + 0.55 * age;
            float moss = smoothstep(0.58, 0.78, isoFbm(p * 1.3 + 2.0));
            _surface.diffuse.rgb = mix(_surface.diffuse.rgb, float3(0.11, 0.13, 0.045), moss * 0.35);
            """
        case .figure:
            ""
        case .cloth, .leaf, .metal:
            Self.world + "_surface.diffuse.rgb *= 0.86 + 0.28 * isoFbm(p * 6.0);\n"
        }
    }

    /// Alpha below one is drawn by dropping a share of the passes, which averages to a smooth fade.
    private static let fade = """
    float isoCut = isoHash(floor(p * 90.0) + float3(scn_frame.time * 7.31, scn_frame.time * 3.17, 1.0));
    if (_surface.diffuse.a < 0.999 && isoCut > _surface.diffuse.a) { discard_fragment(); }
    _surface.diffuse.a = 1.0;
    """
}

extension RGB {
    func scaled(_ amount: CGFloat) -> RGB {
        RGB(red * amount, green * amount, blue * amount)
    }

    /// Slightly warmer or cooler, lighter or darker: no two stones alike.
    func varied(_ rng: inout Rng, _ amount: CGFloat) -> RGB {
        let light = 1 + rng.jitter(amount), warm = rng.jitter(amount * 0.35)
        return RGB(red * light * (1 + warm), green * light, blue * light * (1 - warm))
    }

    init(_ colour: NSColor) {
        let rgb = colour.usingColorSpace(.deviceRGB) ?? .gray
        self.init(rgb.redComponent, rgb.greenComponent, rgb.blueComponent)
    }

    var isFoliage: Bool {
        green > red * 1.3 && green > blue * 1.2
    }
}

enum Tone {
    static let ashlar = RGB(0.74, 0.68, 0.58), rubble = RGB(0.60, 0.56, 0.50), mortar = RGB(0.52, 0.47, 0.40)
    static let brick = RGB(0.60, 0.33, 0.25), tile = RGB(0.62, 0.31, 0.21), slate = RGB(0.36, 0.38, 0.42)
    static let straw = RGB(0.60, 0.51, 0.36), oldStraw = RGB(0.43, 0.38, 0.29), thatch = RGB(0.47, 0.41, 0.31)
    static let beam = RGB(0.30, 0.21, 0.14), board = RGB(0.50, 0.37, 0.25), pale = RGB(0.72, 0.58, 0.40)
    static let iron = RGB(0.17, 0.17, 0.18), earth = RGB(0.42, 0.35, 0.25), grass = RGB(0.25, 0.33, 0.12)
    static let rock = RGB(0.44, 0.44, 0.45)
}

extension Finish {
    var isGlass: Bool {
        switch self {
        case .glass, .glazing: true
        default: false
        }
    }

    /// Panes stay panes, so the night lights find them, and a flame stays self-lit.
    var hasRelief: Bool {
        switch self {
        case .glass, .glazing, .flame: false
        default: true
        }
    }

    /// The base colour and skin a relief part takes for this finish.
    var relief: (tone: RGB, skin: Skin) {
        switch self {
        case .plaster: (RGB(0.88, 0.79, 0.64), .plaster)
        case .plasterPale: (RGB(0.92, 0.87, 0.77), .plaster)
        case .timber: (Tone.beam, .wood)
        case .rubble: (Tone.rubble, .stone)
        case .ashlar: (Tone.ashlar, .stone)
        case .planks: (Tone.board, .wood)
        case .wood: (RGB(0.52, 0.39, 0.26), .wood)
        case .thatch: (Tone.straw, .straw)
        case .thatchEave: (Tone.oldStraw, .straw)
        case .tile: (Tone.tile, .tile)
        case .slate: (Tone.slate, .tile)
        case .cobbles: (RGB(0.62, 0.57, 0.49), .stone)
        case .yard: (Tone.earth, .earth)
        case .rock: (Tone.rock, .stone)
        case .wheat: (RGB(0.72, 0.60, 0.36), .straw)
        case .brick: (Tone.brick, .tile)
        case let .paint(colour), let .flame(colour): (RGB(colour), .cloth)
        case .glass: (RGB(0.16, 0.20, 0.24), .metal)
        case .glazing: (RGB(0.34, 0.50, 0.62), .metal)
        }
    }
}
