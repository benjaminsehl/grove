import SwiftUI

/// Opens the editor for the part of a plan that was tapped, and says so when a change wasn't saved.
struct PlanEditing: ViewModifier {
    let climate: Climate?
    @Bindable var draft: PlanDraft
    var forecast: HeatingForecast?
    @Environment(HouseStore.self) private var store

    func body(content: Content) -> some View {
        content
            .sheet(item: $draft.editing) { edit in
                if let climate, let plan = climate.schedule?.plan {
                    PlanEditor(climate: climate, edit: edit, plan: plan, forecast: forecast) { draft.save($0, for: climate, in: store) }
                }
            }
            .alert(
                "The schedule didn’t change",
                isPresented: Binding { draft.problem != nil } set: { if !$0 { draft.problem = nil } }
            ) {
                Button("OK") {}
            } message: {
                Text(draft.problem ?? "")
            }
            .sensoryFeedback(.success, trigger: draft.saving) { $0 != nil && $1 == nil && draft.problem == nil }
    }
}
