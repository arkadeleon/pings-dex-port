//
//  EquipmentPicturesView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/17.
//

import AppKit

/// A row of equipment pictures from `EquipmentImages.xcassets`, such as a weapon, or an armor
/// set worn by a man and a woman, each with an optional caption. The exe shows these in its
/// picture boxes when "Display Weapon / Armor Images" is on.
///
/// They're game screenshots, not pixel art, so they scale smoothly, never past their own size.
final class EquipmentPicturesView: NSStackView {
    struct Picture {
        let imageName: String
        var caption: String?
    }

    init() {
        super.init(frame: .zero)
        orientation = .horizontal
        alignment = .top
        spacing = 12
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Shows the pictures that exist, and hides the row when none does.
    func setPictures(_ pictures: [Picture]) {
        let views = pictures.compactMap { picture -> NSView? in
            guard let image = NSImage(named: picture.imageName) else { return nil }
            let imageView = NSImageView(image: image)
            imageView.imageScaling = .scaleProportionallyDown
            imageView.setAccessibilityLabel(picture.caption)
            imageView.wantsLayer = true
            imageView.layer?.cornerRadius = 6
            imageView.layer?.masksToBounds = true
            NSLayoutConstraint.activate([
                imageView.widthAnchor.constraint(equalToConstant: image.size.width),
                imageView.heightAnchor.constraint(equalToConstant: image.size.height),
            ])
            guard let caption = picture.caption else { return imageView }
            let label = NSTextField(labelWithString: caption)
            label.font = .preferredFont(forTextStyle: .caption1)
            label.textColor = .secondaryLabelColor
            let stack = NSStackView(views: [imageView, label])
            stack.orientation = .vertical
            stack.spacing = 4
            return stack
        }
        setViews(views, in: .leading)
        isHidden = views.isEmpty
    }
}
