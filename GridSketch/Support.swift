import SwiftUI

// MARK: - Options

enum GridSize: Int, CaseIterable, Identifiable {
    case twoByTwo = 2
    case threeByThree = 3
    case fourByFour = 4

    var id: Int { rawValue }
    var label: String { "\(rawValue)×\(rawValue)" }
}

enum CropAspect: CaseIterable, Identifiable {
    case square, portrait, landscape

    var id: Self { self }

    /// width / height
    var ratio: CGFloat {
        switch self {
        case .square: return 1
        case .portrait: return 3.0 / 4.0
        case .landscape: return 4.0 / 3.0
        }
    }

    var label: String {
        switch self {
        case .square: return "1:1"
        case .portrait: return "3:4"
        case .landscape: return "4:3"
        }
    }
}

enum LineColor: CaseIterable, Identifiable {
    case white, black, red

    var id: Self { self }

    var label: String {
        switch self {
        case .white: return "White"
        case .black: return "Black"
        case .red: return "Red"
        }
    }

    var color: Color {
        switch self {
        case .white: return .white
        case .black: return .black
        case .red: return .red
        }
    }
}

// MARK: - Grid overlay

/// Draws `divisions` × `divisions` evenly spaced lines plus an outer border.
struct GridOverlay: View {
    let divisions: Int
    var color: Color = .white
    var lineWidth: CGFloat = 1.5

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            Path { path in
                for i in 1..<divisions {
                    let x = w * CGFloat(i) / CGFloat(divisions)
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: h))

                    let y = h * CGFloat(i) / CGFloat(divisions)
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: w, y: y))
                }
                path.addRect(CGRect(origin: .zero, size: geo.size))
            }
            // Soft contrasting shadow keeps the lines visible over busy photos.
            .stroke(color, lineWidth: lineWidth)
            .shadow(color: .black.opacity(0.35), radius: 0.5)
        }
        .allowsHitTesting(false)
    }
}

/// The cropped photo with the grid on top. Used both on screen and for export,
/// so what you see is exactly what gets rendered.
struct CroppedGridView: View {
    let image: UIImage
    let frameSize: CGSize
    let scale: CGFloat
    let offset: CGSize
    let divisions: Int
    let lineColor: Color

    var body: some View {
        ZStack {
            Color.black
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: frameSize.width, height: frameSize.height)
                .scaleEffect(scale)
                .offset(offset)
            GridOverlay(divisions: divisions, color: lineColor)
        }
        .frame(width: frameSize.width, height: frameSize.height)
        .clipped()
    }
}

// MARK: - Helpers

extension UIImage {
    /// Returns a copy with orientation baked into the pixels so cropping math
    /// doesn't fight EXIF rotation.
    func normalizedUp() -> UIImage {
        guard imageOrientation != .up else { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

/// Wraps UIActivityViewController so the user can save to Photos or share.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
