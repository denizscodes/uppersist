import AppKit
import SwiftUI
import ServiceManagement

// MARK: Müzik (sistemin "şu an çalan" bilgisi: tarayıcı, Spotify, Apple Music)
// MediaRemote özel bir API; macOS yalnızca Apple imzalı araçlara okutuyor, o yüzden osascript üzerinden.

final class Music: ObservableObject {
    @Published var title = ""
    @Published var artist = ""
    @Published var playing = false
    private let queue = DispatchQueue(label: "uppersist.music")

    private func run(_ args: [String]) -> String {
        guard let script = Bundle.main.path(forResource: "nowplaying", ofType: "js") else { return "" }
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-l", "JavaScript", script] + args
        process.standardOutput = pipe
        do { try process.run() } catch { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .newlines)
    }

    func refresh() {
        queue.async {
            let parts = self.run([]).components(separatedBy: "\n")
            DispatchQueue.main.async {
                let ok = parts.count == 3
                self.title = ok ? parts[0] : ""
                self.artist = ok ? parts[1] : ""
                self.playing = ok && parts[2] == "playing"
            }
        }
    }

    // 0 çal, 1 duraklat, 4 sonraki, 5 önceki
    func send(_ command: Int) {
        queue.async {
            _ = self.run([String(command)])
            self.refresh()
        }
    }
}

// MARK: Zamanlayıcı

final class Countdown: ObservableObject {
    @Published var end: Date?
    @Published var label = ""
    private var timer: Timer?
    private var breakNext = false

    func start(_ minutes: Int, _ name: String, thenBreak: Bool = false) {
        timer?.invalidate()
        label = name
        breakNext = thenBreak
        end = Date().addingTimeInterval(Double(minutes * 60))
        let t = Timer(fire: end!, interval: 0, repeats: false) { [weak self] _ in self?.finish() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }
    func stop() {
        timer?.invalidate()
        end = nil
        breakNext = false
    }
    private func finish() {
        NSSound(named: "Glass")?.play()
        if breakNext { start(5, "Mola") } else { end = nil }
    }
    func remaining(at now: Date) -> String {
        let s = max(0, Int((end?.timeIntervalSince(now) ?? 0).rounded(.up)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

// MARK: Dosya rafı (yalnızca dosyaların yolunu tutar, kopyalamaz)

final class Shelf: ObservableObject {
    @Published var files: [URL] = (UserDefaults.standard.stringArray(forKey: "shelf") ?? []).map { URL(fileURLWithPath: $0) } {
        didSet { UserDefaults.standard.set(files.map(\.path), forKey: "shelf") }
    }
    func add(_ urls: [URL]) {
        for url in urls where !files.contains(where: { $0.path == url.path }) { files.append(url) }
    }
}

// Raftan dışarı sürükleme: dosyanın adresini Finder'ın anladığı biçimde verir
struct DragHandle: NSViewRepresentable {
    let url: URL
    let shelf: Shelf

    func makeNSView(context: Context) -> Handle { Handle() }
    func updateNSView(_ view: Handle, context: Context) {
        view.url = url
        view.shelf = shelf
        view.toolTip = url.lastPathComponent
    }

    final class Handle: NSView, NSDraggingSource {
        var url: URL!
        var shelf: Shelf!

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 { NSWorkspace.shared.open(url) }
        }
        override func mouseDragged(with event: NSEvent) {
            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            item.setDraggingFrame(bounds, contents: NSWorkspace.shared.icon(forFile: url.path))
            beginDraggingSession(with: [item], event: event, source: self)
        }
        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            [.copy, .move, .link, .generic]
        }
        override func menu(for event: NSEvent) -> NSMenu? {
            let menu = NSMenu()
            menu.addItem(withTitle: "Raftan kaldır", action: #selector(remove), keyEquivalent: "").target = self
            menu.addItem(withTitle: "Rafı boşalt", action: #selector(clear), keyEquivalent: "").target = self
            return menu
        }
        @objc func remove() { shelf.files.removeAll { $0 == url } }
        @objc func clear() { shelf.files = [] }
    }
}

// MARK: Arka plan fotoğrafı

enum Photo {
    static let file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Uppersist/arkaplan")
    static var image: NSImage? = NSImage(contentsOf: file)

    static func choose() -> Bool {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url, let data = try? Data(contentsOf: url) else { return false }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file)
        image = NSImage(data: data)
        return true
    }
    static func remove() {
        try? FileManager.default.removeItem(at: file)
        image = nil
    }
}

// MARK: Açılışta başlatma

enum Login {
    static var enabled: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do { if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
            catch { NSLog("Açılışta başlatma ayarlanamadı: \(error)") }
        }
    }
}

// MARK: Satır görünümleri

struct MusicRow: View {
    @ObservedObject var music: Music
    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text(music.title.isEmpty ? "Müzik çalmıyor" : music.title).font(.system(size: 12, weight: .semibold))
                Text(music.artist).font(.system(size: 11, weight: .medium)).opacity(0.95)
            }
            .lineLimit(1)
            Spacer()
            Button { music.send(5) } label: { Image(systemName: "backward.fill") }
            Button { music.send(music.playing ? 1 : 0) } label: { Image(systemName: music.playing ? "pause.fill" : "play.fill") }
            Button { music.send(4) } label: { Image(systemName: "forward.fill") }
        }
        .buttonStyle(.plain)
        .frame(height: 30)
    }
}

struct TimerRow: View {
    @ObservedObject var countdown: Countdown
    var now: Date
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "timer")
            if countdown.end != nil {
                Text("\(countdown.label) \(countdown.remaining(at: now))").monospacedDigit()
                Spacer()
                chip("Durdur") { countdown.stop() }
            } else {
                Spacer()
                chip("5 dk") { countdown.start(5, "Süre") }
                chip("15 dk") { countdown.start(15, "Süre") }
                chip("Pomodoro") { countdown.start(25, "Odak", thenBreak: true) }
            }
        }
        .font(.system(size: 12, weight: .medium))
        .frame(height: 30)
    }
    func chip(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).padding(.horizontal, 10).padding(.vertical, 4)
                .background(.black.opacity(0.55), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct ShelfRow: View {
    @ObservedObject var shelf: Shelf
    var body: some View {
        Group {
            if shelf.files.isEmpty {
                Text("Dosyaları buraya sürükle").font(.system(size: 12, weight: .semibold))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4])).opacity(0.7))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(shelf.files, id: \.self) { url in
                            HStack(alignment: .top, spacing: 0) {
                            VStack(spacing: 1) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 30, height: 30)
                                Text(url.lastPathComponent).font(.system(size: 9)).lineLimit(1).truncationMode(.middle)
                            }
                            .frame(width: 62)
                            .overlay(DragHandle(url: url, shelf: shelf))

                            Button { shelf.files.removeAll { $0 == url } } label: {
                                Image(systemName: "xmark.circle.fill").font(.system(size: 13))
                            }
                            .buttonStyle(.plain)
                            .help("Raftan kaldır")
                            }
                        }
                    }
                }
            }
        }
        .frame(height: 48)
    }
}
