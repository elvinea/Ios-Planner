import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct Thumb: View {
    var id: String
    var body: some View {
        if let image = ImageStore.thumb(id) { Image(uiImage: image).resizable().scaledToFill() }
        else { Image(systemName: "photo").foregroundStyle(Color.quiet).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.ground) }
    }
}

/// A row of pictures. Tap one to see it full size. With a binding, each gets a remove button.
struct PictureRow: View {
    var ids: [String]
    var size: CGFloat = 120
    var remove: ((String) -> Void)?
    @State private var open: Opened?
    struct Opened: Identifiable { var id: String }

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(Array(ids.enumerated()), id: \.element) { i, id in
                    Button { open = Opened(id: id) } label: {
                        Thumb(id: id).frame(width: size, height: size).clipShape(.rect(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Screenshot \(i + 1)")
                    .overlay(alignment: .topTrailing) {
                        if let remove {
                            Button { withAnimation { remove(id) } } label: {
                                Image(systemName: "xmark").font(.footnote.weight(.heavy)).foregroundStyle(.white)
                                    .frame(width: 28, height: 28).background(Color.ink, in: .circle)
                                    .frame(width: 44, height: 44).contentShape(.rect)
                            }
                            .accessibilityLabel("Remove screenshot \(i + 1)")
                        }
                    }
                }
            }
        }
        .scrollIndicators(.hidden)
        .fullScreenCover(item: $open) { PictureViewer(ids: ids, current: $0.id) }
    }
}

struct PictureViewer: View {
    var ids: [String]
    @State var current: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        TabView(selection: $current) {
            ForEach(ids, id: \.self) { ZoomPicture(id: $0).tag($0).ignoresSafeArea() }
        }
        .tabViewStyle(.page(indexDisplayMode: ids.count > 1 ? .automatic : .never))
        .background(.black)
        .overlay(alignment: .top) {
            HStack {
                button("xmark", "Close") { dismiss() }
                Spacer()
                button("doc.on.doc", "Copy picture") { UIPasteboard.general.image = ImageStore.full(current) }
            }.padding(.horizontal)
        }
    }
    private func button(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.headline).foregroundStyle(Color.ink).frame(width: 46, height: 46).background(.white, in: .circle)
        }.accessibilityLabel(label)
    }
}

/// Pinch and double-tap zoom, from UIScrollView.
struct ZoomPicture: UIViewRepresentable {
    var id: String
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.maximumZoomScale = 6
        scroll.delegate = context.coordinator
        scroll.showsVerticalScrollIndicator = false
        scroll.showsHorizontalScrollIndicator = false
        let view = context.coordinator.view
        view.image = ImageStore.full(id)
        view.contentMode = .scaleAspectFit
        view.isUserInteractionEnabled = true
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scroll.addSubview(view)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.zoom(_:)))
        tap.numberOfTapsRequired = 2
        view.addGestureRecognizer(tap)
        return scroll
    }
    func updateUIView(_ scroll: UIScrollView, context: Context) {}
    final class Coordinator: NSObject, UIScrollViewDelegate {
        let view = UIImageView()
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { view }
        @objc func zoom(_ tap: UITapGestureRecognizer) {
            guard let scroll = view.superview as? UIScrollView else { return }
            scroll.setZoomScale(scroll.zoomScale > 1 ? 1 : 3, animated: true)
        }
    }
}

/// Paste, photos and camera. Pasted text goes into `text`, pictures into `images`.
struct AddPictures: View {
    @Binding var images: [String]
    @Binding var text: String
    @State private var picked: [PhotosPickerItem] = []
    @State private var camera = false

    var body: some View {
        HStack(spacing: 8) {
            // The system paste button: pastes in one tap, with no "Allow Paste" question.
            PasteButton(supportedContentTypes: [.image, .plainText]) { take($0) }
                .labelStyle(.titleAndIcon).buttonBorderShape(.capsule).tint(.brand).controlSize(.large)
                .accessibilityIdentifier("paste")
            Spacer(minLength: 0)
            PhotosPicker(selection: $picked, maxSelectionCount: 20, matching: .images) { round("photo.on.rectangle") }
                .accessibilityLabel("Add from Photos")
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button { camera = true } label: { round("camera.fill") }.accessibilityLabel("Take a photo")
            }
        }
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            picked = []
            Task { @MainActor in
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { add(image) }
                }
            }
        }
        .fullScreenCover(isPresented: $camera) { Camera { add($0) }.ignoresSafeArea() }
    }

    private func round(_ icon: String) -> some View {
        Image(systemName: icon).font(.title3.weight(.semibold)).foregroundStyle(Color.brandDark)
            .frame(width: 50, height: 50).background(Color.brandSoft, in: .circle)
    }

    private func add(_ image: UIImage) {
        guard let id = ImageStore.save(image) else { return }
        withAnimation { images.append(id) }
    }

    private func take(_ providers: [NSItemProvider]) {
        for provider in providers {
            if provider.canLoadObject(ofClass: UIImage.self) {
                _ = provider.loadObject(ofClass: UIImage.self) { object, _ in
                    guard let image = object as? UIImage else { return }
                    DispatchQueue.main.async { add(image) }
                }
            } else if provider.canLoadObject(ofClass: NSString.self) {
                _ = provider.loadObject(ofClass: NSString.self) { object, _ in
                    guard let string = object as? String else { return }
                    DispatchQueue.main.async { text += (text.isEmpty ? "" : "\n") + string }
                }
            }
        }
    }
}

struct Camera: UIViewControllerRepresentable {
    var done: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: Camera
        init(_ parent: Camera) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.done(image) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    var items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
struct Sharing: Identifiable {
    var id = UUID()
    var items: [Any]
}
