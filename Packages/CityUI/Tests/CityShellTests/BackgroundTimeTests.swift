import Testing
@testable import CityShell

@MainActor
private final class Grant {
    var taken = 0
    var given = 0
    var expire: (@MainActor @Sendable () -> Void)?

    func begin(_ expired: @escaping @MainActor @Sendable () -> Void) -> @MainActor () -> Void {
        taken += 1
        expire = expired
        return { self.given += 1 }
    }
}

@MainActor
@Suite("Background time")
struct BackgroundTimeTests {
    @Test("the time is taken before the call returns, and given back after the work")
    func finishes() async {
        let grant = Grant()
        let (held, release) = AsyncStream.makeStream(of: Void.self)

        let task = BackgroundTime.run({ for await _ in held {} }, begin: grant.begin)
        #expect(grant.taken == 1)
        #expect(grant.given == 0)

        release.finish()
        await task.value
        #expect(grant.given == 1)
    }

    @Test("time the system takes back is given back at once, and not a second time")
    func expires() async {
        let grant = Grant()
        let (held, release) = AsyncStream.makeStream(of: Void.self)
        let task = BackgroundTime.run({ for await _ in held {} }, begin: grant.begin)

        grant.expire?()
        #expect(grant.given == 1)

        release.finish()
        await task.value
        #expect(grant.given == 1)
    }
}
