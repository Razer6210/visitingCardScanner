import SwiftUI
import PhotosUI
internal import Combine

// MARK: - Card Scanner Entry View

struct CardScannerView: View {
    @StateObject private var viewModel = CardScannerViewModel()

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: "creditcard.viewfinder")
                        .font(.system(size: 72))
                        .foregroundColor(.accentColor)
                    Text("Visiting Card Scanner")
                        .font(.title2.bold())
                    Text("Extract seller details instantly")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 40)

                Spacer()

                // Action Buttons
                VStack(spacing: 16) {
                    Button(action: { viewModel.showCamera = true }) {
                        Label("Scan with Camera", systemImage: "camera.fill")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.accentColor)
                            .foregroundColor(.white)
                            .cornerRadius(14)
                            .font(.headline)
                    }

                    PhotosPicker(
                        selection: $viewModel.photoPickerItems,
                        maxSelectionCount: 5,
                        matching: .images
                    ) {
                        Label("Choose from Gallery", systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(.secondarySystemBackground))
                            .foregroundColor(.primary)
                            .cornerRadius(14)
                            .font(.headline)
                    }
                }
                .padding(.horizontal, 24)

                // Processing State
                if viewModel.isProcessing {
                    VStack(spacing: 8) {
                        ProgressView()
                        Text("Processing \(viewModel.processingProgress)...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                }

                // Error
                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                        .padding(.horizontal)
                        .multilineTextAlignment(.center)
                }

                Spacer()
            }
            .navigationTitle("Card Scanner")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $viewModel.showCamera) {
                CameraPicker { image in
                    Task { await viewModel.process(images: [image]) }
                }
            }
            .sheet(isPresented: $viewModel.showResults) {
                CardResultsView(results: viewModel.results)
            }
            .onChange(of: viewModel.photoPickerItems) { items in
                Task { await viewModel.processPickerItems(items) }
            }
        }
    }
}

// MARK: - ViewModel

@MainActor
final class CardScannerViewModel: ObservableObject {
    @Published var showCamera = false
    @Published var showResults = false
    @Published var isProcessing = false
    @Published var processingProgress = ""
    @Published var errorMessage: String?
    @Published var results: [CardProcessingResult] = []
    @Published var photoPickerItems: [PhotosPickerItem] = []

    func process(images: [UIImage]) async {
        isProcessing = true
        errorMessage = nil
        processingProgress = "0 / \(images.count)"

        do {
            var processedResults: [CardProcessingResult] = []
            for (idx, image) in images.enumerated() {
                processingProgress = "\(idx + 1) / \(images.count)"
                let result = try await CardProcessingPipeline.shared.process(image: image)
                processedResults.append(result)
            }
            results = processedResults
            showResults = true
        } catch {
            errorMessage = error.localizedDescription
        }

        isProcessing = false
        processingProgress = ""
    }

    func processPickerItems(_ items: [PhotosPickerItem]) async {
        var images: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                images.append(image)
            }
        }
        guard !images.isEmpty else { return }
        await process(images: images)
    }
}

// MARK: - Camera Picker (UIImagePickerController wrapper)

struct CameraPicker: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCapture: onCapture) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}

    class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onCapture: (UIImage) -> Void
        init(onCapture: @escaping (UIImage) -> Void) { self.onCapture = onCapture }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            picker.dismiss(animated: true)
            if let image = info[.originalImage] as? UIImage {
                onCapture(image)
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}
