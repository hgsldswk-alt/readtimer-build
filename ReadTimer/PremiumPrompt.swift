import SwiftUI

struct PremiumPrompt {
    var confirm: (@MainActor () -> Void)?

    @MainActor
    mutating func open(_ feature: PremiumFeature, model: AppModel, locked: @escaping @MainActor () -> Void,
                       action: @escaping @MainActor (_ sample: Bool) async -> Bool) {
        let run = {
            Task { @MainActor in
                await model.usePremium(feature, locked: locked, action: action)
            }
        }
        if model.hasPro {
            _ = run()
        } else if model.canSample(feature) {
            confirm = { _ = run() }
        } else {
            locked()
        }
    }
}

extension View {
    @MainActor
    func premiumConfirmation(_ prompt: Binding<PremiumPrompt>) -> some View {
        let presented = Binding(get: { prompt.wrappedValue.confirm != nil },
                                set: { if !$0 { prompt.wrappedValue.confirm = nil } })
        let confirm = prompt.wrappedValue.confirm
        return alert(L.t("sample.title"), isPresented: presented) {
            Button(L.t("sample.use"), action: { confirm?() })
            Button(L.t("common.cancel"), role: .cancel) {}
        }
    }
}
