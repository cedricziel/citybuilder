import CityCore
import Foundation
import QuartzCore

/// The order to bring a good home, from the tap to its banner.
struct HomeRouteState {
    /// A tapped good whose command has not run yet.
    struct Pending: Equatable {
        let port: EntityID
        let good: Good
        /// It joins a route the port has or is about to get, so Undo takes
        /// the good off and keeps the route.
        let joins: Bool
    }

    var pending: Pending?
    var banner: RouteBanner?
    var countdown = BannerCountdown()
}

/// "Follow ship" at work. View state only.
struct ShipFollow {
    static let duration: TimeInterval = 20
    /// The share of the way to the ship the camera covers in a second.
    static let pace = 6.0

    let ship: EntityID
    let endsAt: TimeInterval
    var lastFrame: TimeInterval
    /// Where this left the camera; any other move is the player's.
    var camera: Camera?
}

/// What a port's callout was told. `homeOffer` searches the sea, so it is
/// asked when the port is opened or its state changes, not every frame.
final class HomeCalloutCache {
    struct ShipMark: Equatable {
        let id: EntityID
        let route: RouteID?
        let state: ShipState
    }

    /// What makes the answer stale at once.
    struct Signature: Equatable {
        let port: EntityID
        let buildings: Int
        let operational: Int
        let locked: [Bool]
        let ships: [ShipMark]
        let routes: [RouteID: Route]
    }

    struct Answer {
        let signature: Signature
        let stockpiles: [EntityID: Stockpile]
        let tick: UInt64
        let offer: HomeOffer
        /// Where "Show me" leads, if the offer needs a missing building.
        let site: TileCoordinate?

        func holds(for signature: Signature, in world: World) -> Bool {
            self.signature == signature
                && (stockpiles == world.stockpiles || world.tickCount < tick + HomeCalloutCache.amountsAge)
        }
    }

    /// Amounts in the stores change many times a second; they are read at
    /// most this often.
    static let amountsAge: UInt64 = 10

    var answer: Answer?
    /// How often the core was asked.
    var asks = 0
}

/// Spec: `platform-shells` / Bring home from a port, A port leads past what
/// stands in the way, A new home route is announced.
extension GameSession {
    /// The selected building, when it is a port of the player's.
    private var selectedPort: Building? {
        guard let tile = selectedTile, let id = world.occupiedTiles[tile], let building = world.buildings[id],
              building.kind == .port, building.owner == .player, building.state == .operational
        else { return nil }
        return building
    }

    /// What the selected port's callout says about bringing goods home.
    var portHomeSection: PortHomeSection? {
        guard let port = selectedPort else { return nil }
        let answer = homeAnswer(for: port.id)
        return PortHomeSection.make(offer: answer.offer, port: port, site: answer.site, world: world)
    }

    private func homeAnswer(for port: EntityID) -> HomeCalloutCache.Answer {
        let signature = homeSignature(for: port)
        if let answer = homeCallouts.answer, answer.holds(for: signature, in: world) {
            return answer
        }
        homeCallouts.asks += 1
        let offer = world.homeOffer(from: port)
        let answer = HomeCalloutCache.Answer(
            signature: signature,
            stockpiles: world.stockpiles,
            tick: world.tickCount,
            offer: offer,
            site: PortHomeSection.missingBuilding(for: offer.obstacle).flatMap { kind in
                offer.home.flatMap { world.freeShoreSite(for: kind, on: $0) }
            }
        )
        homeCallouts.answer = answer
        return answer
    }

    private func homeSignature(for port: EntityID) -> HomeCalloutCache.Signature {
        HomeCalloutCache.Signature(
            port: port,
            buildings: world.buildings.count,
            operational: world.buildings.values.count { $0.state == .operational },
            locked: [isLocked(.port), isLocked(.shipyard)],
            ships: world.ships.values
                .filter { $0.owner == .player }
                .sorted { $0.id.raw < $1.id.raw }
                .map { .init(id: $0.id, route: $0.routeID, state: $0.state) },
            routes: world.routes
        )
    }

    /// A tapped good: queues `bringHome` and closes the callout.
    func bringHome(_ good: Good) {
        guard let port = selectedPort?.id else { return }
        let joins = world.homeRoute(from: port) != nil || homeRoutes.pending?.port == port
        homeRoutes.pending = .init(port: port, good: good, joins: joins)
        homeRoutes.banner = nil
        enqueue(.bringHome(port: port, good: good))
        selectedTile = nil
    }

    /// Stop asks nothing: one tap starts the route again.
    func stopHomeRoute(_ route: RouteID) {
        enqueue(.deleteRoute(id: route))
    }

    /// "Show me": the camera goes to the free site and the build tray opens
    /// at the missing building. For a building that stands there, its card opens.
    func showSite(_ showMe: PortHomeSection.ShowMe, animated: Bool) {
        guard showMe.isBuilt else { return openTray(at: showMe.kind, over: showMe.site, animated: animated) }
        selectedTile = showMe.site
        centerCamera(onX: Double(showMe.site.x), y: Double(showMe.site.y), animated: animated)
    }

    /// The closest zoom at which an iPhone's open tray leaves the whole plot
    /// of a port at the map's centre free, upright and on its side.
    static let zoomBesideTray = 1.5

    /// The camera goes to `site` and the build tray opens at `kind`.
    func openTray(at kind: BuildingKind, over site: TileCoordinate, animated: Bool) {
        selectedTile = nil
        if showsPhonePanels, world.camera.zoom > Self.zoomBesideTray {
            updateCamera { $0.setZoom(Self.zoomBesideTray) }
        }
        centerCamera(onX: Double(site.x), y: Double(site.y), animated: animated)
        withBuildRail { $0.reveal(kind, in: self) }
    }

    /// Spec: `platform-shells` / Show me lands where a port can stand.
    func showHarbour(on island: IslandID, animated: Bool) {
        guard let site = world.harbour(on: island) else { return }
        selectedTile = nil
        centerCamera(onX: Double(site.x), y: Double(site.y), animated: animated)
    }

    // MARK: - The banner

    /// The banner while nothing else has the player's attention.
    var routeBanner: RouteBanner? {
        phonePanel == .none ? homeRoutes.banner : nil
    }

    /// Announces a queued order once the simulation has run it.
    func noteHomeRouteOrder() {
        guard let order = homeRoutes.pending,
              !world.pendingCommands.contains(.bringHome(port: order.port, good: order.good))
        else { return }
        homeRoutes.pending = nil
        homeRoutes.banner = RouteBanner.answer(to: order, in: world)
        homeRoutes.countdown.restart()
    }

    /// One timer firing: another panel puts the banner away, and so does time.
    func ageRouteBanner() {
        guard homeRoutes.banner != nil else { return }
        if phonePanel != .none {
            homeRoutes.banner = nil
        } else if isBannerTimeRunning, homeRoutes.countdown.fire() {
            homeRoutes.banner = nil
        }
    }

    /// A banner loses no time while the game waits for the player.
    var isBannerTimeRunning: Bool {
        !isPaused && !holdsForCard && chapterCard == nil
    }

    func undoHomeRoute() {
        guard let undo = homeRoutes.banner?.undo else { return }
        homeRoutes.banner = nil
        enqueue(undo)
    }

    // MARK: - Follow ship

    /// The banner's "Follow ship".
    func followShip(now: TimeInterval = CACurrentMediaTime()) {
        guard let ship = homeRoutes.banner?.ship else { return }
        follow(ship, now: now)
    }

    func follow(_ ship: EntityID, now: TimeInterval) {
        homeRoutes.banner = nil
        cameraGlide = nil
        shipFollow = ShipFollow(ship: ship, endsAt: now + ShipFollow.duration, lastFrame: now)
    }

    /// Runs once per rendered frame.
    func stepShipFollow(now: TimeInterval) {
        guard var follow = shipFollow else { return }
        guard now < follow.endsAt, let ship = world.ships[follow.ship], follow.camera.map({ $0 == world.camera }) ?? true
        else {
            shipFollow = nil
            return
        }
        let share = min(1, max(0, now - follow.lastFrame) * ShipFollow.pace)
        let camera = world.camera
        let target = (x: Double(ship.position.x.raw) / Double(Fixed.scale), y: Double(ship.position.y.raw) / Double(Fixed.scale))
        updateCamera {
            $0 = Camera(
                centerX: camera.centerX + (target.x - camera.centerX) * share,
                centerY: camera.centerY + (target.y - camera.centerY) * share,
                zoom: camera.zoom
            )
        }
        cameraDidMove()
        follow.lastFrame = now
        follow.camera = world.camera
        shipFollow = follow
    }
}
