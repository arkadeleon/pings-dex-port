//
//  PixelImageView.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// An image view for pixel art, scaled with nearest-neighbor sampling so its pixels stay sharp
/// instead of blurring.
public final class PixelImageView: NSImageView {
    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.magnificationFilter = .nearest
        imageScaling = .scaleProportionallyUpOrDown
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

public extension NSImage {
    /// The named game image, drawn with nearest-neighbor sampling wherever it's drawn, such
    /// as in text where no image view can sharpen it.
    static func pixelArt(named name: String) -> NSImage? {
        guard let source = NSImage(named: name) else { return nil }
        return NSImage(size: source.size, flipped: false) { rect in
            NSGraphicsContext.current?.imageInterpolation = .none
            source.draw(in: rect)
            return true
        }
    }
}
