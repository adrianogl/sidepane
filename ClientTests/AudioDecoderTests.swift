import Testing
@testable import SidePane

@Test func opusDecoderIsAvailable() throws {
    _ = try AudioDecoder()
}
