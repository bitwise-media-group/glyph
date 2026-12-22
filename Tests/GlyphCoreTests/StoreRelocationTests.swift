// Copyright 2026 BitWise Media Group Ltd
// SPDX-License-Identifier: MIT

import Foundation
import Testing

@testable import GlyphCore

struct StoreRelocationTests {
    let files = FileManager.default
    let root: URL
    let source: URL
    let destination: URL

    init() throws {
        root = files.temporaryDirectory.appendingPathComponent("StoreRelocationTests-\(UUID().uuidString)")
        source = root.appendingPathComponent("group")
        destination = root.appendingPathComponent("support")
        try files.createDirectory(at: source, withIntermediateDirectories: true)
        try files.createDirectory(at: destination, withIntermediateDirectories: true)
    }

    func write(_ text: String, _ name: String, in directory: URL) throws {
        try Data(text.utf8).write(to: directory.appendingPathComponent(name))
    }

    func read(_ name: String, in directory: URL) -> String? {
        (try? Data(contentsOf: directory.appendingPathComponent(name))).map { String(decoding: $0, as: UTF8.self) }
    }

    @Test func movesTheStoreAndItsSidecars() throws {
        defer { try? files.removeItem(at: root) }
        try write("db", "Glyph.store", in: source)
        try write("wal", "Glyph.store-wal", in: source)
        try write("shm", "Glyph.store-shm", in: source)

        let moved = try StoreRelocation.move(storeNamed: "Glyph.store", from: source, to: destination)

        #expect(moved)
        #expect(read("Glyph.store", in: destination) == "db")
        #expect(read("Glyph.store-wal", in: destination) == "wal")
        #expect(read("Glyph.store-shm", in: destination) == "shm")
        #expect(read("Glyph.store.moving", in: destination) == nil)
        #expect(try files.contentsOfDirectory(atPath: source.path).isEmpty)
    }

    @Test func movesAStoreWithoutSidecars() throws {
        defer { try? files.removeItem(at: root) }
        try write("db", "Glyph.store", in: source)

        let moved = try StoreRelocation.move(storeNamed: "Glyph.store", from: source, to: destination)

        #expect(moved)
        #expect(read("Glyph.store", in: destination) == "db")
        #expect(read("Glyph.store-wal", in: destination) == nil)
    }

    @Test func doesNothingOnAFreshInstall() throws {
        defer { try? files.removeItem(at: root) }
        let moved = try StoreRelocation.move(storeNamed: "Glyph.store", from: source, to: destination)

        #expect(!moved)
        #expect(try files.contentsOfDirectory(atPath: destination.path).isEmpty)
    }

    @Test func neverOverwritesAMovedStore() throws {
        defer { try? files.removeItem(at: root) }
        try write("new", "Glyph.store", in: destination)
        try write("old", "Glyph.store", in: source)

        let moved = try StoreRelocation.move(storeNamed: "Glyph.store", from: source, to: destination)

        #expect(!moved)
        #expect(read("Glyph.store", in: destination) == "new")
        #expect(read("Glyph.store", in: source) == "old")
    }

    @Test func replacesWhatAnInterruptedMoveLeft() throws {
        defer { try? files.removeItem(at: root) }
        // An earlier attempt copied a WAL and half the store, then died. The
        // source has since been opened in place and checkpointed (no WAL).
        try write("stale wal", "Glyph.store-wal", in: destination)
        try write("partial", "Glyph.store.moving", in: destination)
        try write("db", "Glyph.store", in: source)

        let moved = try StoreRelocation.move(storeNamed: "Glyph.store", from: source, to: destination)

        #expect(moved)
        #expect(read("Glyph.store", in: destination) == "db")
        #expect(read("Glyph.store-wal", in: destination) == nil)
        #expect(read("Glyph.store.moving", in: destination) == nil)
    }

    @Test func leavesTheSourceWholeWhenTheCopyFails() throws {
        defer { try? files.removeItem(at: root) }
        try write("db", "Glyph.store", in: source)
        try write("wal", "Glyph.store-wal", in: source)
        let missing = root.appendingPathComponent("missing")

        var failed = false
        do { try StoreRelocation.move(storeNamed: "Glyph.store", from: source, to: missing) } catch { failed = true }

        #expect(failed)
        #expect(read("Glyph.store", in: source) == "db")
        #expect(read("Glyph.store-wal", in: source) == "wal")
    }

    @Test func ignoresTheSameDirectory() throws {
        defer { try? files.removeItem(at: root) }
        try write("db", "Glyph.store", in: source)
        let moved = try StoreRelocation.move(storeNamed: "Glyph.store", from: source, to: source)

        #expect(!moved)
        #expect(read("Glyph.store", in: source) == "db")
    }
}
