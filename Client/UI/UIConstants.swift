import CoreGraphics

enum UIConstants {
    static let pairingCodeFontSize: CGFloat = 76
    static let pairingSpacing: CGFloat = 28
    static let pairingMaxWidth: CGFloat = 520
    static let reconnectingOverlayOpacity = 0.6
    static let reconnectingSpacing: CGFloat = 16
    static let reconnectingNoticeOpacity = 0.8
    static let hudFontSize: CGFloat = 12
    static let hudLineSpacing: CGFloat = 2
    static let hudPadding: CGFloat = 8
    static let hudMargin: CGFloat = 12
    static let hudCornerRadius: CGFloat = 8
    static let hudBackgroundOpacity = 0.55
    static let hudNameWidth = 10
    static let hudValueWidth = 10
    static let hudTogglePointerCount = 3
    static let hudHoldPointerCount = 2
    static let hudHoldDuration: Double = 0.7
    static let hudHoldAllowableMovement: CGFloat = 8
    static let cameraButtonMargin: CGFloat = 16
    static let streamButtonSpacing: CGFloat = 12
    static let cameraNoticePadding: CGFloat = 12
    static let cameraNoticeMargin: CGFloat = 24
    static let cameraNoticeMaxWidth: CGFloat = 520
    static let cameraNoticeCornerRadius: CGFloat = 12
    static let chipHeight: CGFloat = 28
    static let chipHorizontalPadding: CGFloat = 10
    static let chipIconSpacing: CGFloat = 5
    static let chipSpacing: CGFloat = 6
    static let chipTintOpacity = 0.14
    static let hostCardWideSpacing: CGFloat = 28
    static let tailscaleMarkAsset = "TailscaleMark"
    static let chipAssetIconSize: CGFloat = 12
    static let hostArtworkWideWidth: CGFloat = 300
    static let hostArtworkWideHeight: CGFloat = 220
    static let contentMaxWidth: CGFloat = 920
    static let emptyStateDelay: Duration = .seconds(8)
    static let hostCardSpacing: CGFloat = 14
    static let hostCardTitleSpacing: CGFloat = 2
    static let hostCardActionSpacing: CGFloat = 10
    static let hostCardPadding: CGFloat = 20
    static let hostCardCornerRadius: CGFloat = 18
    static let hostCardMinWidth: CGFloat = 300
    static let hostArtworkHeight: CGFloat = 150
    static let hostArtworkScale: CGFloat = 1.15
    static let hostArtworkCornerRadius: CGFloat = 12
    static let hostArtworkSymbolSize: CGFloat = 72
    static let hostButtonHeight: CGFloat = 44
    static let hostButtonLabelHeight: CGFloat = 32
    static let hostButtonCornerRadius: CGFloat = 12
    static let autoConnectFillOpacity = 0.28
    static let autoConnectCancelDragDistance: CGFloat = 10
    static let unavailableOpacity = 0.45
    static let hostListSpacing: CGFloat = 20
    static let hostListSectionSpacing: CGFloat = 28
    static let hostListHorizontalPadding: CGFloat = 48
    static let hostListVerticalPadding: CGFloat = 32
    static let hostListCompactHorizontalPadding: CGFloat = 24
    static let hostListCompactVerticalPadding: CGFloat = 16
    static let hostArtworkCompactWideWidth: CGFloat = 200
    static let hostArtworkCompactWideHeight: CGFloat = 150
    static let settingsRowHeight: CGFloat = 52
    static let settingsCornerRadius: CGFloat = 12
    static let logoSize: CGFloat = 44
    static let logoCornerRadius: CGFloat = 10
    static let defaultMacSymbol = "desktopcomputer"
    static let macSymbols: [(prefix: String, symbol: String)] = [
        ("Mac mini", "macmini"),
        ("MacBook", "laptopcomputer"),
        ("iMac", "desktopcomputer"),
        ("Mac Studio", "macstudio"),
        ("Mac Pro", "macpro.gen3")
    ]
}
