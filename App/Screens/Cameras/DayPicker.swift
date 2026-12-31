import SwiftUI

/// Goes to another day, at the same time of day.
struct DayPicker: View {
    /// Since when there are recordings.
    let start: Date
    @State private var isOpen = false
    private let video = PastVideo.shared

    var body: some View {
        let now = Date.now, shown = video.position ?? now
        if !Calendar.current.isDate(start, inSameDayAs: now) {
            Button(Calendar.current.isDate(shown, inSameDayAs: now) ? "Today" : shown.formatted(.dateTime.weekday().month().day())) { isOpen = true }
                .popover(isPresented: $isOpen) {
                    DatePicker("Day", selection: Binding { shown } set: { go(to: $0) }, in: start...now, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                        .frame(width: 320)
                        .padding()
                        .presentationCompactAdaptation(.popover)
                }
        }
    }

    private func go(to date: Date) {
        video.show(max(date, start))
        isOpen = false
    }
}
