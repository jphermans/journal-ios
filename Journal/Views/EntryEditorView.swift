import SwiftUI
import PhotosUI
import AVFoundation
import Speech
import Observation
import PencilKit
import UIKit

private struct EditorAlert {
    var title: String
    var message: String
    var showsSettings: Bool
}

struct EntryEditorView: View {
    let store: JournalStore
    private let original: JournalEntry?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var draft: JournalEntry
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var alert: EditorAlert?
    @State private var calendarStatus: ServiceStatus = .idle
    @State private var reminderStatus: ServiceStatus = .idle
    @State private var showDeleteConfirm = false
    @State private var voice = VoiceMemoController()
    @State private var drawing = PKDrawing()

    init(store: JournalStore, entry: JournalEntry?) {
        self.store = store
        self.original = entry
        _draft = State(initialValue: entry ?? JournalEntry())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metric.l) {
                    headerCard
                    writingCard

                    if store.settings.pencilEnabled {
                        pencilCard
                    }

                    photoCard
                    voiceCard
                    actionsCard

                    if original != nil {
                        deleteButton
                    }
                }
                .padding(.horizontal, Metric.m)
                .padding(.vertical, Metric.l)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .background(Color.paper.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(original == nil ? "New entry" : "Edit entry")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .keyboardShortcut("s", modifiers: .command)
                        .disabled(
                            !draft.hasContent
                                && drawing.strokes.isEmpty
                        )
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(
                onCapture: { image in
                    if let name = MediaStore.savePhoto(image) {
                        draft.photoFiles.append(name)
                    }
                    showCamera = false
                },
                onCancel: { showCamera = false }
            )
            .ignoresSafeArea()
        }
        .alert(
            alert?.title ?? "Note",
            isPresented: Binding(
                get: { alert != nil },
                set: { newValue in
                    if !newValue { alert = nil }
                }
            ),
            presenting: alert
        ) { current in
            Button("OK", role: .cancel) { alert = nil }
            if current.showsSettings {
                Button("Open Settings") {
                    openSettings()
                    alert = nil
                }
            }
        } message: { current in
            Text(current.message)
        }
        .confirmationDialog(
            "Delete this entry?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete entry", role: .destructive) { deleteOriginal() }
            Button("Keep it", role: .cancel) {}
        } message: {
            Text("The words, photos and voice note in this entry are removed from this device.")
        }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            Task { await loadPicked(items) }
        }
        .task {
            if let name = draft.voiceFile {
                voice.attach(fileName: name)
                voice.transcript = draft.transcript
            }
        }
        .onDisappear {
            voice.tearDown()
        }
    }

    // MARK: - Cards

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: Metric.s) {
            Text(
                draft.createdAt,
                format: .dateTime
                    .weekday(.wide)
                    .day()
                    .month(.wide)
                    .year()
                    .hour()
                    .minute()
            )
            .font(.journalCaption)
            .foregroundStyle(Color.inkSoft)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Metric.xs) {
                    ForEach(Mood.allCases) { mood in
                        MoodChip(
                            mood: mood,
                            isSelected: draft.mood == mood
                        ) {
                            withAnimation(.snappy) {
                                draft.mood = mood
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard()
    }

    private var writingCard: some View {
        VStack(alignment: .leading, spacing: Metric.s) {
            TextField(
                "A title, if you want one",
                text: $draft.title
            )
            .font(.journalTitle)
            .foregroundStyle(Color.ink)
            .textFieldStyle(.plain)

            Rectangle()
                .fill(Color.rule)
                .frame(height: 1)

            PaperWritingField(
                text: $draft.body,
                placeholder: "What happened today?",
                style: store.settings.noteBackground
            )

            Text(
                draft.wordCount == 1
                    ? "1 word"
                    : "\(draft.wordCount) words"
            )
            .font(.journalCaption)
            .foregroundStyle(Color.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard()
    }

    private var pencilCard: some View {
        SectionCard(
            title: featureText("Pencil"),
            systemImage: "pencil.tip"
        ) {
            SwiftUI.Text(
                verbatim: featureText(
                    "Draw with Apple Pencil or your finger. The drawing is saved as a photo in this entry."
                )
            )
            .font(.journalCaption)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)

            ZStack {
                NotePaperBackground(
                    style: store.settings.noteBackground
                )

                PencilDrawingCanvas(drawing: $drawing)
            }
            .aspectRatio(4 / 3, contentMode: .fit)
            .clipShape(
                RoundedRectangle(
                    cornerRadius: Metric.chipRadius,
                    style: .continuous
                )
            )
            .overlay {
                RoundedRectangle(
                    cornerRadius: Metric.chipRadius,
                    style: .continuous
                )
                .strokeBorder(Color.rule, lineWidth: 1)
            }

            if !drawing.strokes.isEmpty {
                Button(role: .destructive) {
                    drawing = PKDrawing()
                } label: {
                    SwiftUI.Label {
                        SwiftUI.Text(
                            verbatim: featureText("Clear drawing")
                        )
                    } icon: {
                        Image(systemName: "eraser")
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(Color.seal)
            }
        }
    }

    private var photoCard: some View {
        SectionCard(
            title: "Photos",
            systemImage: "photo.on.rectangle.angled"
        ) {
            if !draft.photoFiles.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Metric.xs) {
                        ForEach(draft.photoFiles, id: \.self) { name in
                            StoredPhoto(name: name) {
                                draft.photoFiles.removeAll {
                                    $0 == name
                                }
                            }
                        }
                    }
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: Metric.s) {
                    choosePhotosButton
                    cameraButton
                }

                VStack(alignment: .leading, spacing: Metric.s) {
                    choosePhotosButton
                    cameraButton
                }
            }
        }
    }

    private var choosePhotosButton: some View {
        PhotosPicker(
            selection: $pickerItems,
            maxSelectionCount: 4,
            matching: .images
        ) {
            Label(
                "Choose photos",
                systemImage: "photo.on.rectangle"
            )
            .font(.subheadline.weight(.semibold))
            .frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(Color.accent)
    }

    private var cameraButton: some View {
        Button {
            Task { await requestCamera() }
        } label: {
            Label(
                cameraAvailable ? "Take photo" : "No camera",
                systemImage: "camera"
            )
            .font(.subheadline.weight(.semibold))
            .frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(Color.accent)
        .disabled(!cameraAvailable)
    }

    private var voiceCard: some View {
        SectionCard(
            title: "Voice note",
            systemImage: "waveform"
        ) {
            HStack(spacing: Metric.s) {
                Button {
                    Task { await toggleRecording() }
                } label: {
                    Label(
                        voice.isRecording ? "Stop" : "Record",
                        systemImage: voice.isRecording
                            ? "stop.circle.fill"
                            : "mic.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(
                    voice.isRecording
                        ? Color.seal
                        : Color.accent
                )

                if voice.isRecording || voice.elapsed > 0 {
                    Text(voice.elapsedText)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Color.inkSoft)
                }

                if voice.isTranscribing {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            if let file = draft.voiceFile,
               !voice.isRecording {
                HStack(spacing: Metric.s) {
                    Button {
                        voice.togglePlayback()
                    } label: {
                        Label(
                            voice.isPlaying ? "Pause" : "Play",
                            systemImage: voice.isPlaying
                                ? "pause.fill"
                                : "play.fill"
                        )
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color.accent)

                    Button(role: .destructive) {
                        removeVoice(named: file)
                    } label: {
                        Label("Remove", systemImage: "trash")
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color.seal)
                }
            }

            if let message = voice.message {
                Text(message)
                    .font(.journalCaption)
                    .foregroundStyle(Color.seal)
            }

            if !voice.transcript.isEmpty {
                Text(voice.transcript)
                    .font(.journalReading)
                    .foregroundStyle(Color.ink)
                    .padding(Metric.s)
                    .frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )
                    .background(
                        Color.paper,
                        in: RoundedRectangle(
                            cornerRadius: Metric.chipRadius,
                            style: .continuous
                        )
                    )
            }
        }
    }

    private var actionsCard: some View {
        SectionCard(
            title: "Send it somewhere",
            systemImage: "arrow.up.forward.square"
        ) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Metric.s) {
                    calendarButton
                    reminderButton
                }

                VStack(alignment: .leading, spacing: Metric.s) {
                    calendarButton
                    reminderButton
                }
            }

            statusLine(calendarStatus)
            statusLine(reminderStatus)
        }
    }

    private var calendarButton: some View {
        Button {
            Task {
                calendarStatus = .working
                calendarStatus = await store.addToCalendar(draft)
            }
        } label: {
            Label(
                "Add to calendar",
                systemImage: "calendar.badge.plus"
            )
            .font(.subheadline.weight(.semibold))
            .frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(Color.accent)
        .disabled(
            !draft.hasContent
                || calendarStatus == .working
        )
    }

    private var reminderButton: some View {
        Button {
            Task {
                reminderStatus = .working
                reminderStatus = await store.addToReminders(draft)
            }
        } label: {
            Label("Add reminder", systemImage: "checklist")
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(Color.accent)
        .disabled(
            !draft.hasContent
                || reminderStatus == .working
        )
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            showDeleteConfirm = true
        } label: {
            Label("Delete entry", systemImage: "trash")
                .font(.subheadline.weight(.semibold))
                .frame(
                    maxWidth: .infinity,
                    minHeight: 44
                )
        }
        .buttonStyle(.bordered)
        .tint(Color.seal)
    }

    @ViewBuilder
    private func statusLine(
        _ status: ServiceStatus
    ) -> some View {
        switch status {
        case .idle:
            EmptyView()

        case .working:
            HStack(spacing: Metric.xs) {
                ProgressView()
                    .controlSize(.small)

                Text("Working…")
                    .font(.journalCaption)
                    .foregroundStyle(Color.inkSoft)
            }

        case .success(let message):
            Label(
                message,
                systemImage: "checkmark.circle.fill"
            )
            .font(.journalCaption)
            .foregroundStyle(Color.moss)

        case .failure(let message):
            Label(
                message,
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(.journalCaption)
            .foregroundStyle(Color.seal)
        }
    }

    // MARK: - Media

    private var cameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    private func requestCamera() async {
        guard cameraAvailable else {
            alert = EditorAlert(
                title: "No camera",
                message: "This device has no camera available.",
                showsSettings: false
            )
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true

        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(
                for: .video
            )

            if granted {
                showCamera = true
            } else {
                cameraBlockedAlert()
            }

        case .denied, .restricted:
            cameraBlockedAlert()

        @unknown default:
            cameraBlockedAlert()
        }
    }

    private func cameraBlockedAlert() {
        alert = EditorAlert(
            title: "Camera access is off",
            message: "Allow camera access in Settings to take photos for your entries.",
            showsSettings: true
        )
    }

    private func loadPicked(
        _ items: [PhotosPickerItem]
    ) async {
        var failures = 0

        for item in items {
            do {
                guard let data = try await item.loadTransferable(
                    type: Data.self
                ),
                let image = UIImage(data: data) else {
                    failures += 1
                    continue
                }

                if let name = MediaStore.savePhoto(image) {
                    draft.photoFiles.append(name)
                } else {
                    failures += 1
                }
            } catch {
                failures += 1
            }
        }

        pickerItems = []

        if failures > 0 {
            alert = EditorAlert(
                title: "Photo not saved",
                message: "Journal could not save one of the chosen photos.",
                showsSettings: false
            )
        }
    }

    private func toggleRecording() async {
        if voice.isRecording {
            await voice.stopRecording()
            draft.voiceFile = voice.fileName
            draft.transcript = voice.transcript
            return
        }

        if voice.isPlaying {
            voice.togglePlayback()
        }

        await voice.startRecording()

        guard voice.isRecording else {
            if voice.blockedByPermission {
                alert = EditorAlert(
                    title: "Microphone is off",
                    message: voice.message
                        ?? "Allow microphone access in Settings to record a voice note.",
                    showsSettings: true
                )
            }
            return
        }

        draft.voiceFile = voice.fileName
        draft.transcript = ""
    }

    private func removeVoice(named name: String) {
        voice.reset()
        draft.voiceFile = nil
        draft.transcript = ""
    }

    // MARK: - Saving

    private func save() {
        guard draft.hasContent || !drawing.strokes.isEmpty else {
            return
        }

        if voice.isRecording {
            Task {
                await voice.stopRecording()
                draft.voiceFile = voice.fileName
                draft.transcript = voice.transcript

                guard attachDrawingToDraft() else {
                    return
                }

                store.upsert(draft)
                dismiss()
            }
            return
        }

        guard attachDrawingToDraft() else {
            return
        }

        store.upsert(draft)
        dismiss()
    }

    private func attachDrawingToDraft() -> Bool {
        guard !drawing.strokes.isEmpty else {
            return true
        }

        guard let image = renderedDrawingImage(),
              let name = MediaStore.savePhoto(image) else {
            alert = EditorAlert(
                title: featureText("Drawing not saved"),
                message: featureText(
                    "Journal could not save the Pencil drawing."
                ),
                showsSettings: false
            )
            return false
        }

        draft.photoFiles.append(name)
        drawing = PKDrawing()
        return true
    }

    private func renderedDrawingImage() -> UIImage? {
        let drawingBounds = drawing.bounds

        guard !drawingBounds.isNull,
              !drawingBounds.isEmpty,
              drawingBounds.width > 0,
              drawingBounds.height > 0 else {
            return nil
        }

        let margin: CGFloat = 24
        let renderBounds = drawingBounds.insetBy(
            dx: -margin,
            dy: -margin
        )

        guard renderBounds.width > 0,
              renderBounds.height > 0 else {
            return nil
        }

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 2
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(
            size: renderBounds.size,
            format: format
        )

        return renderer.image { rendererContext in
            let context = rendererContext.cgContext
            context.setFillColor(UIColor(Color.surface).cgColor)
            context.fill(
                CGRect(
                    origin: .zero,
                    size: renderBounds.size
                )
            )

            drawPaperPattern(
                in: context,
                size: renderBounds.size
            )

            let drawingImage = drawing.image(
                from: renderBounds,
                scale: format.scale
            )
            drawingImage.draw(
                in: CGRect(
                    origin: .zero,
                    size: renderBounds.size
                )
            )
        }
    }

    private func drawPaperPattern(
        in context: CGContext,
        size: CGSize
    ) {
        let step: CGFloat = 30
        let color = UIColor(Color.rule).cgColor

        context.saveGState()
        defer { context.restoreGState() }

        context.setStrokeColor(color)
        context.setFillColor(color)
        context.setLineWidth(1)

        switch store.settings.noteBackground {
        case .ruled:
            for y in stride(
                from: step,
                through: size.height,
                by: step
            ) {
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(
                    to: CGPoint(x: size.width, y: y)
                )
            }
            context.strokePath()

        case .grid:
            for y in stride(
                from: step,
                through: size.height,
                by: step
            ) {
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(
                    to: CGPoint(x: size.width, y: y)
                )
            }

            for x in stride(
                from: step,
                through: size.width,
                by: step
            ) {
                context.move(to: CGPoint(x: x, y: 0))
                context.addLine(
                    to: CGPoint(x: x, y: size.height)
                )
            }
            context.strokePath()

        case .dotted:
            let radius: CGFloat = 1.4

            for y in stride(
                from: step,
                through: size.height,
                by: step
            ) {
                for x in stride(
                    from: step,
                    through: size.width,
                    by: step
                ) {
                    context.fillEllipse(
                        in: CGRect(
                            x: x - radius,
                            y: y - radius,
                            width: radius * 2,
                            height: radius * 2
                        )
                    )
                }
            }

        case .plain:
            break
        }
    }

    private func deleteOriginal() {
        guard let original else {
            return
        }

        store.delete(original.id)
        dismiss()
    }

    private func openSettings() {
        guard let url = URL(
            string: UIApplication.openSettingsURLString
        ) else {
            return
        }

        UIApplication.shared.open(url)
    }

    private func featureText(_ source: String) -> String {
        PaperFeatureLocalization.localized(
            source,
            locale: locale
        )
    }
}

private struct StoredPhoto: View {
    let name: String
    var onRemove: () -> Void

    @State private var image: UIImage?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "photo")
                        .font(.title2)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            .frame(width: 104, height: 104)
            .background(Color.rule.opacity(0.4))
            .clipShape(
                RoundedRectangle(
                    cornerRadius: 12,
                    style: .continuous
                )
            )
            .overlay(
                RoundedRectangle(
                    cornerRadius: 12,
                    style: .continuous
                )
                .strokeBorder(Color.rule, lineWidth: 1)
            )

            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(
                        Color.paper,
                        Color.ink.opacity(0.85)
                    )
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Remove photo")
        }
        .task {
            image = MediaStore.photo(named: name)
        }
    }
}

private struct PencilDrawingCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = .anyInput
        canvas.drawing = drawing
        canvas.delegate = context.coordinator
        canvas.tool = PKInkingTool(
            .pen,
            color: .label,
            width: 5
        )

        let toolPicker = PKToolPicker()
        toolPicker.addObserver(canvas)
        toolPicker.setVisible(
            true,
            forFirstResponder: canvas
        )
        context.coordinator.toolPicker = toolPicker

        DispatchQueue.main.async {
            canvas.becomeFirstResponder()
        }

        return canvas
    }

    func updateUIView(
        _ uiView: PKCanvasView,
        context: Context
    ) {
        context.coordinator.parent = self

        if uiView.drawing.dataRepresentation()
            != drawing.dataRepresentation() {
            uiView.drawing = drawing
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    static func dismantleUIView(
        _ uiView: PKCanvasView,
        coordinator: Coordinator
    ) {
        coordinator.toolPicker?.setVisible(
            false,
            forFirstResponder: uiView
        )
        coordinator.toolPicker?.removeObserver(uiView)
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: PencilDrawingCanvas
        var toolPicker: PKToolPicker?

        init(parent: PencilDrawingCanvas) {
            self.parent = parent
        }

        func canvasViewDrawingDidChange(
            _ canvasView: PKCanvasView
        ) {
            parent.drawing = canvasView.drawing
        }
    }
}

private struct CameraPicker: UIViewControllerRepresentable {
    var onCapture: (UIImage) -> Void
    var onCancel: () -> Void

    func makeUIViewController(
        context: Context
    ) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(
        _ uiViewController: UIImagePickerController,
        context: Context
    ) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject,
        UIImagePickerControllerDelegate,
        UINavigationControllerDelegate {
        private let parent: CameraPicker

        init(_ parent: CameraPicker) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [
                UIImagePickerController.InfoKey: Any
            ]
        ) {
            if let image = info[.originalImage] as? UIImage {
                parent.onCapture(image)
            } else {
                parent.onCancel()
            }
        }

        func imagePickerControllerDidCancel(
            _ picker: UIImagePickerController
        ) {
            parent.onCancel()
        }
    }
}

private final class ResultGuard: @unchecked Sendable {
    private let lock = NSLock()
    private var finished = false

    func resume(
        _ continuation: CheckedContinuation<String, Never>,
        with value: String
    ) {
        lock.lock()
        let shouldResume = !finished
        finished = true
        lock.unlock()

        if shouldResume {
            continuation.resume(returning: value)
        }
    }
}

@MainActor
@Observable
final class VoiceMemoController {
    var isRecording = false
    var isTranscribing = false
    var isPlaying = false
    var elapsed: TimeInterval = 0
    var transcript = ""
    var message: String?
    var blockedByPermission = false
    var fileName: String?

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var fileURL: URL?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var playerTicker: Task<Void, Never>?
    @ObservationIgnored private var recognitionTask: SFSpeechRecognitionTask?

    var elapsedText: String {
        let total = Int(elapsed)
        return String(
            format: "%d:%02d",
            total / 60,
            total % 60
        )
    }

    func attach(fileName name: String) {
        fileName = name
        fileURL = MediaStore.audioURL(named: name)
    }

    func startRecording() async {
        message = nil
        blockedByPermission = false

        guard await microphoneAllowed() else {
            blockedByPermission = true
            message = "Microphone access is off. Turn it on in Settings to record a voice note."
            return
        }

        let speechAllowed = await speechRecognizerAllowed()

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker]
            )
            try session.setActive(true)

            let url = MediaStore.newAudioURL()
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey:
                    AVAudioQuality.high.rawValue
            ]

            let recorder = try AVAudioRecorder(
                url: url,
                settings: settings
            )
            recorder.prepareToRecord()

            guard recorder.record() else {
                message = "The microphone did not start recording."
                return
            }

            self.recorder = recorder
            fileURL = url
            fileName = url.lastPathComponent
            elapsed = 0
            transcript = ""
            isRecording = true

            if !speechAllowed {
                message = "Speech recognition is off, so this note will not be transcribed."
            }

            startTicker()
        } catch {
            message = "Could not start recording: \(error.localizedDescription)"
        }
    }

    func stopRecording() async {
        guard isRecording else {
            return
        }

        let url = fileURL
        elapsed = recorder?.currentTime ?? elapsed
        recorder?.stop()
        recorder = nil
        isRecording = false
        ticker?.cancel()
        ticker = nil

        try? AVAudioSession.sharedInstance().setActive(
            false,
            options: .notifyOthersOnDeactivation
        )

        guard let url else {
            return
        }

        if await speechRecognizerAllowed() {
            await transcribe(url)
        } else {
            transcript = ""
            message = message
                ?? "Speech recognition is off, so this note has no text."
        }
    }

    func togglePlayback() {
        if isPlaying {
            player?.pause()
            isPlaying = false
            playerTicker?.cancel()
            playerTicker = nil
            return
        }

        guard let url = fileURL else {
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playback,
                mode: .default
            )
            try session.setActive(true)

            let player = try AVAudioPlayer(
                contentsOf: url
            )
            player.prepareToPlay()
            player.play()

            self.player = player
            isPlaying = true
            playerTicker?.cancel()
            playerTicker = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(
                        nanoseconds: 200_000_000
                    )

                    guard let self,
                          self.isPlaying,
                          let player = self.player else {
                        return
                    }

                    if !player.isPlaying {
                        self.isPlaying = false
                        return
                    }
                }
            }
        } catch {
            message = "Could not play this note."
        }
    }

    func reset() {
        tearDown()
        fileName = nil
        fileURL = nil
        transcript = ""
        elapsed = 0
        message = nil
        blockedByPermission = false
    }

    func tearDown() {
        ticker?.cancel()
        ticker = nil
        playerTicker?.cancel()
        playerTicker = nil
        recorder?.stop()
        recorder = nil
        player?.stop()
        player = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isRecording = false
        isPlaying = false
    }

    // MARK: - Private

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(
                    nanoseconds: 200_000_000
                )

                guard let self,
                      self.isRecording else {
                    return
                }

                self.elapsed = self.recorder?.currentTime
                    ?? self.elapsed
            }
        }
    }

    private func transcribe(_ url: URL) async {
        isTranscribing = true

        let text = await withCheckedContinuation {
            (
                continuation:
                    CheckedContinuation<String, Never>
            ) in
            let guarder = ResultGuard()

            guard let recognizer = SFSpeechRecognizer(
                locale: Locale.current
            ),
            recognizer.isAvailable else {
                guarder.resume(
                    continuation,
                    with: ""
                )
                return
            }

            let request = SFSpeechURLRecognitionRequest(
                url: url
            )
            request.shouldReportPartialResults = false

            recognitionTask = recognizer.recognitionTask(
                with: request
            ) { result, error in
                if let result,
                   result.isFinal {
                    guarder.resume(
                        continuation,
                        with: result
                            .bestTranscription
                            .formattedString
                    )
                } else if error != nil {
                    guarder.resume(
                        continuation,
                        with: ""
                    )
                }
            }
        }

        recognitionTask = nil
        isTranscribing = false
        transcript = text

        if text.isEmpty {
            message = message
                ?? "No speech was recognized in this note."
        }
    }

    private func microphoneAllowed() async -> Bool {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            return true

        case .denied:
            return false

        case .undetermined:
            return await withCheckedContinuation {
                continuation in
                AVAudioApplication.requestRecordPermission {
                    granted in
                    continuation.resume(returning: granted)
                }
            }

        @unknown default:
            return false
        }
    }

    private func speechRecognizerAllowed() async -> Bool {
        let status = SFSpeechRecognizer.authorizationStatus()

        if status == .authorized {
            return true
        }

        if status != .notDetermined {
            return false
        }

        return await withCheckedContinuation {
            continuation in
            SFSpeechRecognizer.requestAuthorization {
                newStatus in
                continuation.resume(
                    returning: newStatus == .authorized
                )
            }
        }
    }
}