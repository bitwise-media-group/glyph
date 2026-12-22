// Copyright 2026 BitWise Media Group Ltd
// SPDX-License-Identifier: MIT

import Foundation

/// Moves a SQLite store, with its `-wal` and `-shm` files, from one
/// directory to another. Nothing may have the store open while it runs.
///
/// It copies, then deletes the source, so an interrupted move leaves the
/// source whole. The main file arrives last, through a rename, so its
/// presence at the destination means the move finished.
public enum StoreRelocation {
    static let sidecarSuffixes = ["-wal", "-shm"]

    /// Moves the store `name` from `source` to `destination` (which must
    /// exist), unless the destination already has it. Returns whether it
    /// moved anything.
    ///
    /// If this throws, the destination has no store and the source is
    /// untouched: open the store at the source, and call this again on the
    /// next launch.
    @discardableResult
    public static func move(
        storeNamed name: String, from source: URL, to destination: URL, fileManager: FileManager = .default
    ) throws -> Bool {
        guard source.standardizedFileURL != destination.standardizedFileURL else { return false }
        let target = destination.appendingPathComponent(name)
        guard !fileManager.fileExists(atPath: target.path) else { return false }
        let original = source.appendingPathComponent(name)
        guard fileManager.fileExists(atPath: original.path) else { return false }

        // Replace whatever an interrupted earlier attempt left behind.
        for suffix in sidecarSuffixes {
            let from = source.appendingPathComponent(name + suffix)
            let to = destination.appendingPathComponent(name + suffix)
            if fileManager.fileExists(atPath: to.path) { try fileManager.removeItem(at: to) }
            if fileManager.fileExists(atPath: from.path) { try fileManager.copyItem(at: from, to: to) }
        }
        let staging = destination.appendingPathComponent(name + ".moving")
        if fileManager.fileExists(atPath: staging.path) { try fileManager.removeItem(at: staging) }
        try fileManager.copyItem(at: original, to: staging)
        try fileManager.moveItem(at: staging, to: target)

        // The copy is complete, so a failed clean-up only wastes space. The
        // main file goes first: sidecars without it are inert.
        for suffix in [""] + sidecarSuffixes {
            try? fileManager.removeItem(at: source.appendingPathComponent(name + suffix))
        }
        return true
    }
}
