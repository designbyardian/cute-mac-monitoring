import AppKit
import SwiftUI

private struct SettingsView: View {
    @ObservedObject var appearance: Appearance

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    section(tr("Karakter", "Character")) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 12)], spacing: 14) {
                            ForEach(Character.all) { CharacterButton(character: $0, appearance: appearance) }
                        }
                    }
                    section(tr("Tema", "Theme")) {
                        Picker(tr("Warna", "Colors"), selection: $appearance.lightMode) { ForEach(LightMode.allCases) { Text($0.name).tag($0) } }
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 380)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 12)], spacing: 14) {
                            ForEach(Theme.all) { ThemeButton(theme: $0, appearance: appearance) }
                        }
                    }
                }
                .padding(20)
            }
            Divider()
            // Always in view, however far the themes are scrolled.
            VStack(alignment: .leading, spacing: 20) {
                section(tr("Data saat widget terbuka", "Shown when the widget is open")) {
                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], spacing: 8) {
                        ForEach(Metric.allCases) { metric in
                            Toggle(metric.name, isOn: Binding(get: { appearance.shows(metric) },
                                                             set: { appearance.set(metric, shown: $0) }))
                        }
                    }
                }
                section(tr("Data saat widget kecil", "Shown when the widget is small")) {
                    HStack(spacing: 20) {
                        picker(tr("Kiri", "Left"), $appearance.left)
                        picker(tr("Kanan", "Right"), $appearance.right)
                    }
                }
            }
            .padding(20)
        }
        .frame(minWidth: 500, minHeight: 520)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func picker(_ title: String, _ value: Binding<CompactItem>) -> some View {
        Picker(title, selection: value) { ForEach(CompactItem.allCases) { Text($0.name).tag($0) } }
    }
}

private struct CharacterButton: View {
    let character: Character
    @ObservedObject var appearance: Appearance
    @State private var hovering = false
    private var selected: Bool { appearance.characterID == character.id }

    var body: some View {
        Button { appearance.characterID = character.id } label: {
            VStack(spacing: 5) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(hovering ? 0.1 : 0.05))
                    if let image = NSImage(contentsOf: character.picture) { Image(nsImage: image).resizable().interpolation(.high).scaledToFit().padding(8) }
                    RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 3)
                }
                .frame(height: 78)
                HStack(spacing: 4) {
                    if selected { Image(systemName: "checkmark").font(.caption.bold()) }
                    Text(character.name).font(.callout).fontWeight(selected ? .semibold : .regular).lineLimit(1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(character.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ThemeButton: View {
    let theme: Theme
    @ObservedObject var appearance: Appearance
    @State private var hovering = false
    private var selected: Bool { appearance.themeID == theme.id }

    var body: some View {
        Button { appearance.themeID = theme.id } label: {
            VStack(alignment: .leading, spacing: 5) {
                Group {
                    if let image = theme.thumbnail(light: appearance.light) { Image(nsImage: image).resizable() } else { Color(nsColor: Palette.plainGround) }
                }
                .aspectRatio(382 / 226, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .padding(3)
                .overlay(RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(hovering ? 0.35 : 0), lineWidth: selected ? 3 : 1))
                HStack(spacing: 4) {
                    if selected { Image(systemName: "checkmark").font(.caption.bold()) }
                    Text(theme.name).font(.callout).fontWeight(selected ? .semibold : .regular).lineLimit(1)
                }
                .padding(.leading, 4)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private final class ClosableWindow: NSWindow {
    // This app has no menu bar, so Escape and Command-W are handled here.
    override func cancelOperation(_ sender: Any?) { performClose(sender) }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command, event.charactersIgnoringModifiers == "w" {
            performClose(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

final class SettingsWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    var onClose: (() -> Void)?

    func show() {
        if window == nil {
            let new = ClosableWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 720),
                                     styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            new.title = tr("Karakter, tema, dan data", "Character, theme and data")
            new.contentView = NSHostingView(rootView: SettingsView(appearance: .shared))
            new.isReleasedWhenClosed = false
            new.delegate = self
            new.center()
            window = new
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        // Frees the thumbnails; the window is built again next time.
        window?.contentView = nil
        window = nil
        onClose?()
    }
}
