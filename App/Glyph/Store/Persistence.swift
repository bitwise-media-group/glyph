// Copyright 2026 BitWise Media Group Ltd
// SPDX-License-Identifier: MIT

import Foundation
import GlyphCore
import SwiftData
import os

enum Persistence {
    static let schema = Schema([GlucoseReading.self, Sensor.self, BloodReading.self])
    static let storeName = "Glyph.store"

    private static let log = Logger(subsystem: "uk.co.bitwisemedia.glyph", category: "store")

    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let configuration =
            inMemory
            ? ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            : ModelConfiguration(schema: schema, url: storeURL(), cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            fatalError("Could not open the Glyph store: \(error)")
        }
    }

    /// The store lives in the app's own Application Support directory, not
    /// the App Group container. iOS kills a suspended app that holds a SQLite
    /// lock in a shared container (`0xdead10cc`), and Bluetooth wakes Glyph
    /// to save in the background every minute. No extension opens the store:
    /// the widgets read `widget-snapshot.json`.
    ///
    /// Earlier builds kept it in the App Group container, so it is moved
    /// from there first. If the move fails, the old copy is opened in place
    /// and the move is tried again at the next launch.
    private static func storeURL() -> URL {
        let directory = URL.applicationSupportDirectory
        let url = directory.appending(path: storeName)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            log.error("could not create Application Support: \(error.localizedDescription, privacy: .public)")
        }
        guard
            let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.identifier)
        else { return url }
        do {
            if try StoreRelocation.move(storeNamed: storeName, from: group, to: directory) {
                log.notice("moved the store out of the App Group container")
            }
            return url
        } catch {
            log.error("could not move the store, opening it in place: \(error.localizedDescription, privacy: .public)")
            return group.appending(path: storeName)
        }
    }
}
