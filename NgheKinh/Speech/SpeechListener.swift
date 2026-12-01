import AVFoundation
import Foundation
import Speech

/// Lời báo khi điện thoại không nghe được giọng nói.
let noVoiceMessage = "Điện thoại này chưa nghe được giọng nói, bác gõ chữ nhé."

/**
 Nghe giọng nói tiếng Việt rồi đổi thành chữ (bộ nhận giọng nói của iPhone). Bác nói xong, im lặng một chút là tự dừng;
 bấm "Xong" cũng dừng. Dùng ở ô tìm kiếm và bảng điền văn khấn.
 */
final class SpeechListener: ObservableObject {
    @Published private(set) var isListening = false
    /// Chữ nghe được tới lúc này.
    @Published private(set) var partial = ""
    /// Lời báo khi chưa nghe được (không cho dùng micro, không nghe rõ…); nil khi không có gì.
    @Published private(set) var errorMessage: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "vi-VN"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var onResult: ((String) -> Void)?
    private var silenceStop: DispatchWorkItem?

    /// Điện thoại có bộ nghe giọng nói tiếng Việt.
    var isAvailable: Bool { recognizer != nil }

    /// Bắt đầu nghe; nghe xong thì gọi [onResult] với chữ nghe được.
    func start(onResult: @escaping (String) -> Void) {
        cancel()
        errorMessage = nil
        partial = ""
        guard let recognizer, recognizer.isAvailable else {
            errorMessage = noVoiceMessage
            return
        }
        self.onResult = onResult
        SFSpeechRecognizer.requestAuthorization { status in
            guard status == .authorized else {
                DispatchQueue.main.async { self.fail(Self.permissionMessage) }
                return
            }
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                DispatchQueue.main.async {
                    if granted { self.begin(recognizer) } else { self.fail(Self.permissionMessage) }
                }
            }
        }
    }

    /// Bấm "Xong": lấy chữ đã nghe được.
    func finish() {
        guard isListening else { return }
        let text = partial.trimmingCharacters(in: .whitespacesAndNewlines)
        stopEngine()
        isListening = false
        let callback = onResult
        onResult = nil
        if text.isEmpty {
            errorMessage = "Chưa nghe rõ. Bác bấm micro rồi nói lại nhé."
        } else {
            callback?(text)
        }
    }

    /// Thôi nghe, bỏ chữ đã nghe.
    func cancel() {
        if isListening || task != nil { stopEngine() }
        isListening = false
        onResult = nil
    }

    private func begin(_ recognizer: SFSpeechRecognizer) {
        guard onResult != nil else { return }
        do {
            try AudioSessionManager.activateForListening()
        } catch {
            fail(noVoiceMessage)
            return
        }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = false
        self.request = request
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            stopEngine()
            fail(noVoiceMessage)
            return
        }
        isListening = true
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            DispatchQueue.main.async { self?.handle(text: text, isFinal: isFinal, failed: failed) }
        }
        // Chưa nói gì thì đợi lâu hơn một chút.
        scheduleSilenceStop(after: 6)
    }

    private func handle(text: String?, isFinal: Bool, failed: Bool) {
        guard isListening else { return }
        if let text {
            partial = text
            if isFinal {
                finish()
                return
            }
            // Nói xong, im lặng một chút là tự dừng.
            scheduleSilenceStop(after: 1.8)
        } else if failed {
            finish()
        }
    }

    private func scheduleSilenceStop(after seconds: Double) {
        silenceStop?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.finish() }
        silenceStop = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func fail(_ message: String) {
        isListening = false
        onResult = nil
        errorMessage = message
    }

    private func stopEngine() {
        silenceStop?.cancel()
        silenceStop = nil
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        request = nil
        task?.cancel()
        task = nil
        AudioSessionManager.restoreAfterListening()
    }

    private static let permissionMessage =
        "Bác cho phép dùng micro và nhận giọng nói trong phần Cài đặt của iPhone nhé, hoặc gõ chữ cũng được."
}
