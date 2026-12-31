extension String {
    /// A name without punctuation, so either kind of apostrophe finds the same room or light.
    var fileName: String {
        lowercased().filter { $0.isLetter || $0.isNumber || $0 == " " }.replacing(" ", with: "-")
    }
}
