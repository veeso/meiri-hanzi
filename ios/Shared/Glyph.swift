// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftUI

enum Glyph {
    /// Make Me a Hanzi uses absolute SVG commands with upward-positive Y.
    static func path(_ outline: String) -> Path? {
        var tokens = outline.split(separator: " ").makeIterator()
        func point() -> CGPoint? {
            guard let xToken = tokens.next(), let x = Double(xToken),
                  let yToken = tokens.next(), let y = Double(yToken) else { return nil }
            return CGPoint(x: x, y: 900 - y)
        }
        var path = Path()
        while let command = tokens.next() {
            switch command {
            case "M":
                guard let start = point() else { return nil }
                path.move(to: start)
            case "L":
                guard let end = point() else { return nil }
                path.addLine(to: end)
            case "Q":
                guard let control = point(), let end = point() else { return nil }
                path.addQuadCurve(to: end, control: control)
            case "C":
                guard let first = point(), let second = point(), let end = point() else { return nil }
                path.addCurve(to: end, control1: first, control2: second)
            case "Z":
                path.closeSubpath()
            default:
                return nil
            }
        }
        return path.isEmpty ? nil : path
    }

    /// The widget's outlines, memory-mapped. Nil in the app, which does not bundle them.
    static let bundled: Data? = Bundle.main.url(forResource: "glyphs", withExtension: "txt")
        .flatMap { try? Data(contentsOf: $0, options: .alwaysMapped) }

    /// Every outline of `character` from a `glyphs.txt` line `character<TAB>outline<TAB>outline`.
    /// Nil when the character has no line or any of its outlines is unusable.
    /// The scan slices the mapped bytes, so only the matching line is ever decoded.
    static func outline(of character: String, in data: Data) -> Path? {
        let key = Array(character.utf8) + [0x09]
        guard key.count > 1 else { return nil }
        return data.withUnsafeBytes { bytes -> Path? in
            guard let base = bytes.baseAddress else { return nil }
            var start = 0
            while start < bytes.count {
                var end = bytes.count
                if let newline = memchr(base + start, 0x0A, end - start) {
                    end = base.distance(to: UnsafeRawPointer(newline))
                }
                let line = UnsafeRawBufferPointer(rebasing: bytes[start ..< end])
                if line.starts(with: key) {
                    let outlines = line.dropFirst(key.count).split(separator: 0x09, omittingEmptySubsequences: false)
                        .map { path(String(decoding: $0, as: UTF8.self)) }
                    guard !outlines.isEmpty, !outlines.contains(where: { $0 == nil }) else { return nil }
                    return outlines.reduce(into: Path()) { $0.addPath($1!) }
                }
                start = end + 1
            }
            return nil
        }
    }
}
