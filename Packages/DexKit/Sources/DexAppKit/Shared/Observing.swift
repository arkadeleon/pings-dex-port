//
//  Observing.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation
import Observation

/// Calls `body` with `value()` now and again whenever the observable state it reads changes
/// to a different value, until the returned task is cancelled.
///
/// This is for side effects, such as running a query or changing a selection, which must not
/// happen in AppKit's tracked layout methods. The owner keeps the task and cancels it when its
/// view goes away.
@MainActor
public func observeChanges<Value: Equatable & Sendable>(
    _ value: @escaping @MainActor @Sendable () -> Value,
    _ body: @escaping @MainActor (Value) -> Void
) -> Task<Void, Never> {
    Task { @MainActor in
        var last: Value?
        for await current in Observations(value) {
            if current != last {
                last = current
                body(current)
            }
        }
    }
}
