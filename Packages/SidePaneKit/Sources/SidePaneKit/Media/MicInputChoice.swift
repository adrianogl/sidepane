public enum MicInputChoice {
    public static func preferredUID(saved: String?, available: [String], builtIn: String?) -> String? {
        if let saved, available.contains(saved) {
            return saved
        }
        return builtIn.flatMap { available.contains($0) ? $0 : nil }
    }
}
