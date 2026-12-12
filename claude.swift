import AppKit
import SwiftUI

// MARK: Claude Code durumu (claude-hook.sh'in yazdığı dosyalardan)

final class ClaudeStatus: ObservableObject {
    enum State: String { case waiting, working, done }
    @Published var state: State?
    private let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Uppersist/claude")
    private var timer: Timer?
    private var seen: [String: State] = [:]

    init() {
        read(silent: true)
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.read() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func read(silent: Bool = false) {
        var now: [String: State] = [:]
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for file in files {
            guard let text = try? String(contentsOf: file, encoding: .utf8), let state = State(rawValue: text),
                  let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate else { continue }
            // "bitti" kısa süre görünür; yarım kalmış oturumlar bir süre sonra unutulur
            if Date().timeIntervalSince(date) > (state == .done ? 8 : 1800) { continue }
            now[file.lastPathComponent] = state
        }
        if !silent && UserDefaults.standard.bool(forKey: "claude") {
            for (id, state) in now where seen[id] != state {
                if state == .waiting && UserDefaults.standard.bool(forKey: "waitSound") { NSSound(named: "Funk")?.play() }
                if state == .done && UserDefaults.standard.bool(forKey: "doneSound") { NSSound(named: "Glass")?.play() }
            }
        }
        seen = now
        let top: State? = [.waiting, .working, .done].first { now.values.contains($0) }
        if top != state { state = top }
    }
}

extension ClaudeStatus.State {
    var label: String {
        switch self {
        case .waiting: return "Claude onayını bekliyor"
        case .working: return "Claude çalışıyor…"
        case .done: return "Claude işi bitirdi"
        }
    }
    var symbol: String {
        switch self {
        case .waiting: return "hand.raised.fill"
        case .working: return "sparkles"
        case .done: return "checkmark.circle.fill"
        }
    }
    var color: Color {
        switch self {
        case .waiting: return .orange
        case .working: return Color(.sRGB, red: 0.85, green: 0.47, blue: 0.34)
        case .done: return .green
        }
    }
}

// MARK: Claude'a soru sorma (claude -p, araçlar kapalı: yalnızca yanıt verir)

final class Ask: ObservableObject {
    @Published var answer = "" { didSet { onChange() } }
    @Published var busy = false
    var typing = false
    var draft = ""
    var onChange: () -> Void = {}
    var onIdle: () -> Void = {}
    let voice = Voice()
    var field: NSTextField?

    init() {
        voice.onText = { [weak self] in self?.field?.stringValue = $0 }
        voice.onDone = { [weak self] text in
            self?.field?.stringValue = ""
            self?.send(text, spoken: true)
            self?.onIdle()
        }
        voice.onError = { [weak self] in self?.answer = $0 }
    }

    private var binary: String? {
        [NSHomeDirectory() + "/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    func send(_ question: String, spoken: Bool = false) {
        voice.hush()
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !busy else { return }
        guard let binary else { answer = "Claude Code bulunamadı."; return }
        busy = true
        answer = "Düşünüyor…"
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process(), input = Pipe(), output = Pipe()
            process.executableURL = URL(fileURLWithPath: binary)
            process.arguments = ["-p", "--tools", "", "--strict-mcp-config", "--no-session-persistence", "--setting-sources", ""]
            process.currentDirectoryURL = FileManager.default.temporaryDirectory
            var env = ProcessInfo.processInfo.environment
            env["UPPERSIST_ASK"] = "1"
            env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
            process.environment = env
            process.standardInput = input
            process.standardOutput = output
            process.standardError = output
            var text = ""
            do {
                try process.run()
                input.fileHandleForWriting.write(Data(("Kısa yanıt ver.\n\n" + question).utf8))
                try input.fileHandleForWriting.close()
                DispatchQueue.global().asyncAfter(deadline: .now() + 90) { if process.isRunning { process.terminate() } }
                let data = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            } catch { text = error.localizedDescription }
            DispatchQueue.main.async {
                self.busy = false
                self.answer = text.isEmpty ? "Yanıt alınamadı." : text
                if spoken && UserDefaults.standard.bool(forKey: "speak") && !text.isEmpty { self.voice.speak(text) }
                self.onIdle()
            }
        }
    }
}

// Yazı kutusu: Return gönderir, Esc bırakır
struct QuestionField: NSViewRepresentable {
    let ask: Ask

    func makeCoordinator() -> Coordinator { Coordinator(ask) }
    func makeNSView(context: Context) -> Field {
        let field = Field()
        field.ask = ask
        field.stringValue = ask.draft
        field.placeholderAttributedString = NSAttributedString(string: "Claude'a sor…",
            attributes: [.foregroundColor: NSColor(white: 1, alpha: 0.6), .font: NSFont.systemFont(ofSize: 12)])
        field.font = .systemFont(ofSize: 12)
        field.textColor = .white
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = context.coordinator
        ask.field = field
        return field
    }
    func updateNSView(_ view: Field, context: Context) {}

    final class Field: NSTextField {
        var ask: Ask!
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {
            ask.typing = true
            window?.makeKey()
            super.mouseDown(with: event)
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        let ask: Ask
        init(_ ask: Ask) { self.ask = ask }
        func controlTextDidChange(_ note: Notification) {
            ask.draft = (note.object as? NSTextField)?.stringValue ?? ""
        }
        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if selector == #selector(NSResponder.insertNewline(_:)) {
                ask.send(control.stringValue)
                control.stringValue = ""
                ask.draft = ""
                return true
            }
            if selector == #selector(NSResponder.cancelOperation(_:)) {
                ask.typing = false
                control.window?.makeFirstResponder(nil)
                ask.onIdle()
                return true
            }
            return false
        }
    }
}

// Cevap metni: kaydırma çubuğu hep görünür
struct AnswerText: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.appearance = NSAppearance(named: .darkAqua)
        scroll.drawsBackground = false
        scroll.scrollerStyle = .legacy
        scroll.autohidesScrollers = true
        let view = scroll.documentView as! NSTextView
        view.isEditable = false
        view.drawsBackground = false
        view.textContainerInset = .zero
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let view = scroll.documentView as! NSTextView
        guard view.string != text else { return }
        view.string = text
        view.font = .systemFont(ofSize: 12)
        view.textColor = .white
        view.scrollToBeginningOfDocument(nil)
    }
}

struct ClaudeRow: View {
    @ObservedObject var status: ClaudeStatus
    @ObservedObject var ask: Ask
    @ObservedObject var voice: Voice

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let state = status.state {
                Label(state.label, systemImage: state.symbol)
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(state.color)
                    .frame(height: 16)
            }
            HStack(spacing: 8) {
                QuestionField(ask: ask)
                Button { voice.toggle() } label: {
                    Image(systemName: voice.listening ? "stop.circle.fill" : "mic.fill")
                        .foregroundStyle(voice.listening ? Color.red : Color.white)
                }
                .buttonStyle(.plain)
                .help(voice.listening ? "Dinlemeyi bitir" : "Sesle sor")
            }
                .frame(height: 16)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(.black.opacity(0.55), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.5), lineWidth: 1))
            if !ask.answer.isEmpty {
                HStack(alignment: .top) {
                    AnswerText(text: ask.answer)
                    Button { voice.hush(); ask.answer = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).disabled(ask.busy)
                }
                .padding(8)
                .frame(height: 90)
                .background(Color.black, in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}
