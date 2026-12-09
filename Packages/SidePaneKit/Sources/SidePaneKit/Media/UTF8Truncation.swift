public enum UTF8Truncation {
    public static func truncated(_ text: String, maxBytes: Int) -> String {
        var scalars = String.UnicodeScalarView()
        var byteCount = 0
        for scalar in text.unicodeScalars {
            byteCount += String(scalar).utf8.count
            guard byteCount <= maxBytes else { break }
            scalars.append(scalar)
        }
        return String(scalars)
    }
}
