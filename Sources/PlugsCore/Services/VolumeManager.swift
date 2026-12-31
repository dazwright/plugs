import Foundation

/// Represents a mounted external drive available for plugin scanning.
public struct ExternalVolume: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let name: String
    public let path: String
    public let totalCapacityBytes: Int64?
    public let availableCapacityBytes: Int64?

    public init(
        name: String,
        path: String,
        totalCapacityBytes: Int64? = nil,
        availableCapacityBytes: Int64? = nil
    ) {
        self.id = path
        self.name = name
        self.path = path
        self.totalCapacityBytes = totalCapacityBytes
        self.availableCapacityBytes = availableCapacityBytes
    }

    public var url: URL {
        URL(fileURLWithPath: path)
    }
}

/// Discovers mounted external volumes on macOS (`/Volumes/*`).
public enum VolumeManager {
    public static func mountedExternalVolumes() -> [ExternalVolume] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeIsInternalKey,
            .volumeIsLocalKey,
            .volumeIsBrowsableKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey
        ]

        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return []
        }

        var volumes: [ExternalVolume] = []
        for url in urls {
            // Skip root startup disk
            if url.path == "/" { continue }

            let values = try? url.resourceValues(forKeys: Set(keys))
            let isInternal = values?.volumeIsInternal ?? false
            let isBrowsable = values?.volumeIsBrowsable ?? true

            // Include external drives and secondary non-root mounted volumes
            if isInternal && url.path.hasPrefix("/System") { continue }
            if !isBrowsable { continue }

            // Exclude Time Machine local snapshots or virtual installer DMGs only if not under /Volumes
            guard url.path.hasPrefix("/Volumes/") else { continue }

            let name = values?.volumeName ?? url.lastPathComponent
            let total = values?.volumeTotalCapacity.map { Int64($0) }
            let available = values?.volumeAvailableCapacity.map { Int64($0) }

            volumes.append(
                ExternalVolume(
                    name: name,
                    path: url.path,
                    totalCapacityBytes: total,
                    availableCapacityBytes: available
                )
            )
        }

        return volumes.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Checks whether a previously configured external drive path is currently mounted.
    public static func isPathAccessible(_ path: String) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
    }
}
