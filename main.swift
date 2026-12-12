import AppKit
import SwiftUI
import IOKit.ps

final class Model: ObservableObject {
    @Published var open = false
    var hovering = false
    var dropping = false
    let music = Music()
    let countdown = Countdown()
    let shelf = Shelf()

    func update() {
        let next = hovering || dropping
        if next != open {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { open = next }
            if next { music.refresh() }
        }
    }
}

final class Settings: ObservableObject {
    static let defaults: [String: Any] = [
        "closedWidth": 200.0, "closedHeight": 32.0, "openWidth": 380.0, "openHeight": 110.0,
        "radius": 22.0, "background": "#000000", "foreground": "#FFFFFF",
        "dim": 0.45, "theme": "none", "animated": true, "pattern": "none", "patternColor": "#FF5FA2", "patternOpacity": 0.5, "patternSize": 16.0,
        "music": true, "timer": true, "showShelf": true,
        "clock": true, "seconds": true, "date": true, "battery": true, "note": ""
    ]
    private let store = UserDefaults.standard
    var onChange: () -> Void = {}
    init() { store.register(defaults: Settings.defaults) }

    private func set(_ value: Any, _ key: String) {
        objectWillChange.send()
        store.set(value, forKey: key)
        onChange()
    }
    func number(_ key: String) -> Binding<Double> {
        Binding(get: { self.store.double(forKey: key) }, set: { self.set($0, key) })
    }
    func flag(_ key: String) -> Binding<Bool> {
        Binding(get: { self.store.bool(forKey: key) }, set: { self.set($0, key) })
    }
    func text(_ key: String) -> Binding<String> {
        Binding(get: { self.store.string(forKey: key) ?? "" }, set: { self.set($0, key) })
    }
    func color(_ key: String) -> Binding<Color> {
        Binding(get: {
            let v = Int(self.text(key).wrappedValue.dropFirst(), radix: 16) ?? 0
            return Color(.sRGB, red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
        }, set: {
            guard let c = NSColor($0).usingColorSpace(.sRGB) else { return }
            let byte = { (x: CGFloat) in Int((min(max(x, 0), 1) * 255).rounded()) }
            self.set(String(format: "#%02X%02X%02X", byte(c.redComponent), byte(c.greenComponent), byte(c.blueComponent)), key)
        })
    }
    func changed() {
        objectWillChange.send()
        onChange()
    }
    var cameraHeight: Double { Double(NSScreen.screens.first?.safeAreaInsets.top ?? 0) }
    var cameraWidth: Double {
        guard let screen = NSScreen.screens.first, let left = screen.auxiliaryTopLeftArea,
              let right = screen.auxiliaryTopRightArea else { return 0 }
        return Double(screen.frame.width - left.width - right.width)
    }
    var openHeight: Double {
        cameraHeight + store.double(forKey: "openHeight") + (store.bool(forKey: "music") ? 36 : 0)
            + (store.bool(forKey: "timer") ? 36 : 0) + (store.bool(forKey: "showShelf") ? 56 : 0)
    }
    func reset() {
        objectWillChange.send()
        for key in Settings.defaults.keys { store.removeObject(forKey: key) }
        onChange()
    }
}

struct PatternView: View {
    var kind: String
    var color: Color
    var step: CGFloat

    var body: some View {
        Canvas { ctx, size in
            var p = Path()
            let rows = Array(stride(from: 0, through: size.height + step, by: step))
            let cols = Array(stride(from: 0, through: size.width + step, by: step))
            switch kind {
            case "stripes":
                for x in stride(from: -size.height, through: size.width, by: step) {
                    p.move(to: CGPoint(x: x, y: size.height))
                    p.addLine(to: CGPoint(x: x + size.height, y: 0))
                }
                ctx.stroke(p, with: .color(color), lineWidth: step / 4)
            case "dots", "checker":
                for (j, y) in rows.enumerated() {
                    for (i, x) in cols.enumerated() {
                        if kind == "dots" {
                            let shift = j % 2 == 0 ? 0 : step / 2
                            p.addEllipse(in: CGRect(x: x + shift, y: y, width: step / 3, height: step / 3))
                        } else if (i + j) % 2 == 0 {
                            p.addRect(CGRect(x: x, y: y, width: step, height: step))
                        }
                    }
                }
                ctx.fill(p, with: .color(color))
            case "grid":
                for x in cols { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height)) }
                for y in rows { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)) }
                ctx.stroke(p, with: .color(color), lineWidth: 1)
            case "waves":
                for y in rows {
                    p.move(to: CGPoint(x: 0, y: y))
                    for x in stride(from: 0, through: size.width, by: 2) {
                        p.addLine(to: CGPoint(x: x, y: y + sin(x / step * .pi) * step / 4))
                    }
                }
                ctx.stroke(p, with: .color(color), lineWidth: 2)
            default:
                break
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var settings: Settings

    func slider(_ title: String, _ key: String, _ range: ClosedRange<Double>) -> some View {
        Slider(value: settings.number(key), in: range) {
            Text("\(title): \(Int(settings.number(key).wrappedValue))")
        }
    }

    var body: some View {
        Form {
            if settings.cameraHeight == 0 {
                Section("Kapalı boyut") {
                    slider("Genişlik", "closedWidth", 100...400)
                    slider("Yükseklik", "closedHeight", 20...50)
                }
            }
            Section("Açık boyut") {
                slider("Genişlik", "openWidth", 300...700)
                slider("Yükseklik", "openHeight", 90...220)
                slider("Köşe yuvarlaklığı", "radius", 8...40)
            }
            Section("Renkler") {
                ColorPicker("Arka plan", selection: settings.color("background"), supportsOpacity: false)
                ColorPicker("Yazı", selection: settings.color("foreground"), supportsOpacity: false)
            }
            Section("Tema") {
                Picker("Tema", selection: settings.text("theme")) {
                    ForEach(themes, id: \.id) { Text($0.name).tag($0.id) }
                }
                Toggle("Hareketli", isOn: settings.flag("animated"))
                Slider(value: settings.number("dim"), in: 0...0.8) { Text("Karartma") }
            }
            Section("Fotoğraf") {
                Button("Fotoğraf seç…") {
                    if Photo.choose() { settings.text("theme").wrappedValue = "none" }
                }
                Button("Fotoğrafı kaldır") { Photo.remove(); settings.changed() }
            }
            Section("Araçlar") {
                Toggle("Müzik kontrolü", isOn: settings.flag("music"))
                Toggle("Zamanlayıcı", isOn: settings.flag("timer"))
                Toggle("Dosya rafı", isOn: settings.flag("showShelf"))
                Toggle("Mac açılınca başlat", isOn: Binding(get: { Login.enabled }, set: { Login.enabled = $0; settings.changed() }))
            }
            Section("Desen") {
                Picker("Tür", selection: settings.text("pattern")) {
                    Text("Yok").tag("none")
                    Text("Çizgili").tag("stripes")
                    Text("Puantiyeli").tag("dots")
                    Text("Damalı").tag("checker")
                    Text("Kareli").tag("grid")
                    Text("Dalgalı").tag("waves")
                }
                ColorPicker("Desen rengi", selection: settings.color("patternColor"), supportsOpacity: false)
                Slider(value: settings.number("patternOpacity"), in: 0.1...1) { Text("Yoğunluk") }
                slider("Desen boyutu", "patternSize", 6...40)
            }
            Section("İçerik") {
                Toggle("Saat", isOn: settings.flag("clock"))
                Toggle("Saniye", isOn: settings.flag("seconds"))
                Toggle("Tarih", isOn: settings.flag("date"))
                Toggle("Pil", isOn: settings.flag("battery"))
                TextField("Kendi notun", text: settings.text("note"))
            }
            Button("Varsayılana dön") { settings.reset() }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 640)
    }
}

func battery() -> String {
    let blob = IOPSCopyPowerSourcesInfo().takeRetainedValue()
    for s in IOPSCopyPowerSourcesList(blob).takeRetainedValue() as [CFTypeRef] {
        if let d = IOPSGetPowerSourceDescription(blob, s)?.takeUnretainedValue() as? [String: Any],
           let level = d[kIOPSCurrentCapacityKey] as? Int {
            return "%\(level)"
        }
    }
    return "—"
}

// Üst köşeleri içe kıvrılan, alt köşeleri yuvarlak çentik şekli
struct NotchShape: Shape {
    var radius: CGFloat
    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }
    func path(in r: CGRect) -> Path {
        let t: CGFloat = 8
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.minX + t, y: r.minY + t), control: CGPoint(x: r.minX + t, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX + t, y: r.maxY - radius))
        p.addQuadCurve(to: CGPoint(x: r.minX + t + radius, y: r.maxY), control: CGPoint(x: r.minX + t, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - t - radius, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX - t, y: r.maxY - radius), control: CGPoint(x: r.maxX - t, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - t, y: r.minY + t))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.maxX - t, y: r.minY))
        p.closeSubpath()
        return p
    }
}

struct NotchView: View {
    @ObservedObject var model: Model
    @ObservedObject var settings: Settings
    var openSettings: () -> Void
    @ObservedObject var countdown: Countdown
    let tick = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    func on(_ key: String) -> Bool { settings.flag(key).wrappedValue }
    func size(_ key: String) -> CGFloat { settings.number(key).wrappedValue }

    var closedWidth: CGFloat {
        guard settings.cameraHeight > 0 else { return size("closedWidth") }
        // +16: üstteki içe kıvrılan köşeler (her yanda 8)
        return settings.cameraWidth + (countdown.end != nil ? 140 : 16)
    }
    var closedHeight: CGFloat { settings.cameraHeight > 0 ? settings.cameraHeight : size("closedHeight") }
    var plain: Bool { !model.open && settings.cameraHeight > 0 }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                NotchShape(radius: model.open ? size("radius") : 10).fill(plain ? Color.black : settings.color("background").wrappedValue)
                if let image = Photo.image, !plain {
                    Color.clear
                        .overlay(Image(nsImage: image).resizable().scaledToFill())
                        .clipShape(NotchShape(radius: model.open ? size("radius") : 10))
                        .allowsHitTesting(false)
                }
                ThemeView(id: plain ? "none" : settings.text("theme").wrappedValue, animated: on("animated"))
                    .clipShape(NotchShape(radius: model.open ? size("radius") : 10))
                PatternView(kind: plain ? "none" : settings.text("pattern").wrappedValue,
                            color: settings.color("patternColor").wrappedValue,
                            step: size("patternSize"))
                    .opacity(settings.number("patternOpacity").wrappedValue)
                    .clipShape(NotchShape(radius: model.open ? size("radius") : 10))
                if model.open && (settings.text("theme").wrappedValue != "none"
                        || settings.text("pattern").wrappedValue != "none" || Photo.image != nil) {
                    NotchShape(radius: size("radius"))
                        .fill(Color.black.opacity(settings.number("dim").wrappedValue))
                }
                if model.open {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(spacing: 6) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                if on("clock") {
                                    Text(context.date, format: on("seconds") ? .dateTime.hour().minute().second() : .dateTime.hour().minute())
                                        .font(.system(size: 26, weight: .semibold).monospacedDigit())
                                }
                                if on("date") {
                                    Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
                                        .font(.system(size: 13, weight: .semibold))
                                }
                                if !settings.text("note").wrappedValue.isEmpty {
                                    Text(settings.text("note").wrappedValue).font(.system(size: 13)).lineLimit(2)
                                }
                            }
                            Spacer()
                            if on("battery") {
                                Label(battery(), systemImage: "battery.100")
                                    .font(.system(size: 14, weight: .medium))
                            }
                        }
                        if on("music") { MusicRow(music: model.music) }
                        if on("timer") { TimerRow(countdown: countdown, now: context.date) }
                        if on("showShelf") { ShelfRow(shelf: model.shelf) }
                        }
                        .frame(maxHeight: .infinity, alignment: .top)
                        .foregroundStyle(settings.color("foreground").wrappedValue)
                        .shadow(color: .black, radius: 1, x: 0, y: 1)
                        .shadow(color: .black.opacity(0.9), radius: 4)
                        .padding(.horizontal, 32)
                        .padding(.top, settings.cameraHeight + 8)
                    }
                    .transition(.opacity)
                } else if countdown.end != nil {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(countdown.remaining(at: context.date))
                            .font(.system(size: 13, weight: .semibold).monospacedDigit())
                            .foregroundStyle(Color.white)
                            .shadow(color: .black, radius: 3)
                            .frame(maxWidth: .infinity, alignment: settings.cameraHeight > 0 ? .trailing : .center)
                            .padding(.horizontal, 18)
                    }
                }
            }
            .frame(width: model.open ? size("openWidth") : closedWidth, height: model.open ? settings.openHeight : closedHeight)
            .contentShape(Rectangle())
            .onHover { model.hovering = $0; model.update() }
            .onReceive(tick) { _ in if model.open && on("music") { model.music.refresh() } }
            .contextMenu {
                Button("Ayarlar…") { openSettings() }
                Button("Uppersist'ten çık") { NSApp.terminate(nil) }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// Panel etkin değilken de ilk tıklama düğmelere gitsin
final class ClickThroughView<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// Dosya bırakma hedefi: sürükleme çentiğe gelince açar, bırakılanı rafa ekler
final class DropView: NSView {
    private let model: Model
    private let enabled: () -> Bool

    init(model: Model, content: NSView, enabled: @escaping () -> Bool) {
        self.model = model
        self.enabled = enabled
        super.init(frame: content.frame)
        content.frame = bounds
        content.autoresizingMask = [.width, .height]
        addSubview(content)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError() }

    private func target(_ on: Bool) {
        model.dropping = on
        model.update()
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard enabled() else { return [] }
        target(true)
        return .copy
    }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { enabled() ? .copy : [] }
    override func draggingExited(_ sender: NSDraggingInfo?) { target(false) }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
        model.shelf.add(urls)
        // eklenen görünsün diye biraz açık kalsın
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.target(false) }
        return !urls.isEmpty
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var panel: NSPanel!
    let model = Model()
    let settings = Settings()
    var window: NSWindow?
    var item: NSStatusItem!

    @objc func openSettings() {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(settings: settings)))
            w.title = "Uppersist Ayarları"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    // Dock/Finder'dan tekrar açılınca ayarları göster
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSettings()
        return false
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 140),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        let host = ClickThroughView(rootView: NotchView(model: model, settings: settings, openSettings: { [weak self] in self?.openSettings() }, countdown: model.countdown))
        host.frame = NSRect(x: 0, y: 0, width: 420, height: 140)
        panel.contentView = DropView(model: model, content: host) { [settings] in settings.flag("showShelf").wrappedValue }
        settings.onChange = { [weak self] in self?.place() }
        place()
        panel.orderFrontRegardless()

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "Uppersist")
        let menu = NSMenu()
        menu.addItem(withTitle: "Ayarlar…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Çık", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        if CommandLine.arguments.contains("--enable-login") {
            Login.enabled = true
            NSLog("login=\(Login.enabled)")
        }
        openSettings()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.place() }
    }

    func place() {
        guard let f = NSScreen.screens.first?.frame else { return }
        let w = max(settings.number("openWidth").wrappedValue, settings.number("closedWidth").wrappedValue) + 40
        let h = settings.openHeight + 30
        panel.setFrame(NSRect(x: f.midX - w / 2, y: f.maxY - h, width: w, height: h), display: true)
    }
}

if CommandLine.arguments.contains("--login-status") {
    print("login=\(Login.enabled)")
    exit(0)
}
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
