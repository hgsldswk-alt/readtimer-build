import SwiftUI
import UserNotifications

enum ReadingTheme: String, CaseIterable {
    case forest, ocean, amber
    static let defaultsKey = Launch.testing ? "reading.theme.ui" : "reading.theme"

    var color: Color {
        switch self {
        case .forest: return Design.dark
        case .ocean: return Color(red: 0.10, green: 0.24, blue: 0.36)
        case .amber: return Color(red: 0.35, green: 0.23, blue: 0.15)
        }
    }

    var title: String {
        switch self {
        case .forest: return L.t("theme.forest")
        case .ocean: return L.t("theme.ocean")
        case .amber: return L.t("theme.amber")
        }
    }
}

struct ReadingThemes: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage(ReadingTheme.defaultsKey) private var selected = ReadingTheme.forest
    @State private var premiumPrompt = PremiumPrompt()
    @State private var showingPaywall = false
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: L.t("theme.title"), close: close)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(ReadingTheme.allCases, id: \.self) { theme in
                        let locked = theme != .forest && theme != selected && !model.hasPro
                        Button { select(theme) } label: {
                            HStack(spacing: 12) {
                                IconTile(symbol: "book.fill", color: theme.color)
                                Text(theme.title).font(.headline)
                                Spacer()
                                if selected == theme || locked {
                                    Image(systemName: locked ? "lock.fill" : "checkmark")
                                        .foregroundStyle(Design.green).accessibilityHidden(true)
                                }
                            }
                            .modifier(PaperCard())
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected == theme ? .isSelected : [])
                        .accessibilityHint(locked ? L.t("paid.title") : "")
                        .accessibilityIdentifier("theme.\(theme.rawValue)")
                    }
                }.padding(22)
            }
        }
        .premiumConfirmation($premiumPrompt)
        .sheet(isPresented: $showingPaywall) { PaywallView { showingPaywall = false } }
    }

    private func select(_ theme: ReadingTheme) {
        guard theme != selected else { return }
        if theme == .forest {
            selected = theme
        } else {
            premiumPrompt.open(.theme, model: model, locked: { showingPaywall = true }) { _ in
                selected = theme
                return true
            }
        }
    }
}

struct ReadingReminders: View {
    private struct Scheduled: Identifiable {
        let id: String
        let date: Date
    }

    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var phase
    @State private var dailyTime = Date()
    @State private var extraTime = Date().addingTimeInterval(300)
    @State private var dailyEnabled = false
    @State private var extras: [Scheduled] = []
    @State private var busy = false
    @State private var message: String?
    @State private var premiumPrompt = PremiumPrompt()
    @State private var showingPaywall = false
    private let center = UNUserNotificationCenter.current()
    private let dailyID = "reading.reminder.daily"
    private let extraPrefix = "reading.reminder.extra."
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: L.t("reminder.title"), close: close)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label(L.t("reminder.daily"), systemImage: "bell").font(.headline)
                        DatePicker(L.t("reminder.time"), selection: $dailyTime, displayedComponents: .hourAndMinute)
                        Button(L.t(dailyEnabled ? "common.save" : "reminder.enable")) {
                            let components = Calendar.current.dateComponents([.hour, .minute], from: dailyTime)
                            Task { _ = await schedule(dailyID, matching: components, repeats: true) }
                        }.buttonStyle(ReadingButton(primary: true))
                        if dailyEnabled {
                            Button(L.t("reminder.disable")) {
                                center.removePendingNotificationRequests(withIdentifiers: [dailyID])
                                dailyEnabled = false
                                message = nil
                            }.buttonStyle(QuietButton())
                        }
                    }.modifier(PaperCard())

                    VStack(alignment: .leading, spacing: 10) {
                        Label(L.t("reminder.extra"), systemImage: model.hasPro ? "bell.badge" : "lock.fill")
                            .font(.headline)
                        if model.hasPro || model.canSample(.extraReminder) {
                            DatePicker(L.t("reminder.time"), selection: $extraTime, in: Date()...)
                        }
                        Button(L.t("reminder.add")) { addExtra() }
                            .buttonStyle(ReadingButton()).accessibilityIdentifier("reminder.add")
                        ForEach(extras) { reminder in
                            HStack {
                                Text(reminder.date.formatted(date: .abbreviated, time: .shortened))
                                Spacer()
                                Button {
                                    center.removePendingNotificationRequests(withIdentifiers: [reminder.id])
                                    extras.removeAll { $0.id == reminder.id }
                                    message = nil
                                } label: {
                                    Image(systemName: "xmark").frame(width: 44, height: 44)
                                }.buttonStyle(.plain).accessibilityLabel(L.t("reminder.remove"))
                            }
                        }
                    }.modifier(PaperCard())
                    MessageLine(text: message, warning: true)
                }.padding(22).disabled(busy)
            }
        }
        .task(id: phase) { if phase == .active { await loadSchedule() } }
        .premiumConfirmation($premiumPrompt)
        .sheet(isPresented: $showingPaywall) { PaywallView { showingPaywall = false } }
    }

    private func addExtra() {
        premiumPrompt.open(.extraReminder, model: model, locked: { showingPaywall = true }) { _ in
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: extraTime)
            guard let date = Calendar.current.date(from: components), date > Date() else {
                message = L.t("reminder.future")
                return false
            }
            guard extras.count < 60 else {
                message = L.t("reminder.capacity")
                return false
            }
            return await schedule(extraPrefix + UUID().uuidString, matching: components, repeats: false)
        }
    }

    private func schedule(_ id: String, matching components: DateComponents, repeats: Bool) async -> Bool {
        guard !busy else { return false }
        busy = true
        message = nil
        defer { busy = false }
        do {
            guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                message = L.t("reminder.permission")
                return false
            }
            let content = UNMutableNotificationContent()
            content.title = L.t("app.shortName")
            content.body = L.t("reminder.notification")
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
            guard trigger.nextTriggerDate() != nil else {
                message = L.t("reminder.future")
                return false
            }
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            await loadSchedule()
            return true
        } catch {
            message = L.t("reminder.error")
            return false
        }
    }

    private func loadSchedule() async {
        let pending = await center.pendingNotificationRequests()
        let daily = pending.first { $0.identifier == dailyID }
        dailyEnabled = daily != nil
        if let trigger = daily?.trigger as? UNCalendarNotificationTrigger,
           let next = trigger.nextTriggerDate() {
            dailyTime = next
        }
        extras = pending.compactMap { request in
            guard request.identifier.hasPrefix(extraPrefix),
                  let trigger = request.trigger as? UNCalendarNotificationTrigger,
                  let date = trigger.nextTriggerDate() else { return nil }
            return Scheduled(id: request.identifier, date: date)
        }.sorted { $0.date < $1.date }
    }
}
