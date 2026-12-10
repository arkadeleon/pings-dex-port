//
//  SwipeScrollView.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/12/10.
//

import AppKit

/// A scroll view that tracks two-finger horizontal trackpad swipes at its horizontal edges
/// to navigate Back and Forward in a `DexMainWindowController`, as Safari and Finder do.
open class SwipeScrollView: NSScrollView {
    public override func scrollWheel(with event: NSEvent) {
        guard NSEvent.isSwipeTrackingFromScrollEventsEnabled,
              event.phase == .began,
              event.momentumPhase.isEmpty,
              abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY),
              abs(event.scrollingDeltaX) > 0,
              let navigator = (window?.windowController as? DexMainWindowController)?.navigator else {
            super.scrollWheel(with: event)
            return
        }

        let canGoBack = navigator.canGoBack
        let canGoForward = navigator.canGoForward
        guard canGoBack || canGoForward else {
            super.scrollWheel(with: event)
            return
        }

        // Only hijack a horizontal swipe when this scroll view is already at that horizontal edge,
        // so wide tables still scroll horizontally without interference.
        let wantsBack = event.scrollingDeltaX > 0
        if wantsBack && (!canGoBack || canScrollLeft) {
            super.scrollWheel(with: event)
            return
        }
        if !wantsBack && (!canGoForward || canScrollRight) {
            super.scrollWheel(with: event)
            return
        }

        var didNavigate = false
        event.trackSwipeEvent(
            options: .lockDirection,
            dampenAmountThresholdMin: canGoForward ? -1.0 : 0.0,
            max: canGoBack ? 1.0 : 0.0
        ) { gestureAmount, phase, _, _ in
            guard phase == .ended, !didNavigate else { return }
            if gestureAmount > 0, navigator.canGoBack {
                didNavigate = true
                navigator.goBack()
            } else if gestureAmount < 0, navigator.canGoForward {
                didNavigate = true
                navigator.goForward()
            }
        }
    }

    private var canScrollLeft: Bool {
        guard let documentView else { return false }
        return contentView.bounds.minX > documentView.bounds.minX + 1
    }

    private var canScrollRight: Bool {
        guard let documentView else { return false }
        return contentView.bounds.maxX < documentView.bounds.maxX - 1
    }
}
