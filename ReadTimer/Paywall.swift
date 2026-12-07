import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    private let purchaseStyle = ReadingButton(primary: true, minHeight: 52, cornerRadius: 14)
    var firstLaunch = false
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if firstLaunch {
                    Button(action: close) {
                        Label(L.t("paid.continueFree"), systemImage: "xmark")
                    }
                    .buttonStyle(QuietButton())
                    .background(Design.pale, in: Capsule())
                    .accessibilityLabel(L.t("paid.continueFree"))
                    .accessibilityIdentifier("paywall.continueFree")
                } else {
                    Button(L.t("common.done"), action: close)
                        .buttonStyle(QuietButton())
                        .accessibilityIdentifier("sheet.done")
                }
            }
            .frame(maxWidth: 540)
            .padding(.horizontal, 22)
            .padding(.top, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    hero
                    comparison
                    features
                    if typeSize.isAccessibilitySize { purchaseControls }
                }
                .frame(maxWidth: 540)
                .padding(.horizontal, 22)
                .padding(.bottom, 14)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)

            if !typeSize.isAccessibilitySize {
                VStack(spacing: 0) {
                    Divider().overlay(Design.line)
                    purchaseControls
                        .frame(maxWidth: 540)
                        .padding(.horizontal, 22)
                        .padding(.top, 10)
                        .padding(.bottom, 4)
                }
                .background(Design.paper)
            }
        }
        .background(Design.paper)
        .task { await model.loadProducts() }
    }

    private var hero: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("paid.title"))
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("paywall.title")
                Text(L.t("paid.heroBenefit")).font(.subheadline)
                if let message = model.legacyAccessMessage {
                    Text(message)
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 9))
                        .accessibilityIdentifier("paywall.legacyRemaining")
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)

            if !typeSize.isAccessibilitySize {
                Image(systemName: "books.vertical.fill")
                    .font(.system(size: 32, weight: .medium))
                    .rotationEffect(.degrees(-8))
                    .frame(width: 68, height: 68)
                    .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 22))
                    .accessibilityHidden(true)
            }
        }
        .padding(18)
        .foregroundStyle(Design.cream)
        .background(PremiumPalette.gradient, in: RoundedRectangle(cornerRadius: 20))
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: 12) {
            feature(L.t("paid.library"), benefit: L.t("paid.libraryBenefit"),
                    symbol: "books.vertical", color: Design.green)
            feature(L.t("paid.analytics"), benefit: L.t("paid.analyticsBenefit"),
                    symbol: "chart.bar.xaxis", color: PremiumPalette.summary)
            feature(L.t("paid.reports"), benefit: L.t("paid.reportsBenefit"),
                    symbol: "square.and.arrow.up", color: PremiumPalette.target)
            feature(L.t("paid.personalize"), benefit: L.t("paid.personalizeBenefit"),
                    symbol: "paintpalette", color: Design.danger)
        }
        .modifier(PaperCard())
        .shadow(color: Design.ink.opacity(0.06), radius: 12, x: 0, y: 4)
    }

    private func feature(_ title: String, benefit: String, symbol: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconTile(symbol: symbol, color: color)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(benefit).font(.subheadline).foregroundStyle(Design.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var comparison: some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 9) {
            GridRow {
                Color.clear
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
                Text(L.t("paid.freePlan"))
                    .foregroundStyle(Design.muted)
                    .gridColumnAlignment(.center)
                Text(L.t("paid.premiumPlan"))
                    .foregroundStyle(Design.green)
                    .gridColumnAlignment(.center)
            }
            .font(.footnote.weight(.semibold))
            .multilineTextAlignment(.center)
            Divider().gridCellUnsizedAxes(.horizontal)
            limitRow(L.t("paid.library"), free: L.f("paid.bookCount", FreeReading.bookLimit),
                     pro: L.t("paid.unlimited"))
            limitRow(L.t("home.history"), free: L.f("paid.historyRange", FreeReading.historyDays),
                     pro: L.t("paid.fullRange"))
            comparisonRow(L.t("paid.advancedTools"))
        }
        .modifier(PaperCard())
    }

    private func limitRow(_ title: String, free: String, pro: String) -> some View {
        GridRow {
            comparisonTitle(title)
            Text(free).font(.footnote).foregroundStyle(Design.muted).multilineTextAlignment(.center)
                .accessibilityLabel(L.t("paid.freePlan")).accessibilityValue(free)
            Text(pro).font(.footnote.weight(.semibold)).foregroundStyle(Design.green).multilineTextAlignment(.center)
                .accessibilityLabel(L.t("paid.premiumPlan")).accessibilityValue(pro)
        }
    }

    private func comparisonRow(_ title: String) -> some View {
        GridRow {
            comparisonTitle(title)
            inclusionMark(false, plan: L.t("paid.freePlan"))
            inclusionMark(true, plan: L.t("paid.premiumPlan"))
        }
    }

    private func comparisonTitle(_ title: String) -> some View {
        Text(title).font(.footnote)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inclusionMark(_ included: Bool, plan: String) -> some View {
        Image(systemName: included ? "checkmark" : "minus")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(included ? Design.green : Design.muted)
            .accessibilityLabel(plan)
            .accessibilityValue(L.t(included ? "paid.included" : "paid.notIncluded"))
    }

    private var purchaseControls: some View {
        VStack(spacing: 5) {
            if model.entitlement?.purchasedPro == true {
                Label(L.t("paid.unlocked"), systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundStyle(Design.green)
                    .accessibilityIdentifier("paywall.unlocked")
            } else if let price = model.price {
                Button {
                    Task { await model.purchasePro() }
                } label: {
                    Label(L.f("paid.buyLifetime", price), systemImage: "lock.open")
                }
                .buttonStyle(purchaseStyle)
                .disabled(model.purchasing)
                .accessibilityIdentifier("paywall.buy")
            } else {
                Button {
                    Task { await model.loadProducts() }
                } label: {
                    if model.loadingPrice {
                        ProgressView()
                            .tint(Design.cream)
                            .accessibilityLabel(L.t("paid.loadPrice"))
                    } else {
                        Text(L.t("paid.loadPrice"))
                    }
                }
                .buttonStyle(purchaseStyle)
                .disabled(model.loadingPrice || model.purchasing)
                .accessibilityIdentifier("paywall.reload")
            }
            Text(L.t("paid.terms")).font(.footnote).foregroundStyle(Design.muted)
            Button(L.t("paid.restore")) { Task { await model.restore() } }
                .buttonStyle(QuietButton())
                .accessibilityIdentifier("paywall.restore")
                .disabled(model.purchasing)
            if model.purchaseMessage != L.t("paid.unlocked") {
                MessageLine(text: model.purchaseMessage)
            }
        }
        .multilineTextAlignment(.center)
    }
}
