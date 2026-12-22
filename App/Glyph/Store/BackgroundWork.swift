// Copyright 2026 BitWise Media Group Ltd
// SPDX-License-Identifier: MIT

import UIKit

/// Keeps Glyph running until a piece of store work ends, so iOS doesn't
/// suspend it partway through a SQLite transaction. Bluetooth wakes Glyph in
/// the background about once a minute, and every wake fetches and saves.
///
/// Apple's remedy for `0xdead10cc` (a suspended app holding a file lock):
/// ask for background time before the work starts, and end it as soon as
/// the work is done. Assertions nest, so callers needn't know about each
/// other.
enum BackgroundWork {
    static func run<T>(_ name: String, _ work: () throws -> T) rethrows -> T {
        let assertion = Assertion(name)
        defer { assertion.end() }
        return try work()
    }

    static func run<T>(_ name: String, _ work: () async throws -> T) async rethrows -> T {
        let assertion = Assertion(name)
        defer { assertion.end() }
        return try await work()
    }

    /// One background task, ended once: by the work finishing, or by iOS
    /// running out of time first.
    private final class Assertion {
        private var identifier = UIBackgroundTaskIdentifier.invalid

        init(_ name: String) {
            identifier = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in self?.end() }
        }

        func end() {
            guard identifier != .invalid else { return }
            UIApplication.shared.endBackgroundTask(identifier)
            identifier = .invalid
        }
    }
}
