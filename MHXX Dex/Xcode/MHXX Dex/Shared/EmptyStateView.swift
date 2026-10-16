//
//  EmptyStateView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A centered message for a pane with nothing to show, such as "No Selection".
final class EmptyStateView: NSView {
    let titleField = NSTextField(labelWithString: "")
    let messageField = NSTextField(wrappingLabelWithString: "")

    var title: String {
        get { titleField.stringValue }
        set { titleField.stringValue = newValue }
    }

    var message: String {
        get { messageField.stringValue }
        set {
            messageField.stringValue = newValue
            messageField.isHidden = newValue.isEmpty
        }
    }

    init(title: String = "", message: String = "") {
        super.init(frame: .zero)

        titleField.font = .preferredFont(forTextStyle: .title3)
        titleField.textColor = .secondaryLabelColor
        titleField.alignment = .center
        messageField.font = .preferredFont(forTextStyle: .body)
        messageField.textColor = .tertiaryLabelColor
        messageField.alignment = .center

        let stack = NSStackView(views: [titleField, messageField])
        stack.orientation = .vertical
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20),
        ])

        self.title = title
        self.message = message
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
