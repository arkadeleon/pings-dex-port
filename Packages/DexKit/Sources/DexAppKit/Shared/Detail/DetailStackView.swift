//
//  DetailStackView.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A detail pane's scrolling column of views, such as a header, stats and titled sections,
/// each as wide as the pane.
public final class DetailStackView: SwipeScrollView {
    private let stackView = NSStackView()

    public init() {
        super.init(frame: .zero)
        hasVerticalScroller = true
        autohidesScrollers = true
        drawsBackground = false

        stackView.orientation = .vertical
        stackView.alignment = .leading
        stackView.spacing = 20
        stackView.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stackView.translatesAutoresizingMaskIntoConstraints = false

        let documentView = FlippedView()
        documentView.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(stackView)
        self.documentView = documentView
        NSLayoutConstraint.activate([
            documentView.topAnchor.constraint(equalTo: contentView.topAnchor),
            documentView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            documentView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            stackView.topAnchor.constraint(equalTo: documentView.topAnchor),
            stackView.bottomAnchor.constraint(equalTo: documentView.bottomAnchor),
            stackView.leadingAnchor.constraint(equalTo: documentView.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: documentView.trailingAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Adds `view` below the others, as wide as the pane minus its margins.
    public func addArrangedSubview(_ view: NSView) {
        stackView.addArrangedSubview(view)
        let insets = stackView.edgeInsets
        view.widthAnchor.constraint(equalTo: stackView.widthAnchor, constant: -(insets.left + insets.right)).isActive = true
    }

    /// Scrolls back to the top, for when the pane shows another entry.
    public func scrollToTop() {
        // The top is above zero by the inset that keeps content clear of the toolbar.
        contentView.scroll(to: NSPoint(x: 0, y: -contentView.contentInsets.top))
        reflectScrolledClipView(contentView)
    }

    /// Scrolls to the bottom of the detail pane.
    public func scrollToBottom() {
        guard let documentView else { return }
        let maxY = max(-contentView.contentInsets.top, documentView.bounds.height - contentView.bounds.height)
        contentView.scroll(to: NSPoint(x: 0, y: maxY))
        reflectScrolledClipView(contentView)
    }

    private func scrollLine(by deltaY: CGFloat) {
        guard let documentView else { return }
        let minY = -contentView.contentInsets.top
        let maxY = max(minY, documentView.bounds.height - contentView.bounds.height)
        let targetY = min(max(contentView.bounds.origin.y + deltaY, minY), maxY)
        contentView.scroll(to: NSPoint(x: 0, y: targetY))
        reflectScrolledClipView(contentView)
    }

    public override var acceptsFirstResponder: Bool { true }

    public override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 126: scrollLine(by: -48) // Up
        case 125: scrollLine(by: 48)  // Down
        case 116: pageUp(nil)         // Page Up
        case 121: pageDown(nil)       // Page Down
        case 115: scrollToTop()       // Home
        case 119: scrollToBottom()    // End
        case 49:                      // Space / Shift+Space
            if event.modifierFlags.contains(.shift) {
                pageUp(nil)
            } else {
                pageDown(nil)
            }
        default: super.keyDown(with: event)
        }
    }
}

/// A titled part of a detail pane, such as one of an item's sub-tables.
public final class DetailSectionView: NSView {
    public let titleField: NSTextField

    public init(title: String, content: NSView) {
        titleField = NSTextField(labelWithString: title)
        super.init(frame: .zero)
        titleField.font = .preferredFont(forTextStyle: .headline)

        let stack = NSStackView(views: [titleField, content])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            content.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// A view whose origin is at the top, so a scroll view's content starts at the top.
public final class FlippedView: NSView {
    public override var isFlipped: Bool { true }
}
