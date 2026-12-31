import SwiftUI

struct SetupFieldView: View {
    let field: SetupField
    @Binding var value: JSONValue?

    var body: some View {
        switch field.kind {
        case .text(isSecret: true):
            SecureField(field.name, text: text)
        case .text(isSecret: false):
            TextField(field.name, text: text).textInputAutocapitalization(.never).autocorrectionDisabled()
        case .number(let isWhole):
            LabeledContent(field.name) {
                TextField(field.name, text: text).keyboardType(isWhole ? .numberPad : .decimalPad).multilineTextAlignment(.trailing)
            }
        case .toggle:
            Toggle(field.name, isOn: Binding { value?.bool ?? false } set: { value = .bool($0) })
        case .choice(let choices):
            Picker(field.name, selection: Binding { value?.string } set: { value = $0.map(JSONValue.string) }) {
                if value?.string == nil { Text("None").tag(String?.none) }
                ForEach(choices) { Text($0.name).tag(Optional($0.id)) }
            }
        case .choices(let choices):
            DisclosureGroup(field.name) {
                ForEach(choices) { choice in Toggle(choice.name, isOn: isChosen(choice)) }
            }
        case .unknown:
            EmptyView()
        }
    }

    private var text: Binding<String> {
        Binding { value?.string ?? value?.number.map { $0.formatted(.number.grouping(.never)) } ?? "" } set: { value = .string($0) }
    }

    private func isChosen(_ choice: SetupStep.Choice) -> Binding<Bool> {
        Binding { value?.strings?.contains(choice.id) ?? false } set: { isOn in
            value = .strings((value?.strings ?? []).filter { $0 != choice.id } + (isOn ? [choice.id] : []))
        }
    }
}
