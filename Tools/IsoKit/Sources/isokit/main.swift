// isokit: render building and unit sprites from IsoKit recipes (capability `iso-art-kit`).
//
//   isokit render --catalog <dir> --out <dir> [--all] [--only <ids>] [--scales 1,2] [--look classic|rich]
//       Renders recipes whose catalog entry declares source = "isokit" (or every recipe with --all)
//       to RGBA PNGs in <dir>. `make sprites` quantizes them into the atlases. --only renders the
//       named recipes (comma-separated), as `make app-icon` does with one at 8x, and checks just those.
//       --look overrides `Look.shipped`; `rich` is for review until the whole set switches over.
//       --snow renders winter's stills and moving frames, for `python -m art.snow_overlay` to cut the snow out of.
//   isokit check --catalog <dir>
//       Recipe/catalog agreement and cell fit. Needs no GPU.
//   isokit chimneys --catalog <dir>
//       The chimney top of every migrated recipe that builds one, as `ChimneyAnchors` rows. Needs no GPU.
import Foundation
import IsoKitCore

struct Options {
    var command = ""
    var catalog = URL(fileURLWithPath: "Resources/Sprites.style/catalog")
    var output: URL?
    var all = false
    var only: String?
    var scales = [1, 2]
    var look = Look.shipped
    var snow = false

    init(_ arguments: [String]) throws {
        var rest = arguments.dropFirst()
        command = rest.popFirst() ?? ""
        while let flag = rest.popFirst() {
            switch flag {
            case "--catalog": catalog = try URL(fileURLWithPath: Self.value(flag, &rest))
            case "--out": output = try URL(fileURLWithPath: Self.value(flag, &rest))
            case "--all": all = true
            case "--snow": snow = true
            case "--only": only = try Self.value(flag, &rest)
            case "--scales": scales = try Self.value(flag, &rest).split(separator: ",").compactMap { Int($0) }
            case "--look":
                let name = try Self.value(flag, &rest)
                guard let chosen = Look(rawValue: name) else { throw UsageError("no look \(name)") }
                look = chosen
            default: throw UsageError("unknown option \(flag)")
            }
        }
    }

    static func value(_ flag: String, _ rest: inout ArraySlice<String>) throws -> String {
        guard let value = rest.popFirst() else { throw UsageError("\(flag) needs a value") }
        return value
    }
}

struct UsageError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) {
        self.description = description
    }
}

func run() throws -> Int32 {
    let options = try Options(CommandLine.arguments)
    let catalog = try Catalog.load(directory: options.catalog)
    let only = options.only.map { Set($0.split(separator: ",").map(String.init)) }
    let recipeSet = Recipes.set(options.look)
    let checked = recipeSet.filter { only?.contains($0.id) ?? true }
    if let unknown = only?.subtracting(checked.map(\.id)), !unknown.isEmpty {
        throw UsageError("no recipe \(unknown.sorted().joined(separator: ", "))")
    }
    let problems = RecipeRegistry.mismatches(recipes: Recipes.all, catalog: catalog)
        + checked.flatMap { CellFit.problems(in: CellFit.fitted($0, look: options.look), look: options.look) }
        + checked.flatMap { RecipeRules.problems(in: $0, look: options.look) }
    switch options.command {
    case "check":
        problems.forEach { print($0) }
        // A warning, not a problem: a workshop may have no window. `isokit render` names the ones whose
        // windows are all hidden.
        for id in NightLights.withoutPanes(Recipes.all) {
            print("warning: \(id) is meant to light up at night but has no window pane")
        }
        print(problems.isEmpty ? "isokit check: \(Recipes.all.count) recipes ok" : "isokit check: \(problems.count) problem(s)")
        return problems.isEmpty ? 0 : 1
    case "chimneys":
        for recipe in RenderSelection.recipes(Recipes.all, migratedIn: catalog) {
            guard let anchor = recipe.chimneyAnchor else { continue }
            print(String(format: "\"%@\": (%.3f, %.3f),", recipe.id, anchor.x, anchor.y))
        }
        return 0
    case "render":
        guard problems.isEmpty else {
            problems.forEach { print($0) }
            return 1
        }
        guard let output = options.output else { throw UsageError("render needs --out <dir>") }
        var recipes = options.all ? recipeSet : RenderSelection.recipes(recipeSet, migratedIn: catalog)
        if let only {
            recipes = recipes.filter { only.contains($0.id) }
        }
        let started = Date()
        let job = RenderJob(recipes: recipes, output: output, scales: options.scales, look: options.look, snow: options.snow)
        let written = try job.run { print($0) }
        print(String(
            format: "isokit render: %d file(s) from %d recipe(s) in %.1fs",
            written.count,
            options.snow ? recipes.filter(RenderJob.takesSnow).count : recipes.count,
            Date().timeIntervalSince(started)
        ))
        return 0
    default:
        throw UsageError(
            "usage: isokit render --catalog <dir> --out <dir> [--all] [--only <ids>] [--scales 1,2]"
                + " [--look classic|rich] [--snow] | isokit check|chimneys --catalog <dir>"
        )
    }
}

do {
    try exit(run())
} catch {
    FileHandle.standardError.write(Data("isokit: \(error)\n".utf8))
    exit(2)
}
