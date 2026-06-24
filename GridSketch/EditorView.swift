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
    @State private var shareItem: ShareItem?
    @State private var isSaving = false
    @State private var saveOutcome: SaveOutcome?
    @State private var showSaveOutcome = false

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
        .onChange(of: aspect) { _, _ in recenter() }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("New Photo", systemImage: "chevron.backward", action: onNewPhoto)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Share", systemImage: "square.and.arrow.up", action: exportImage)
            }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: [item.image])
        }
        .alert(saveOutcome?.title ?? "", isPresented: $showSaveOutcome, presenting: saveOutcome) { _ in
            Button("OK", role: .cancel) {}
        } message: { outcome in
            Text(outcome.message)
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
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                menuSelector(title: "Crop", value: aspect.label) {
                    Picker("Crop", selection: $aspect) {
                        ForEach(CropAspect.allCases) { Text($0.label).tag($0) }
                    }
                }
                menuSelector(title: "Grid", value: gridSize.label) {
                    Picker("Grid", selection: $gridSize) {
                        ForEach(GridSize.allCases) { Text($0.label).tag($0) }
                    }
                }
                menuSelector(title: "Lines", value: lineColor.label) {
                    Picker("Lines", selection: $lineColor) {
                        ForEach(LineColor.allCases) { Text($0.label).tag($0) }
                    }
                }
            }

            Button(action: save) {
                Label(isSaving ? "Saving…" : "Save to Photos",
                      systemImage: "square.and.arrow.down")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isSaving)
        }
        .padding()
        .background(.bar)
    }

    /// A compact pull-down button showing a field title and its current value.
    private func menuSelector<Content: View>(title: String,
                                             value: String,
                                             @ViewBuilder content: () -> Content) -> some View {
        Menu {
            content()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    Text(value)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )
        }
        .buttonStyle(.plain)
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

    /// Rasterizes the current crop + grid at the on-screen frame size.
    @MainActor private func renderedImage() -> UIImage? {
        let size = cropSize(in: availableSize)
        guard size.width > 0 else { return nil }
        let content = CroppedGridView(image: image,
                                      frameSize: size,
                                      scale: steadyScale,
                                      offset: steadyOffset,
                                      divisions: gridSize.rawValue,
                                      lineColor: lineColor.color)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        return renderer.uiImage
    }

    private func exportImage() {
        if let rendered = renderedImage() {
            shareItem = ShareItem(image: rendered)
        }
    }

    private func save() {
        guard let rendered = renderedImage() else { return }
        isSaving = true
        Task {
            let result = await saveImageToPhotos(rendered)
            isSaving = false
            switch result {
            case .success:
                saveOutcome = SaveOutcome(title: "Saved",
                                          message: "Your gridded image was added to Photos.")
            case .failure(let error):
                saveOutcome = SaveOutcome(title: "Couldn’t Save",
                                          message: error.localizedDescription)
            }
            showSaveOutcome = true
        }
    }
}
