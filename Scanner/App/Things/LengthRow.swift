import SwiftUI

/// A tape measurement to type, in feet, inches and eighths.
struct LengthRow: View {
    let name: String
    @Binding var length: Length?

    @State private var feet: Double?
    @State private var inches: Double?
    @State private var eighths = 0

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                Text(name).lineLimit(1).fixedSize()
                Spacer(minLength: 0)
                fields
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(name)
                fields
            }
        }
        .onAppear(perform: show)
        .onChange(of: [feet, inches, Double(eighths)]) {
            let typed = Length(feet: feet, inches: inches, eighths: eighths)
            if typed != length { length = typed }
        }
    }

    private var fields: some View {
        HStack(spacing: 8) {
            field("ft", $feet)
            field("in", $inches)
            Picker("Fraction of an inch", selection: $eighths) {
                ForEach(0..<8, id: \.self) { Text($0 == 0 ? "0" : Length.fractions[$0]).tag($0) }
            }
            .labelsHidden()
            .tint(eighths == 0 ? .secondary : .ember)
            .frame(width: 64)
        }
    }

    private func field(_ unit: String, _ value: Binding<Double?>) -> some View {
        HStack(spacing: 4) {
            TextField("–", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .accessibilityLabel("\(name), \(unit == "ft" ? "feet" : "inches")")
            Text(unit).font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .frame(width: 72, height: 44)
        .background(.backdrop, in: .rect(cornerRadius: 10))
    }

    private func show() {
        guard let parts = length?.parts else { return }
        feet = parts.feet == 0 ? nil : Double(parts.feet)
        inches = Double(parts.inches)
        eighths = parts.eighths
    }
}
