import SceneKit

/// SceneKit records every change to a node in the thread's implicit transaction, which keeps the node alive
/// until it is committed. An app's run loop commits it; a command-line tool and its tests never do, so every
/// model stays for the whole run. Anything that hands out a model builds it in here.
func released<T>(_ build: () throws -> T) rethrows -> T {
    try autoreleasepool {
        defer { SCNTransaction.flush() }
        return try build()
    }
}
