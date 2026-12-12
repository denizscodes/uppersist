import SwiftUI
#if os(iOS)
import UIKit
#endif

// iPadOS başka uygulamaların üstüne çizime izin vermediği için çentik bu uygulamanın içinde durur.

final class Store: ObservableObject {
    @Published var open = false
    @Published var theme = UserDefaults.standard.string(forKey: "theme") ?? "sunset" {
        didSet { UserDefaults.standard.set(theme, forKey: "theme") }
    }
    @Published var note = UserDefaults.standard.string(forKey: "note") ?? "" {
        didSet { UserDefaults.standard.set(note, forKey: "note") }
    }
    @Published var enabled = UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "enabled") }
    }
    @Published var glass = UserDefaults.standard.bool(forKey: "glass") {
        didSet { UserDefaults.standard.set(glass, forKey: "glass") }
    }
    @Published var end: Date?

    func start(_ minutes: Int) { end = Date().addingTimeInterval(Double(minutes * 60)) }
    func remaining(at now: Date) -> String? {
        guard let end, end > now else { return nil }
        let s = Int(end.timeIntervalSince(now).rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

func battery() -> String {
    #if os(iOS)
    UIDevice.current.isBatteryMonitoringEnabled = true
    let level = UIDevice.current.batteryLevel
    if level >= 0 { return "%\(Int((level * 100).rounded()))" }
    #endif
    return "—"
}

struct NotchView: View {
    @ObservedObject var store: Store

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ZStack {
                Color.black
                if store.open {
                    ThemeView(id: store.theme, animated: true)
                    if store.glass {
                        panel(context.date)
                            .padding(.vertical, 10)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.4), lineWidth: 1))
                            .padding(8)
                    } else {
                        Color.black.opacity(0.4)
                        panel(context.date)
                    }
                } else {
                    Text(store.remaining(at: context.date) ?? "")
                        .font(.headline.monospacedDigit())
                }
            }
            .foregroundStyle(.white)
            .frame(width: store.open ? 360 : 200, height: store.open ? 200 : 36)
            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22))
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { store.open.toggle() }
            }
        }
    }

    func panel(_ now: Date) -> some View {
        VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading) {
                    Text(now, format: .dateTime.hour().minute().second()).font(.title.bold().monospacedDigit())
                    Text(now, format: .dateTime.weekday(.wide).day().month(.wide)).font(.subheadline)
                }
                Spacer()
                Label(battery(), systemImage: "battery.100")
            }
            if !store.note.isEmpty { Text(store.note).lineLimit(2) }
            HStack {
                if let left = store.remaining(at: now) {
                    Text(left).font(.title3.monospacedDigit())
                    Spacer()
                    Button("Durdur") { store.end = nil }
                } else {
                    Button("5 dk") { store.start(5) }
                    Button("15 dk") { store.start(15) }
                    Button("25 dk") { store.start(25) }
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .shadow(color: .black, radius: 3)
        .padding(.horizontal, 22)
    }
}

struct RootView: View {
    @StateObject private var store = Store()

    var body: some View {
        ZStack(alignment: .top) {
            Form {
                Toggle("Çentik açık", isOn: $store.enabled)
                Section("Görünüm") {
                    Picker("Tema", selection: $store.theme) {
                        ForEach(themes, id: \.id) { Text($0.name).tag($0.id) }
                    }
                    Toggle("Buzlu cam", isOn: $store.glass)
                    TextField("Kendi notun", text: $store.note)
                }
                Section { Text("Üstteki çentiğe dokununca açılır.") }
            }
            .padding(.top, 220)
            if store.enabled { NotchView(store: store) }
        }
        #if os(iOS)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        #endif
    }
}

@main
struct UppersistApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
    }
}
