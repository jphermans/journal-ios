import AVFoundation
import AVFAudio
import EventKit
import Observation
import Speech

enum JournalPermissionKind: String, CaseIterable, Identifiable {
    case camera
    case microphone
    case speechRecognition
    case calendarWriteOnly
    case calendarFullAccess
    case reminders

    var id: String { rawValue }

    var title: String {
        switch self {
        case .camera:
            return "Camera"
        case .microphone:
            return "Microphone"
        case .speechRecognition:
            return "Speech Recognition"
        case .calendarWriteOnly:
            return "Calendar — Add Events"
        case .calendarFullAccess:
            return "Calendar — Full Access"
        case .reminders:
            return "Reminders"
        }
    }

    var symbol: String {
        switch self {
        case .camera:
            return "camera"
        case .microphone:
            return "mic"
        case .speechRecognition:
            return "waveform.and.mic"
        case .calendarWriteOnly:
            return "calendar.badge.plus"
        case .calendarFullAccess:
            return "calendar"
        case .reminders:
            return "checklist"
        }
    }

    var explanation: String {
        switch self {
        case .camera:
            return "Take a photo while writing an entry."
        case .microphone:
            return "Record voice notes you choose to create."
        case .speechRecognition:
            return "Turn a recorded voice note into text."
        case .calendarWriteOnly:
            return "Add journal entries as events without reading your calendar."
        case .calendarFullAccess:
            return "Allow calendar access when you explicitly use calendar features."
        case .reminders:
            return "Add journal entries to a reminders list."
        }
    }
}

enum JournalPermissionState: Equatable {
    case unknown
    case working
    case authorized
    case denied
    case restricted
    case failed(String)

    var statusText: String {
        switch self {
        case .unknown:
            return "Not requested"
        case .working:
            return "Requesting…"
        case .authorized:
            return "Allowed"
        case .denied:
            return "Off in Settings"
        case .restricted:
            return "Restricted on this device"
        case .failed(let message):
            return message
        }
    }
}

@MainActor
@Observable
final class PermissionAccessService {
    private(set) var states: [JournalPermissionKind: JournalPermissionState] = [:]

    @ObservationIgnored private let eventStore = EKEventStore()

    init() {
        refresh()
    }

    func state(for kind: JournalPermissionKind) -> JournalPermissionState {
        states[kind] ?? .unknown
    }

    func refresh() {
        states[.camera] = cameraState
        states[.microphone] = microphoneState
        states[.speechRecognition] = speechState

        let eventStatus = EKEventStore.authorizationStatus(for: .event)
        states[.calendarWriteOnly] = calendarWriteState(from: eventStatus)
        states[.calendarFullAccess] = calendarFullState(from: eventStatus)

        let reminderStatus = EKEventStore.authorizationStatus(for: .reminder)
        states[.reminders] = remindersState(from: reminderStatus)
    }

    func request(_ kind: JournalPermissionKind) async {
        states[kind] = .working

        switch kind {
        case .camera:
            let granted = await CameraAccessService.requestAccess()
            refresh()
            if !granted, state(for: kind) == .unknown {
                states[kind] = .denied
            }

        case .microphone:
            let granted = await withCheckedContinuation { continuation in
                AVAudioApplication.requestRecordPermission { allowed in
                    continuation.resume(returning: allowed)
                }
            }
            refresh()
            if !granted, state(for: kind) == .unknown {
                states[kind] = .denied
            }

        case .speechRecognition:
            let authorization = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { status in
                    continuation.resume(returning: status)
                }
            }
            states[kind] = speechState(from: authorization)

        case .calendarWriteOnly:
            do {
                let granted = try await eventStore.requestWriteOnlyAccessToEvents()
                refresh()
                if !granted {
                    states[kind] = .denied
                }
            } catch {
                states[kind] = .failed(
                    "Calendar access could not be requested: \(error.localizedDescription)"
                )
            }

        case .calendarFullAccess:
            do {
                let granted = try await eventStore.requestFullAccessToEvents()
                refresh()
                if !granted {
                    states[kind] = .denied
                }
            } catch {
                states[kind] = .failed(
                    "Calendar access could not be requested: \(error.localizedDescription)"
                )
            }

        case .reminders:
            do {
                let granted = try await eventStore.requestFullAccessToReminders()
                refresh()
                if !granted {
                    states[kind] = .denied
                }
            } catch {
                states[kind] = .failed(
                    "Reminders access could not be requested: \(error.localizedDescription)"
                )
            }
        }
    }

    private var cameraState: JournalPermissionState {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return .authorized
        case .notDetermined:
            return .unknown
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .restricted
        }
    }

    private var microphoneState: JournalPermissionState {
        switch AVAudioSession.sharedInstance().recordPermission {
        case .granted:
            return .authorized
        case .undetermined:
            return .unknown
        case .denied:
            return .denied
        @unknown default:
            return .restricted
        }
    }

    private var speechState: JournalPermissionState {
        speechState(from: SFSpeechRecognizer.authorizationStatus())
    }

    private func speechState(
        from status: SFSpeechRecognizerAuthorizationStatus
    ) -> JournalPermissionState {
        switch status {
        case .authorized:
            return .authorized
        case .notDetermined:
            return .unknown
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .restricted
        }
    }

    private func calendarWriteState(
        from status: EKAuthorizationStatus
    ) -> JournalPermissionState {
        switch status {
        case .fullAccess, .writeOnly, .authorized:
            return .authorized
        case .notDetermined:
            return .unknown
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .restricted
        }
    }

    private func calendarFullState(
        from status: EKAuthorizationStatus
    ) -> JournalPermissionState {
        switch status {
        case .fullAccess, .authorized:
            return .authorized
        case .writeOnly, .notDetermined:
            return .unknown
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .restricted
        }
    }

    private func remindersState(
        from status: EKAuthorizationStatus
    ) -> JournalPermissionState {
        switch status {
        case .fullAccess, .authorized:
            return .authorized
        case .notDetermined, .writeOnly:
            return .unknown
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .restricted
        }
    }
}