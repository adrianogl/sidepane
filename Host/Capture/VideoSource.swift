import CoreVideo

protocol VideoSource: AnyObject, Sendable {
    var pixelWidth: Int { get }
    var pixelHeight: Int { get }
    func start(onFrame: @escaping @Sendable (CVPixelBuffer, UInt64) -> Void) async throws
    func stop() async
    func setFrameRate(_ frameRate: Int32) async
}
