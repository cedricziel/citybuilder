import CoreGraphics
import Foundation

/// Renders recipes into a directory of RGBA PNGs: `<sprite>.png` (@1x) and `<sprite>@2x.png`.
/// `scripts/art/finalize.py` quantizes them into the atlases (design D8).
public struct RenderJob {
    public let recipes: [Recipe]
    public let output: URL
    public let scales: [Int]
    public let look: Look
    /// Winter's art: only the finished buildings snow lies on, each still and the frames of its moving
    /// part, to be laid over summer's.
    public let snow: Bool

    public init(recipes: [Recipe], output: URL, scales: [Int] = [1, 2], look: Look = .shipped, snow: Bool = false) {
        self.recipes = recipes
        self.output = output
        self.scales = scales
        self.look = look
        self.snow = snow
    }

    /// Roads lie in the winter ground, ruins stay as they burnt, figures carry no snow, and a decoration has a
    /// winter picture of its own.
    public static func takesSnow(_ recipe: Recipe) -> Bool {
        !recipe.unit && !recipe.id.hasPrefix("building-road") && !recipe.id.hasPrefix("building-ruins") && !hasWinterTwin(recipe)
    }

    /// Whether the recipe also renders `<id>-winter`, a whole picture the game shows instead: a tree drops its
    /// leaves in winter, which no overlay of snow can draw.
    public static func hasWinterTwin(_ recipe: Recipe) -> Bool {
        recipe.id.hasPrefix("decor-")
    }

    /// Whether winter covers the recipe's construction stages too. Other sites are short-lived and stay
    /// bare; an unfinished monument stands for seasons.
    public static func stagesTakeSnow(_ recipe: Recipe) -> Bool {
        recipe.id == "building-monument"
    }

    /// Writes every sprite; returns the file names written, in order.
    @discardableResult
    public func run(log: (String) -> Void = { _ in }) throws -> [String] {
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        var written: [String] = []
        let chosen = snow ? recipes.filter(Self.takesSnow) : recipes
        for recipe in chosen.map({ CellFit.fitted($0, look: look) }) {
            let started = Date()
            let before = written.count
            for scale in scales {
                written += try released { try Snow.$isFalling.withValue(snow) { try render(recipe, scale: scale) } }
            }
            log(String(
                format: "%@: %d sprites in %.2fs",
                recipe.id,
                written.count - before,
                Date().timeIntervalSince(started)
            ))
        }
        return written
    }

    func render(_ recipe: Recipe, scale: Int) throws -> [String] {
        if recipe.unit {
            let frames = try (0 ..< recipe.operationalFrames).map { index in
                try ("\(recipe.id)-\(index)", unit(recipe, frame: index, scale: scale))
            }
            return try write(frames, scale: scale)
        }
        let base = try building(recipe, stage: .finished, scale: scale)
        // A moving part belongs to the idle sprite too (a mill at rest still has sails): idle shows frame 0.
        let overlays = try (0 ..< max(recipe.operationalFrames, 1)).map { try overlay(recipe, frame: $0, scale: scale) }
        let idle = try overlays[0].map { try Renderer.composite(base, $0) } ?? base
        var images: [(String, CGImage)] = [(recipe.id, idle)]
        if snow {
            for (index, moving) in overlays.enumerated() {
                if let moving { try images.append(("\(recipe.id)-operational-\(index)", Renderer.composite(base, moving))) }
            }
            if Self.stagesTakeSnow(recipe) { try images += stages(of: recipe, scale: scale) }
            return try write(images, scale: scale)
        }
        try images += stages(of: recipe, scale: scale)
        for index in 0 ..< recipe.operationalFrames {
            let frame = try overlays[index].map { try Renderer.composite(base, $0) } ?? idle
            images.append(("\(recipe.id)-operational-\(index)", frame))
        }
        if Recipes.lit.contains(recipe.id) { try images += lights(of: recipe, scale: scale) }
        if Self.hasWinterTwin(recipe) {
            let winter = try Snow.$isFalling.withValue(true) {
                let still = try building(recipe, stage: .finished, scale: scale)
                return try overlay(recipe, frame: 0, scale: scale).map { try Renderer.composite(still, $0) } ?? still
            }
            images.append(("\(recipe.id)-winter", winter))
        }
        return try write(images, scale: scale)
    }

    private func stages(of recipe: Recipe, scale: Int) throws -> [(String, CGImage)] {
        try (0 ..< recipe.constructionFrames).map { index in
            try ("\(recipe.id)-constructing-\(index)", building(recipe, stage: .constructing(index), scale: scale))
        }
    }

    private func building(_ recipe: Recipe, stage: Stage, scale: Int) throws -> CGImage {
        switch look {
        case .classic: try Renderer.image(recipe.scene(stage: stage), cell: recipe.cell, scale: scale)
        case .rich: try RichRenderer.image(recipe.build(stage: stage, look: look), cell: recipe.cell, scale: scale)
        }
    }

    private func unit(_ recipe: Recipe, frame: Int, scale: Int) throws -> CGImage {
        switch look {
        case .classic: try Renderer.image(recipe.unitFrame(frame), cell: recipe.cell, scale: scale)
        case .rich: try RichRenderer.image(recipe.unitModel(frame, look: look), cell: recipe.cell, scale: scale)
        }
    }

    /// One moving-part frame, without the building's colour; nil for a building with no moving part.
    private func overlay(_ recipe: Recipe, frame: Int, scale: Int) throws -> CGImage? {
        switch look {
        case .classic: try recipe.movingFrame(frame).map { try Renderer.image($0, cell: recipe.cell, scale: scale) }
        case .rich:
            try recipe.movingModel(frame, look: look).map {
                try RichRenderer.image($0, cell: recipe.cell, scale: scale, ground: false)
            }
        }
    }

    /// The night-lights variants, `<id>-lights-<n>`. A variant whose lit panes all hide behind the
    /// building's own walls is reseeded; a building with no visible pane at all gets no lights, so the
    /// game never picks a variant that is missing.
    private func lights(of recipe: Recipe, scale: Int) throws -> [(String, CGImage)] {
        var variants: [(String, CGImage)] = []
        for variant in 0 ..< NightLights.variants {
            var found: CGImage?
            for attempt in 0 ..< 8 where found == nil {
                guard let scene = recipe.lightsScene(variant: variant, attempt: attempt, look: look) else { return [] }
                let image = try Renderer.image(scene, cell: recipe.cell, scale: scale)
                if Renderer.hasVisiblePixel(image) { found = image }
            }
            guard let found else {
                print("warning: \(recipe.id) is meant to light up at night but shows no window, so it gets no lights")
                return []
            }
            variants.append(("\(recipe.id)-lights-\(variant)", found))
        }
        return variants
    }

    private func write(_ images: [(String, CGImage)], scale: Int) throws -> [String] {
        try images.map { name, image in
            let file = scale == 1 ? "\(name).png" : "\(name)@\(scale)x.png"
            try Renderer.writePNG(image, to: output.appendingPathComponent(file))
            return file
        }
    }
}
