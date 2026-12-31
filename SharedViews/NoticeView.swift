import SwiftUI

/// Says so, briefly, when something didn't work.
struct NoticeView: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let notice = store.notice {
            Label(notice, systemImage: "exclamationmark.triangle.fill")
                .font(.callout.weight(.medium))
                .padding(.horizontal, 18)
                .frame(minHeight: 48)
                .glassEffect()
                .padding()
                .task(id: notice) {
                    try? await Task.sleep(for: .seconds(4))
                    if !Task.isCancelled { store.dismissNotice() }
                }
        }
    }
}
