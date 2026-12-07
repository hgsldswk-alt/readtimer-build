import StoreKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL
    @State private var route: Route?
    @State private var premiumPrompt = PremiumPrompt()
    let close: () -> Void

    private enum Route: String, Identifiable {
        case goal, goalImport, reminders, themes, privacy, paywall
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: L.t("home.settings"), close: close)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    actions
                    ShareStatus()
                    MessageLine(text: model.error, warning: true)
                }.padding(22)
            }
        }
        .modifier(ShareHost())
        .premiumConfirmation($premiumPrompt)
        .sheet(item: $route) { destination in
            Group {
                switch destination {
                case .goal: GoalEditor { route = nil }
                case .goalImport: GoalImportView { route = nil }
                case .reminders: ReadingReminders { route = nil }
                case .themes: ReadingThemes { route = nil }
                case .privacy: privacy
                case .paywall: PaywallView { route = nil }
                }
            }.background(Design.paper).presentationDragIndicator(.visible).presentationBackground(Design.paper)
        }
    }

    private var actions: some View {
        VStack(spacing: 18) {
            if !Launch.isFree {
                purchaseCard
            }
            VStack(spacing: 0) {
                let canViewGoal = model.hasPro || model.canSample(.goalEdit) || model.library.goalMinutes != nil
                ActionRow(title: L.t("goal.title"), id: "settings.goal", icon: "target",
                          color: PremiumPalette.target, locked: !model.hasPro && model.library.goalMinutes == nil) {
                    show(canViewGoal ? .goal : .paywall)
                }
                ActionRow(title: L.t("goal.import"), id: "settings.import", icon: "square.and.arrow.down",
                          locked: !model.hasPro) {
                    show(model.hasPro || model.canSample(.goalImport) ? .goalImport : .paywall)
                }
                ActionRow(title: L.t("history.export"), id: "settings.export", icon: "tablecells",
                          color: PremiumPalette.summary, locked: !model.hasPro) {
                    premiumPrompt.open(.csv, model: model, locked: { show(.paywall) }) { _ in
                        await model.exportCSV()
                    }
                }
                ActionRow(title: L.t("reminder.title"), id: "settings.reminders", icon: "bell", color: PremiumPalette.target) {
                    show(.reminders)
                }
                ActionRow(title: L.t("theme.title"), id: "settings.theme", icon: "paintpalette", locked: !model.hasPro) {
                    show(.themes)
                }
                ActionRow(title: L.t("settings.privacy"), id: "settings.privacy", icon: "hand.raised") { show(.privacy) }
                ActionRow(title: L.t("settings.rate"), id: "settings.rate", icon: "star",
                          color: PremiumPalette.target, action: rate)
            }
            .background(Design.white, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Design.line).allowsHitTesting(false))
        }
    }

    private var purchaseCard: some View {
        let purchased = model.entitlement?.purchasedPro == true
        return Button { show(.paywall) } label: {
            HStack(spacing: 12) {
                Image(systemName: purchased ? "checkmark.seal.fill" : "book.closed.fill")
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t(purchased ? "paid.unlocked" : "paid.title")).font(.headline)
                    if let message = model.legacyAccessMessage {
                        Text(message).font(.footnote)
                    } else if !purchased {
                        Text(L.t("paid.lifetime")).font(.footnote)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).accessibilityHidden(true)
            }
            .padding(16)
            .foregroundStyle(Design.cream)
            .background(PremiumPalette.gradient, in: RoundedRectangle(cornerRadius: 18))
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.pro")
    }

    private var privacy: some View {
        VStack(spacing: 0) {
            SheetHeader(title: L.t("settings.privacy")) { route = nil }
            ScrollView {
                Text(L.t("settings.privacyBody")).frame(maxWidth: .infinity, alignment: .leading).padding(22)
            }
        }
    }

    private func show(_ destination: Route) {
        model.error = nil
        model.shareRequested = false
        route = destination
    }

    private func rate() {
        guard !Launch.testing else { return }
        if let id = StoreLink.productID(),
           let url = URL(string: "itms-apps://apps.apple.com/app/id\(id)?action=write-review") {
            openURL(url)
        } else { requestReview() }
    }
}

struct GoalEditor: View {
    @EnvironmentObject private var model: AppModel
    @State private var minutes = ""
    @State private var validation: String?
    @State private var copied = false
    @State private var premiumPrompt = PremiumPrompt()
    @State private var showingPaywall = false
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: L.t("goal.title"), close: close)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let target = model.library.goalMinutes {
                        Text(L.f("goal.progress", model.week.seconds / 60, target))
                            .font(.headline).accessibilityIdentifier("goal.progress")
                    }
                    if model.hasPro || model.canSample(.goalEdit) {
                        InputField(title: L.t("goal.minutes"), placeholder: L.t("goal.example"),
                                   id: "goal.minutes", text: $minutes, keyboard: .numberPad)
                        Button(L.t("common.save"), action: save).buttonStyle(ReadingButton(primary: true))
                            .disabled(model.saving).accessibilityIdentifier("goal.save")
                    } else {
                        Button(L.t("paid.title")) { showingPaywall = true }.buttonStyle(ReadingButton(primary: true))
                            .accessibilityIdentifier("goal.unlock")
                    }
                    if let target = model.library.goalMinutes {
                        Button(L.t(copied ? "share.copied" : "goal.copy")) {
                            premiumPrompt.open(.goalShare, model: model, locked: { showingPaywall = true }) { _ in
                                UIPasteboard.general.string = GoalCode.make(target)
                                copied = true
                                return true
                            }
                        }.buttonStyle(ReadingButton()).accessibilityIdentifier("goal.copy")
                        if copied {
                            Text(GoalCode.make(target)).foregroundStyle(Design.muted)
                                .textSelection(.enabled).accessibilityIdentifier("goal.code")
                        }
                    }
                    MessageLine(text: validation ?? model.error, warning: true)
                }.padding(22)
            }.scrollDismissesKeyboard(.interactively)
        }
        .premiumConfirmation($premiumPrompt)
        .sheet(isPresented: $showingPaywall) { PaywallView { showingPaywall = false } }
        .onAppear {
            minutes = model.library.goalMinutes.map { String($0) } ?? ""
        }
    }

    private func save() {
        guard let value = ReadingInput.positive(minutes), GoalCode.range.contains(value) else {
            validation = L.t("error.goal")
            return
        }
        validation = nil
        copied = false
        premiumPrompt.open(.goalEdit, model: model, locked: { showingPaywall = true }) { _ in
            await model.saveGoal(value)
        }
    }
}

struct GoalImportView: View {
    @EnvironmentObject private var model: AppModel
    @State private var code = ""
    @State private var preview: Int?
    @State private var validation: String?
    @State private var pickingFile = false
    @State private var premiumPrompt = PremiumPrompt()
    @State private var showingPaywall = false
    @FocusState private var focused: Bool
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: L.t("goal.import"), close: close)
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    Text(L.t("goal.importHelp")).font(.subheadline).foregroundStyle(Design.muted)
                    InputField(title: L.t("goal.code"), placeholder: GoalCode.make(90),
                               id: "import.code", text: $code, focus: $focused)
                    Button(L.t("goal.chooseFile")) {
                        focused = false
                        pickingFile = true
                    }.buttonStyle(QuietButton()).accessibilityIdentifier("import.file")
                    Button(L.t("goal.preview")) { inspect(code) }
                        .buttonStyle(ReadingButton()).accessibilityIdentifier("import.preview")
                    if let preview {
                        Text(L.f("goal.previewMinutes", preview)).font(.title3.bold())
                            .accessibilityIdentifier("import.value")
                        if model.library.goalMinutes != nil {
                            Text(L.t("goal.replace")).font(.footnote).foregroundStyle(Design.muted)
                        }
                        Button(L.t("goal.apply")) {
                            focused = false
                            premiumPrompt.open(.goalImport, model: model, locked: { showingPaywall = true }) { _ in
                                guard await model.saveGoal(preview) else { return false }
                                close()
                                return true
                            }
                        }.buttonStyle(ReadingButton(primary: true))
                            .disabled(model.saving).accessibilityIdentifier("import.apply")
                    }
                    MessageLine(text: validation ?? model.error, warning: true)
                }.padding(22)
            }.scrollDismissesKeyboard(.interactively)
        }
        .premiumConfirmation($premiumPrompt)
        .sheet(isPresented: $showingPaywall) { PaywallView { showingPaywall = false } }
        .onChange(of: code) { _, value in
            if preview != GoalCode.parse(value) { preview = nil }
            validation = nil
        }
        .onAppear {
            if Launch.testing, let fixture = ProcessInfo.processInfo.environment["READTIMER_TEST_IMPORT"] {
                code = fixture
            }
        }
        .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.plainText]) { result in
            Task {
                do {
                    let url = try result.get()
                    let text = try await Task.detached { try Self.readCode(url) }.value
                    code = text
                    if let minutes = GoalCode.parse(text) { preview = minutes }
                    else {
                        await Task.yield()
                        inspect(text)
                    }
                } catch { validation = L.t("error.file") }
            }
        }
    }

    private func inspect(_ value: String) {
        focused = false
        preview = GoalCode.parse(value)
        validation = preview == nil ? L.t("error.code") : nil
    }

    private nonisolated static func readCode(_ url: URL) throws -> String {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let data = try file.read(upToCount: 1_025) ?? Data()
        guard data.count <= 1_024, let text = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return text.trimmingCharacters(in: CharacterSet(charactersIn: "\u{FEFF}"))
    }
}

