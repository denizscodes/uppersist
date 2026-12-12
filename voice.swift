import AVFoundation
import Speech

// Sesle sorma (Türkçe konuşma tanıma) ve cevabı sesli okuma
final class Voice: ObservableObject {
    @Published var listening = false
    var onText: (String) -> Void = { _ in }
    var onDone: (String) -> Void = { _ in }
    var onError: (String) -> Void = { _ in }

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "tr-TR"))
    private let engine = AVAudioEngine()
    private let speaker = AVSpeechSynthesizer()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var silence: Timer?
    private var heard = ""

    func toggle() {
        if listening { finish(); return }
        hush()
        SFSpeechRecognizer.requestAuthorization { status in
            AVCaptureDevice.requestAccess(for: .audio) { mic in
                DispatchQueue.main.async {
                    if status == .authorized && mic { self.start() }
                    else { self.onError("Mikrofon ve konuşma tanıma izni gerekli: Sistem Ayarları → Gizlilik ve Güvenlik.") }
                }
            }
        }
    }

    private func start() {
        guard let recognizer, recognizer.isAvailable else { onError("Konuşma tanıma şu an kullanılamıyor."); return }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else { onError("Mikrofon bulunamadı."); return }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
        engine.prepare()
        do { try engine.start() } catch { onError("Mikrofon açılamadı."); return }
        self.request = request
        heard = ""
        listening = true
        wait(6)
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self, self.listening else { return }
                if let result {
                    self.heard = result.bestTranscription.formattedString
                    self.onText(self.heard)
                    self.wait(1.8)
                }
                if error != nil || result?.isFinal == true { self.finish() }
            }
        }
    }

    // sessizlik olunca kendiliğinden bitir
    private func wait(_ seconds: Double) {
        silence?.invalidate()
        let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in self?.finish() }
        RunLoop.main.add(timer, forMode: .common)
        silence = timer
    }

    private func finish() {
        guard listening else { return }
        listening = false
        silence?.invalidate()
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        onDone(heard)
    }

    func speak(_ text: String) {
        hush()
        let utterance = AVSpeechUtterance(string: text.replacingOccurrences(of: "[*`#_]", with: "", options: .regularExpression))
        utterance.voice = AVSpeechSynthesisVoice(language: "tr-TR")
        speaker.speak(utterance)
    }
    func hush() { speaker.stopSpeaking(at: .immediate) }
}
