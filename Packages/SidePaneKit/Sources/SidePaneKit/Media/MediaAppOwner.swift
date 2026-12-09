public enum MediaAppOwner {
    public static func bundleID(forHelper helper: String, appBundleIDs: [String]) -> String? {
        appBundleIDs
            .filter { !$0.isEmpty && helper.hasPrefix($0 + ".") }
            .max { $0.count < $1.count }
    }
}
