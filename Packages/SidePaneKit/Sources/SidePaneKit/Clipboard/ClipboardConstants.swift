public enum ClipboardConstants {
    public static let chunkByteCount = 32 * 1024
    public static let maxTextByteCount = 4 * 1024 * 1024
    public static let maxImageByteCount = 16 * 1024 * 1024
    public static let localChunkInterval: Duration = .milliseconds(10)
    public static let tailscaleChunkInterval: Duration = .milliseconds(40)
    public static let jpegFallbackQuality = 0.85
}
