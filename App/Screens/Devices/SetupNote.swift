import SwiftUI

/// Home Assistant's own words, which can have links in them.
struct SetupNote: View {
    let text: String?

    var body: some View {
        if let text {
            let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            Text((try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)).textCase(nil)
        }
    }
}
