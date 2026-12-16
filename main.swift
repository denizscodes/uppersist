import AppKit
import SwiftUI
import IOKit.ps
import Combine

final class Model: ObservableObject {
    @Published var open = false
    // küçülme sürerken görünüm (cam, tema) korunur, siyaha hemen dönmez
    @Published var closing = false
    private var closingWork: DispatchWorkItem?
    var hovering = false
    var dropping = false
    let music = Music()
    let countdown = Countdown()
    let shelf = Shelf()
    let claude = ClaudeStatus()
    let ask = Ask()

    func update() {
        let next = hovering || dropping || ask.typing || ask.busy || ask.voice.listening
        if next != open {
            closingWork?.cancel()
            closing = !next
            if !next {
                let work = DispatchWorkItem { [weak self] in
                    withAnimation(.easeOut(duration: 0.15)) { self?.closing = false }
                }
                closingWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
            }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { open = next }
            if next { music.refresh() }
        }
    }
}

final class Settings: ObservableObject {
    static let defaults: [String: Any] = [
        "closedWidth": 200.0, "closedHeight": 32.0, "openWidth": 380.0, "openHeight": 110.0,
        "radius": 22.0, "background": "#000000", "foreground": "#FFFFFF",
        "enabled": true, "glass": false, "glassOpacity": 1.0, "glassTint": "#7B2FF7", "glassTintAmount": 0.0,
        "glassShine": 0.22, "glassEdge": 0.55, "claude": false, "speak": true, "waitSound": true, "doneSound": false, "dim": 0.45, "theme": "none", "animated": true, "pattern": "none", "patternColor": "#FF5FA2", "patternOpacity": 0.5, "patternSize": 16.0,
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
    // yanıt ve durum satırı açık çentiği uzatır
    var claudeExtra: Double = 0
    var claudeHeight: Double { store.bool(forKey: "claude") ? 36 + claudeExtra : 0 }
    var openHeight: Double {
        claudeHeight + cameraHeight + store.double(forKey: "openHeight") + (store.bool(forKey: "music") ? 36 : 0)
            + (store.bool(forKey: "timer") ? 36 : 0) + (store.bool(forKey: "showShelf") ? 56 : 0)
    }
    func reset() {
        objectWillChange.send()
        for key in Settings.defaults.keys where key != "claude" { store.removeObject(forKey: key) }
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
            Toggle("Çentik açık", isOn: settings.flag("enabled")).toggleStyle(.switch)
            if settings.cameraHeight == 0 {
                Section("Açılma alanı (çentiksiz ekranda görünmez)") {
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
            Section("Cam görünümü") {
                Toggle("Buzlu cam (tema, desen ve fotoğrafın yerine geçer)", isOn: settings.flag("glass"))
                if settings.flag("glass").wrappedValue {
                    Slider(value: settings.number("glassOpacity"), in: 0.2...1) { Text("Matlık") }
                    ColorPicker("Cam rengi", selection: settings.color("glassTint"), supportsOpacity: false)
                    Slider(value: settings.number("glassTintAmount"), in: 0...0.8) { Text("Renk yoğunluğu") }
                    Slider(value: settings.number("glassShine"), in: 0...0.6) { Text("Parlama") }
                    Slider(value: settings.number("glassEdge"), in: 0...1) { Text("Kenar çizgisi") }
                }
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
                Toggle("Claude (Claude Code gerekir)", isOn: settings.flag("claude"))
                Toggle("Zamanlayıcı", isOn: settings.flag("timer"))
                Toggle("Dosya rafı", isOn: settings.flag("showShelf"))
                Toggle("Mac açılınca başlat", isOn: Binding(get: { Login.enabled }, set: { Login.enabled = $0; settings.changed() }))
            }
            Section("Sesler") {
                Toggle("Claude onay beklerken ses", isOn: settings.flag("waitSound"))
                Toggle("Claude işi bitirince ses", isOn: settings.flag("doneSound"))
                Toggle("Sesle sorunca cevabı sesli oku", isOn: settings.flag("speak"))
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

func battery() -> (level: Int, charging: Bool)? {
    let blob = IOPSCopyPowerSourcesInfo().takeRetainedValue()
    for s in IOPSCopyPowerSourcesList(blob).takeRetainedValue() as [CFTypeRef] {
        if let d = IOPSGetPowerSourceDescription(blob, s)?.takeUnretainedValue() as? [String: Any],
           let level = d[kIOPSCurrentCapacityKey] as? Int {
            return (level, d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
    }
    return nil
}

// Doluluk gerçek yüzdeyle orantılı; %20 ve altı kırmızı, şarjdayken yeşil
struct BatteryView: View {
    var body: some View {
        if let power = battery() {
            HStack(spacing: 6) {
                if power.charging { Image(systemName: "bolt.fill") }
                HStack(spacing: 1) {
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3.5).strokeBorder(lineWidth: 1).opacity(0.7)
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(power.charging ? Color.green : power.level <= 20 ? Color.red : Color.white)
                            .frame(width: max(2, 19 * CGFloat(power.level) / 100), height: 8)
                            .padding(.leading, 2)
                    }
                    .frame(width: 23, height: 12)
                    Capsule().frame(width: 2, height: 4).opacity(0.7)
                }
                Text("%\(power.level)")
            }
        }
    }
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

func closedNotchSize(_ model: Model, _ settings: Settings) -> CGSize {
    guard settings.cameraHeight > 0 else {
        return CGSize(width: settings.number("closedWidth").wrappedValue, height: settings.number("closedHeight").wrappedValue)
    }
    let badge = settings.flag("claude").wrappedValue && model.claude.state != nil
    // +16: üstteki içe kıvrılan köşeler (her yanda 8)
    let width = settings.cameraWidth + (model.countdown.end != nil || badge ? 140 : 16)
    return CGSize(width: width, height: settings.cameraHeight)
}

// Farenin "çentiğin üstünde" sayıldığı alan: ekranda görünen çentiğin tam sınırları
func notchArea(_ model: Model, _ settings: Settings) -> CGRect {
    guard let screen = NSScreen.screens.first?.frame else { return .zero }
    var size = closedNotchSize(model, settings)
    size.width -= 16
    if model.open {
        size = CGSize(width: settings.number("openWidth").wrappedValue - 16, height: settings.openHeight)
    }
    // +1: fare ekranın en üst kenarındayken de içeride sayılsın
    return CGRect(x: screen.midX - size.width / 2, y: screen.maxY - size.height, width: size.width, height: size.height + 1)
}

struct NotchView: View {
    @ObservedObject var model: Model
    @ObservedObject var settings: Settings
    var openSettings: () -> Void
    @ObservedObject var countdown: Countdown
    @ObservedObject var claude: ClaudeStatus
    let tick = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    func on(_ key: String) -> Bool { settings.flag(key).wrappedValue }
    func size(_ key: String) -> CGFloat { settings.number(key).wrappedValue }

    var closedWidth: CGFloat { closedNotchSize(model, settings).width }
    var badge: ClaudeStatus.State? { on("claude") ? claude.state : nil }
    var closedHeight: CGFloat { closedNotchSize(model, settings).height }
    var plain: Bool {
        !model.open && !model.closing && settings.cameraHeight > 0 && countdown.end == nil && badge == nil
    }
    // kamera çentiği olmayan ekranda kapalıyken hiçbir şey çizilmez (sayaç ya da Claude simgesi yoksa)
    var invisible: Bool {
        settings.cameraHeight == 0 && !model.open && !model.closing && countdown.end == nil && badge == nil
    }
    var glassy: Bool { on("glass") && !plain }

    func turnOff() {
        model.hovering = false
        model.ask.typing = false
        model.ask.voice.hush()
        model.update()
        settings.flag("enabled").wrappedValue = false
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                NotchShape(radius: model.open ? size("radius") : 10).fill(plain ? Color.black : glassy ? Color.clear : settings.color("background").wrappedValue)
                if glassy {
                    Glass(radius: model.open ? size("radius") : 10,
                          opacity: settings.number("glassOpacity").wrappedValue,
                          tint: settings.color("glassTint").wrappedValue.opacity(settings.number("glassTintAmount").wrappedValue),
                          shine: settings.number("glassShine").wrappedValue,
                          edge: settings.number("glassEdge").wrappedValue)
                }
                if let image = Photo.image, !plain, !glassy {
                    Color.clear
                        .overlay(Image(nsImage: image).resizable().scaledToFill())
                        .clipShape(NotchShape(radius: model.open ? size("radius") : 10))
                        .allowsHitTesting(false)
                }
                ThemeView(id: plain || glassy ? "none" : settings.text("theme").wrappedValue, animated: on("animated"))
                    .clipShape(NotchShape(radius: model.open ? size("radius") : 10))
                PatternView(kind: plain || glassy ? "none" : settings.text("pattern").wrappedValue,
                            color: settings.color("patternColor").wrappedValue,
                            step: size("patternSize"))
                    .opacity(settings.number("patternOpacity").wrappedValue)
                    .clipShape(NotchShape(radius: model.open ? size("radius") : 10))
                if model.open && !glassy && (settings.text("theme").wrappedValue != "none"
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
                            Button { openSettings() } label: {
                                Image(systemName: "gearshape.fill").font(.system(size: 13, weight: .bold))
                                    .padding(6)
                                    .background(.black.opacity(0.55), in: Circle())
                                    .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .help("Ayarlar")
                            Button { turnOff() } label: {
                                Image(systemName: "power").font(.system(size: 13, weight: .bold))
                                    .padding(6)
                                    .background(.black.opacity(0.55), in: Circle())
                                    .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .help("Çentiği kapat (menü çubuğundan geri açılır)")
                            if on("battery") {
                                BatteryView()
                                    .font(.system(size: 14, weight: .medium))
                            }
                        }
                        if on("music") { MusicRow(music: model.music) }
                        if on("timer") { TimerRow(countdown: countdown, now: context.date) }
                        if on("showShelf") { ShelfRow(shelf: model.shelf) }
                        if on("claude") { ClaudeRow(status: claude, ask: model.ask, voice: model.ask.voice) }
                        }
                        .frame(maxHeight: .infinity, alignment: .top)
                        .foregroundStyle(settings.color("foreground").wrappedValue)
                        .shadow(color: .black, radius: 1, x: 0, y: 1)
                        .shadow(color: .black.opacity(0.9), radius: 4)
                        .padding(.horizontal, 32)
                        .padding(.top, settings.cameraHeight + 8)
                    }
                    .transition(.opacity)
                } else {
                    if countdown.end != nil {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(countdown.remaining(at: context.date))
                            .font(.system(size: 13, weight: .semibold).monospacedDigit())
                            .foregroundStyle(Color.white)
                            .shadow(color: .black, radius: 3)
                            .frame(maxWidth: .infinity, alignment: settings.cameraHeight > 0 ? .trailing : .center)
                            .padding(.horizontal, 18)
                    }
                    }
                    if let state = badge {
                        Image(systemName: state.symbol)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(state.color)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 24)
                    }
                }
            }
            .frame(width: model.open ? size("openWidth") : closedWidth, height: model.open ? settings.openHeight : closedHeight)
            .contentShape(Rectangle())
            .onReceive(tick) { _ in if model.open && on("music") { model.music.refresh() } }
            .opacity(invisible ? 0 : 1)
            .contextMenu {
                Button("Ayarlar…") { openSettings() }
                Button("Çentiği kapat") { turnOff() }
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
    private let inside: () -> Bool

    init(model: Model, content: NSView, enabled: @escaping () -> Bool, inside: @escaping () -> Bool) {
        self.model = model
        self.enabled = enabled
        self.inside = inside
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
    private func track() -> NSDragOperation {
        guard enabled(), model.open || inside() else { return [] }
        if !model.dropping { target(true) }
        return .copy
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { track() }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { track() }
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

// Çerçevesiz panel, yazı yazılabilsin diye etkin pencere olabilmeli
final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

// Buzlu cam: arkadaki pencereleri bulanıklaştırır, çentik şekline maskelenir
final class GlassView: NSVisualEffectView {
    var radius: CGFloat = 22 { didSet { needsLayout = true } }

    override func layout() {
        super.layout()
        let shape = NotchShape(radius: radius)
        maskImage = NSImage(size: bounds.size, flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.addPath(shape.path(in: rect).cgPath)
            context.fillPath()
            return true
        }
    }
}

struct GlassBackground: NSViewRepresentable {
    var radius: CGFloat
    var opacity: Double
    func makeNSView(context: Context) -> GlassView {
        let view = GlassView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .vibrantDark)
        return view
    }
    func updateNSView(_ view: GlassView, context: Context) {
        view.radius = radius
        view.alphaValue = opacity
    }
}

// Cam hissi: bulanıklık + üstten vuran ışık + ince parlak kenar
struct Glass: View {
    var radius: CGFloat
    var opacity: Double
    var tint: Color
    var shine: Double
    var edge: Double
    var body: some View {
        ZStack {
            GlassBackground(radius: radius, opacity: opacity)
            NotchShape(radius: radius).fill(tint)
            NotchShape(radius: radius)
                .fill(LinearGradient(colors: [.white.opacity(shine), .white.opacity(shine * 0.15), .white.opacity(shine * 0.45)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            NotchShape(radius: radius)
                .stroke(LinearGradient(colors: [.white.opacity(edge * 0.2), .white.opacity(edge)],
                                       startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }
        .allowsHitTesting(false)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var panel: NSPanel!
    let model = Model()
    let settings = Settings()
    var window: NSWindow?
    var item: NSStatusItem!
    private var enteredAt: Date?

    // saniyede 20 kez farenin yerine bakılır; kısa bir bekleme, üstünden geçip giderken açılmayı önler
    func watchMouse() {
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self else { return }
            let inside = self.settings.flag("enabled").wrappedValue
                && notchArea(self.model, self.settings).contains(NSEvent.mouseLocation)
            if !inside {
                self.enteredAt = nil
            } else if self.enteredAt == nil {
                self.enteredAt = Date()
            }
            let hovering = inside && (self.model.open || Date().timeIntervalSince(self.enteredAt ?? Date()) >= 0.12)
            if hovering != self.model.hovering {
                self.model.hovering = hovering
                self.model.update()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }
    var statusWatch: AnyCancellable?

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
        panel = KeyPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 140),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        let host = ClickThroughView(rootView: NotchView(model: model, settings: settings, openSettings: { [weak self] in self?.openSettings() }, countdown: model.countdown, claude: model.claude))
        host.frame = NSRect(x: 0, y: 0, width: 420, height: 140)
        panel.contentView = DropView(model: model, content: host) { [settings] in settings.flag("showShelf").wrappedValue }
            inside: { [model, settings] in notchArea(model, settings).contains(NSEvent.mouseLocation) }
        settings.onChange = { [weak self] in self?.place() }
        let ask = model.ask
        ask.onChange = { [weak self] in
            guard let self else { return }
            self.settings.claudeExtra = (ask.answer.isEmpty ? 0 : 96) + (self.model.claude.state == nil ? 0 : 22)
            self.settings.changed()
        }
        ask.onIdle = { [weak self] in self?.model.update() }
        statusWatch = model.claude.$state.receive(on: DispatchQueue.main).sink { _ in ask.onChange() }
        // başka yere tıklayınca yazma modu biter
        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
            ask.typing = false
            self?.model.update()
        }
        place()

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "Uppersist")
        let menu = NSMenu()
        menu.addItem(withTitle: "Ayarlar…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Çık", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let toggle = menu.insertItem(withTitle: "Çentiği göster", action: #selector(toggleNotch), keyEquivalent: "", at: 0)
        toggle.target = self
        toggle.tag = 1
        toggle.state = settings.flag("enabled").wrappedValue ? .on : .off
        item.menu = menu
        if CommandLine.arguments.contains("--enable-login") {
            Login.enabled = true
            NSLog("login=\(Login.enabled)")
        }
        watchMouse()
        openSettings()
        DispatchQueue.main.async { [weak self] in self?.askAboutClaude() }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.place() }
    }

    // yalnızca ilk açılışta sorulur; sonrası Ayarlar → Araçlar'dan
    func askAboutClaude() {
        guard !UserDefaults.standard.bool(forKey: "claudeAsked") else { return }
        let alert = NSAlert()
        alert.messageText = "Claude kullanıyor musun?"
        alert.informativeText = "Evet dersen çentikte Claude Code durumu ve soru kutusu görünür. Claude Code kurulu ve giriş yapılmış olmalı.\n\nSonradan Ayarlar → Araçlar'dan değiştirebilirsin."
        alert.addButton(withTitle: "Evet, göster")
        alert.addButton(withTitle: "Hayır")
        NSApp.activate(ignoringOtherApps: true)
        let yes = alert.runModal() == .alertFirstButtonReturn
        UserDefaults.standard.set(true, forKey: "claudeAsked")
        settings.flag("claude").wrappedValue = yes
    }

    @objc func toggleNotch() {
        let flag = settings.flag("enabled")
        flag.wrappedValue.toggle()
    }

    func place() {
        let enabled = settings.flag("enabled").wrappedValue
        item?.menu?.item(withTag: 1)?.state = enabled ? .on : .off
        if enabled { panel.orderFrontRegardless() } else { panel.orderOut(nil) }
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
