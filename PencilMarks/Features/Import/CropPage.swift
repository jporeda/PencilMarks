// The page after the shutter: the corners of the paper to move, and Accept or Retake.

import SwiftUI

/// Shows a photo with the page found in it. A drag anywhere moves the corner nearest to the finger,
/// by as much as the finger moves, so the finger need not cover the corner.
struct CropPage: View {
    let photo: PagePhoto
    let onAccept: (PageCorners) -> Void
    let onRetake: () -> Void

    @State private var corners: PageCorners
    @State private var drag: Drag?

    /// A corner under a finger, and where it was when the finger came down.
    private struct Drag {
        let corner: PageCorners.Place
        let start: CGPoint
    }

    init(photo: PagePhoto, found: PageCorners, onAccept: @escaping (PageCorners) -> Void, onRetake: @escaping () -> Void) {
        self.photo = photo
        self.onAccept = onAccept
        self.onRetake = onRetake
        _corners = State(initialValue: found)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("Drag the corners to the page")
                .font(.headline)
                .foregroundStyle(PageColor.cameraText)
                .frame(minHeight: 52)
            Image(decorative: photo.picture, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .overlay { GeometryReader { frame(in: $0.size) } }
                // Room for the corners' circles and a finger beside the photo.
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 12) {
                Button("Retake", action: onRetake).buttonStyle(PageButtonStyle(kind: .card))
                Button("Accept") { onAccept(corners) }.buttonStyle(PageButtonStyle(kind: .solid))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
    }

    private func frame(in size: CGSize) -> some View {
        ZStack {
            Path { path in
                path.addRect(CGRect(origin: .zero, size: size))
                path.addPath(outline(in: size))
            }
            .fill(PageColor.cropDimming, style: FillStyle(eoFill: true))
            outline(in: size).stroke(PageColor.cropLine, lineWidth: 2)
            ForEach(PageCorners.Place.allCases, id: \.self) { corner in
                handle(corner).position(place(corner, in: size))
            }
        }
        .contentShape(Rectangle().inset(by: -24))
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { move($0, in: size) }
            .onEnded { _ in drag = nil })
    }

    private func handle(_ corner: PageCorners.Place) -> some View {
        Circle()
            .fill(drag?.corner == corner ? PageColor.cropLine : PageColor.cropHandle)
            .overlay { Circle().strokeBorder(PageColor.cropLine, lineWidth: 3) }
            .frame(width: 28, height: 28)
            .frame(width: 44, height: 44)
            .accessibilityElement()
            .accessibilityLabel(Self.name(of: corner))
            .accessibilityHint("Swipe up to crop less, or down to crop more")
            .accessibilityAdjustableAction { nudge(corner, outwards: $0 == .increment) }
    }

    private func outline(in size: CGSize) -> Path {
        Path { path in
            path.addLines(PageCorners.Place.allCases.map { place($0, in: size) })
            path.closeSubpath()
        }
    }

    private func place(_ corner: PageCorners.Place, in size: CGSize) -> CGPoint {
        CGPoint(x: corners[corner].x * size.width, y: corners[corner].y * size.height)
    }

    private func move(_ value: DragGesture.Value, in size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let drag = drag ?? {
            let corner = corners.nearest(to: value.startLocation, in: size)
            return Drag(corner: corner, start: corners[corner])
        }()
        self.drag = drag
        corners = corners.moving(drag.corner, to: CGPoint(x: drag.start.x + value.translation.width / size.width,
                                                          y: drag.start.y + value.translation.height / size.height))
    }

    /// Moves a corner a little towards the photo's own corner or towards its middle, for VoiceOver.
    private func nudge(_ corner: PageCorners.Place, outwards: Bool) {
        let edge = PageCorners.whole[corner], share: CGFloat = outwards ? 0.02 : -0.02
        corners = corners.moving(corner, to: CGPoint(x: corners[corner].x + (edge.x * 2 - 1) * share,
                                                     y: corners[corner].y + (edge.y * 2 - 1) * share))
    }

    private static func name(of corner: PageCorners.Place) -> String {
        switch corner {
        case .topLeft: "Top left corner"
        case .topRight: "Top right corner"
        case .bottomRight: "Bottom right corner"
        case .bottomLeft: "Bottom left corner"
        }
    }
}
