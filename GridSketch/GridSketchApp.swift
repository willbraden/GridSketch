import SwiftUI
import PhotosUI

@main
struct GridSketchApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

/// Root screen: pick a photo, then hand off to the editor.
struct ContentView: View {
    @State private var pickerItem: PhotosPickerItem?
    @State private var sourceImage: UIImage?
    @State private var isLoading = false

    var body: some View {
        NavigationStack {
            Group {
                if let image = sourceImage {
                    EditorView(image: image) {
                        sourceImage = nil
                        pickerItem = nil
                    }
                } else {
                    welcome
                }
            }
            .navigationTitle("Grid Sketch")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onChange(of: pickerItem) { _, newItem in
            Task { await load(newItem) }
        }
    }

    private var welcome: some View {
        VStack(spacing: 24) {
            Image(systemName: "grid")
                .font(.system(size: 72))
                .foregroundStyle(.tint)
            VStack(spacing: 8) {
                Text("Proportion Grid")
                    .font(.title2.weight(.bold))
                Text("Drop a 2×2, 3×3, or 4×4 grid over any photo to lay out your drawing.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal)

            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label(isLoading ? "Loading…" : "Choose Photo",
                      systemImage: "photo.on.rectangle.angled")
                    .font(.headline)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(.tint))
                    .foregroundStyle(.white)
            }
            .disabled(isLoading)
        }
        .padding()
    }

    private func load(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        isLoading = true
        defer { isLoading = false }
        if let data = try? await item.loadTransferable(type: Data.self),
           let img = UIImage(data: data) {
            sourceImage = img.normalizedUp()
        }
    }
}
