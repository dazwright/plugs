import Foundation

/// Lightweight semantic version parser and comparator for audio plugin version strings
/// (handles formats like "1.2.3", "v2.4.0-beta1", "3.1.2 (Build 402)", "10.0").
public struct SemanticVersion: Equatable, Comparable, Sendable {
    public let components: [Int]
    public let raw: String

    public init(_ raw: String) {
        self.raw = raw
        let trimmed = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"^[vV]\.?\s*"#, with: "", options: .regularExpression)

        // Extract the leading numeric dot-separated sequence (e.g. "2.4.1" from "2.4.1 (r812)")
        if let range = trimmed.range(of: #"\d+(\.\d+)*"#, options: .regularExpression) {
            let numericPart = String(trimmed[range])
            self.components = numericPart.split(separator: ".").compactMap { Int($0) }
        } else {
            self.components = []
        }
    }

    public var isValid: Bool {
        !components.isEmpty
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        for index in 0..<count {
            let left = index < lhs.components.count ? lhs.components[index] : 0
            let right = index < rhs.components.count ? rhs.components[index] : 0
            if left != right {
                return left < right
            }
        }
        return false
    }

    public static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = SemanticVersion(lhs)
        let right = SemanticVersion(rhs)
        if left.isValid && right.isValid {
            if left < right { return .orderedAscending }
            if right < left { return .orderedDescending }
            return .orderedSame
        }
        return lhs.localizedStandardCompare(rhs)
    }
}
