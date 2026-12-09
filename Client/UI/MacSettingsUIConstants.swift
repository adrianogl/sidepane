import CoreGraphics

enum MacSettingsUIConstants {
    static let sectionTitle = "Mac"
    static let listLocale = "pt_BR"
    static let bitsPerMegabit = 1_000_000.0
    static let subtitledRowHeight: CGFloat = 60
    static let rowTitleSpacing: CGFloat = 2
    static let qualitySpacing: CGFloat = 8
    static let qualityVerticalPadding: CGFloat = 12
    static let confirmSpacing: CGFloat = 10
    static let confirmVerticalPadding: CGFloat = 12
    static let tipButtonSpacing: CGFloat = 8
    static let tipButtonTopPadding: CGFloat = 6
    static let appsPollInterval = Duration.seconds(2)
    static let appIconSize: CGFloat = 32
    static let appIconCornerRadius: CGFloat = 7
    static let appRowSpacing: CGFloat = 12
    static let appBarHeight: CGFloat = 4
    static let appBarMinFraction = 0.04
    static let appSheetSpacing: CGFloat = 12
    static let appSheetPadding: CGFloat = 20
    static let appSheetTitleSize: CGFloat = 20
    static let appsRowTitle = "Apps no Mac"
    static let searchFieldHeight: CGFloat = 34
    static let appsDetail = "Todos os apps abertos no Mac, com a CPU do último segundo e a memória ocupada. Fechar pede para salvar quando o app tem documento aberto."
}
