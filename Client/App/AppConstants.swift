import SidePaneKit

enum AppConstants {
    static let autoConnectArgument = "autoConnect"
    static let autoAcceptPairingArgument = "autoAcceptPairing"
    static let showTelemetryHUDArgument = "showTelemetryHUD"
    static let mockHostListArgument = "mockHostList"
    static let mockHostCountArgument = "mockHostCount"
    static let keyboardPreviewArgument = "keyboardPreview"
    static let performancePreviewArgument = "performancePreview"
    static let mediaPreviewArgument = "mediaPreview"
    static let swapsCommandAndOptionKey = "swapsCommandAndOption"
    static let audioEnabledKey = "audioEnabled"
    static let locksLandscapeKey = "locksLandscape"
    static let prefersMoreSpaceKey = "prefersMoreSpace"
    static let moreSpaceScale: UInt8 = 2
    static let moreSpaceMinimumNativeScale: UInt8 = 3
    static let phoneName = "iPhone"
    static let padName = "iPad"
    static let resizingNotice = "Ajustando a tela do Mac…"
    static let resizeRefusedNotice = "Não deu para mudar o tamanho da tela do Mac."
    static let rotationNoticeDelay: Duration = .seconds(1)
    static let rotatingNotice = "Girando a tela do Mac…"
    static let rotationRefusedNotice = "Não deu para girar a tela do Mac."
    static let eventLogFileName = "events.log"
    static let cursorMovingInputKinds: Set<InputEvent.Kind> = [
        .touchDown, .secondaryClick, .pencilDown, .pointerDown, .pointerSecondaryClick,
    ]
    static let debugHostName = "SidePane"
    static let autoConnectSeconds = 3.0
}
