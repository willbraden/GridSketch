import SwiftUI

/// Crop (pan + pinch inside an aspect frame) and overlay a proportion grid.
struct EditorView: View {
    let image: UIImage
    var onNewPhoto: () -> Void

    @State private var gridSize: GridSize = .threeByThree
    @State private var aspect: CropAspect = .square
    @State private var lineColor: LineColor = .white

    // Committed transform, plus the in-flight gesture deltas.
    @State private var steadyScale: CGFloat = 1
    @State private var steadyOffset: CGSize = .zero
    @GestureState private var gestureScale: CGFloat = 1
    @GestureState private var gestureOffset: CGSize = .zero

    @State private var availableSize: CGSize = .zero
    @State private var shareImage: UIImage?
    @State private var isSharing = false

    private var totalScale: CGFloat { max(1, steadyScale * gestureScale) }
    private var totalOffset: CGSize {
        CGSize(width: steadyOffset.width + gestureOffset.width,
               height: steadyOffset.height + gestureOffset.height)
    }

    var body: some View {
        VStack(spacing: 0) {
            canvas
            controls
        }
        .background(Color(.systemBackground))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("New Photo", systemImage: "chevron.backward", action: onNewPhoto)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Export", systemImage: "square.and.arrow.up", action: exportImage)
            }
        }
        .sheet(isPresented: $isSharing) {
            if let shareImage {
                ShareSheet(items: [shareImage])
            }
        }
    }

    private var canvas: some View {
        GeometryReader { geo in
            let size = cropSize(in: geo.size)
            ZStack {
                Color(.secondarySystemBackground)
                CroppedGridView(image: image,
                                frameSize: size,
                                scale: totalScale,
                                offset: totalOffset,
                                divisions: gridSize.rawValue,
                                lineColor: lineColor.color)
                    .gesture(SimultaneousGesture(magnify, drag))
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .onAppear { availableSize = geo.size }
            .onChange(of: geo.size) { _, newValue in availableSize = newValue }
        }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .updating($gestureScale) { value, state, _ in state = value.magnification }
            .onEnded { value in steadyScale = max(1, steadyScale * value.magnification) }
    }

    private var drag: some Gesture {
        DragGesture()
            .updating($gestureOffset) { value, state, _ in state = value.translation }
            .onEnded { value in
                steadyOffset.width += value.translation.width
                steadyOffset.height += value.translation.height
            }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            labeledPicker("Crop") {
                Picker("Crop", selection: $aspect) {
                    ForEach(CropAspect.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .onChange(of: aspect) { _, _ in recenter() }
            }

            labeledPicker("Grid") {
                Picker("Grid", selection: $gridSize) {
                    ForEach(GridSize.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            labeledPicker("Lines") {
                Picker("Lines", selection: $lineColor) {
                    ForEach(LineColor.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
            }
        }
        .padding()
        .background(.bar)
    }

    private func labeledPicker<Content: View>(_ title: String,
                                              @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
    }

    /// Largest rectangle of the chosen aspect that fits the canvas, with padding.
    private func cropSize(in available: CGSize) -> CGSize {
        guard available.width > 0, available.height > 0 else { return .zero }
        let inset: CGFloat = 16
        let maxW = available.width - inset * 2
        let maxH = available.height - inset * 2
        var w = maxW
        var h = w / aspect.ratio
        if h > maxH {
            h = maxH
            w = h * aspect.ratio
        }
        return CGSize(width: w, height: h)
    }

    private func recenter() {
        withAnimation(.easeInOut(duration: 0.2)) {
            steadyScale = 1
            steadyOffset = .zero
        }
    }

    @MainActor private func exportImage() {
        let size = cropSize(in: availableSize)
        guard size.width > 0 else { return }
        let content = CroppedGridView(image: image,
                                      frameSize: size,
                                      scale: steadyScale,
                                      offset: steadyOffset,
                                      divisions: gridSize.rawValue,
                                      lineColor: lineColor.color)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        if let rendered = renderer.uiImage {
            shareImage = rendered
            isSharing = true
        }
    }
}
