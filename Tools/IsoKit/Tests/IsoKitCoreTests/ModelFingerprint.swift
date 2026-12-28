import CryptoKit
import Foundation
import SceneKit

/// A model's geometry, placement and shaders. Renders themselves differ from run to run, so
/// "unchanged art" is checked here. Material colours are left out: under concurrent builds SceneKit
/// can hand back a property's old `contents` right after it was set.
func fingerprint(_ root: SCNNode) -> String {
    var hash = SHA256()
    func feed(_ text: String) {
        hash.update(data: Data(text.utf8))
    }
    root.enumerateHierarchy { node, _ in
        feed("\(node.simdWorldTransform)")
        guard let geometry = node.geometry else { return }
        feed("\(type(of: geometry))")
        for source in geometry.sources {
            feed("\(source.semantic.rawValue)\(source.vectorCount)")
            // A three-component vector sits in sixteen bytes; the fourth is whatever memory held.
            let used = source.componentsPerVector * source.bytesPerComponent
            for index in 0 ..< source.vectorCount {
                let start = source.dataOffset + index * source.dataStride
                hash.update(data: source.data.subdata(in: start ..< start + used))
            }
        }
        for element in geometry.elements {
            hash.update(data: element.data)
        }
        for material in geometry.materials {
            feed(material.name ?? "")
            feed(material.shaderModifiers?.sorted { $0.key.rawValue < $1.key.rawValue }.map(\.value).joined() ?? "")
        }
    }
    return hash.finalize().map { String(format: "%02x", $0) }.joined()
}
