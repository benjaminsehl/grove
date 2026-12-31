import SwiftUI

/// Reads a HomeKit label with the camera, or takes the code by hand.
struct HomeKitCodeView: View {
    let progress: SetupProgress
    @State private var typed = ""
    @State private var last: HomeKitCode?
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(spacing: 20) {
            CodeScanner(onCode: use)
                .clipShape(.rect(cornerRadius: 20))
            Text("HomeKit code").font(.headline)
            boxes
            if let problem = progress.problem ?? progress.step?.form?.problems.values.first {
                Text(problem).foregroundStyle(.red)
            }
        }
        .padding()
        .overlay { if progress.isWorking { ProgressView().controlSize(.large) } }
    }

    /// The field itself stays out of sight under the boxes.
    private var boxes: some View {
        HStack(spacing: 6) {
            ForEach(0..<HomeKitCode.length, id: \.self, content: box)
        }
        .accessibilityHidden(true)
        .overlay {
            TextField("HomeKit code", text: $typed, prompt: Text(verbatim: ""))
                .keyboardType(.numberPad)
                .focused($isTyping)
                .foregroundStyle(.clear)
                .tint(.clear)
        }
        .contentShape(.rect)
        .onTapGesture { isTyping = true }
        .onChange(of: typed) {
            let digits = String(typed.filter(\.isNumber).prefix(HomeKitCode.length))
            if digits != typed { typed = digits }
            if let code = HomeKitCode(text: digits) { use(code) }
        }
    }

    private func box(_ index: Int) -> some View {
        Text(typed.dropFirst(index).prefix(1))
            .font(.title2.monospacedDigit())
            .frame(maxWidth: 40, minHeight: 48)
            .background(.button, in: .rect(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10).stroke(Color.ember, lineWidth: isTyping && index == typed.count ? 2 : 0)
            }
    }

    /// The camera sees the same label again and again, and a device stops listening after too many wrong codes.
    private func use(_ code: HomeKitCode) {
        guard !progress.isWorking, code != last else { return }
        last = code
        typed = code.digits
        isTyping = false
        Task {
            await progress.send(code)
            guard progress.step?.isHomeKitCode == true else { return }
            typed = ""
            // It didn't reach Home Assistant, so the same code can be right.
            if progress.problem != nil { last = nil }
        }
    }
}

#Preview {
    NavigationStack { SetupView(start: .waiting("demo-camera"), title: "Camera Hub") {} }
        .modifier(DemoPreview())
}
