// AvatarCropView.swift
// TaxPrep for Creatives
//
// Full-screen sheet for repositioning an image before circular crop.
// Drag to pan; tap "Use Photo" to commit.

import SwiftUI
import UIKit

extension UIImage: @retroactive Identifiable {
    public var id: ObjectIdentifier { ObjectIdentifier(self) }
}

struct AvatarCropView: View {
    let sourceImage: UIImage
    let onCommit: (UIImage) -> Void

    @Environment(\.dismiss) private var dismiss

    private let cropSize: CGFloat = 280

    private var displayScale: CGFloat {
        let s = sourceImage.size
        guard s.width > 0, s.height > 0 else { return 1 }
        return cropSize / min(s.width, s.height)
    }

    private var scaledSize: CGSize {
        CGSize(width:  sourceImage.size.width  * displayScale,
               height: sourceImage.size.height * displayScale)
    }

    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black

            // ── Image clipped to circle ───────────────────────────────────
            // 1. Render image at scaledSize, shifted by drag offset.
            // 2. Wrap in a cropSize frame — this is the "viewport".
            //    ZStack centers this frame automatically.
            // 3. clipShape(Circle()) clips to that centered frame.
            Image(uiImage: sourceImage)
                .resizable()
                .frame(width: scaledSize.width, height: scaledSize.height)
                .offset(x: lastOffset.width + offset.width,
                        y: lastOffset.height + offset.height)
                .frame(width: cropSize, height: cropSize)
                .clipShape(Circle())

            // ── Overlay: dark mask + guide ring ───────────────────────────
            // Canvas fills its proposed size. We draw the mask over the
            // entire canvas, then cut the circle out with even-odd fill.
            // The circle is centered in the canvas — same center as the
            // clipped image above, because both are centered in this ZStack.
            Canvas { ctx, size in
                let cx = size.width  / 2
                let cy = size.height / 2
                let r  = cropSize / 2

                // Dark mask with circular hole
                var mask = Path()
                mask.addRect(CGRect(origin: .zero, size: size))
                mask.addEllipse(in: CGRect(x: cx - r, y: cy - r,
                                           width: cropSize, height: cropSize))
                ctx.fill(mask, with: .color(.black.opacity(0.55)),
                         style: FillStyle(eoFill: true))

                // Guide ring
                let ring = Path(ellipseIn: CGRect(x: cx - r, y: cy - r,
                                                   width: cropSize, height: cropSize))
                ctx.stroke(ring, with: .color(.white.opacity(0.6)),
                           style: StrokeStyle(lineWidth: 1.5))
            }
            .allowsHitTesting(false)

            // ── Drag gesture capture ──────────────────────────────────────
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture()
                        .onChanged { offset = $0.translation }
                        .onEnded {
                            lastOffset.width  += $0.translation.width
                            lastOffset.height += $0.translation.height
                            offset = .zero
                        }
                )
        }
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            HStack {
                Button("Cancel") { dismiss() }
                    .foregroundStyle(.white)
                    .padding()
                Spacer()
                Button("Use Photo") { commit() }
                    .bold()
                    .foregroundStyle(.white)
                    .padding()
            }
            .padding(.top, 8)
        }
    }

    private func commit() {
        let finalOffset = CGSize(
            width:  lastOffset.width  + offset.width,
            height: lastOffset.height + offset.height
        )
        let outputSize = CGSize(width: cropSize, height: cropSize)
        let renderer   = UIGraphicsImageRenderer(size: outputSize)

        let cropped = renderer.image { _ in
            UIBezierPath(ovalIn: CGRect(origin: .zero, size: outputSize)).addClip()
            let origin = CGPoint(
                x: (cropSize - scaledSize.width)  / 2 + finalOffset.width,
                y: (cropSize - scaledSize.height) / 2 + finalOffset.height
            )
            sourceImage.draw(in: CGRect(origin: origin, size: scaledSize))
        }

        onCommit(cropped)
        dismiss()
    }
}

#Preview(traits: .sizeThatFitsLayout) {
    let image: UIImage = {
        if let url = Bundle.main.url(forResource: "bakura", withExtension: "jpg"),
           let data = try? Data(contentsOf: url),
           let img  = UIImage(data: data) {
            return img
        }
        return UIImage(systemName: "person.fill")!
    }()
    AvatarCropView(sourceImage: image) { _ in }
}
