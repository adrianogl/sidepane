import SidePaneKit

extension MacMediaUsage {
    var playingSummary: String {
        playingApps.isEmpty ? "Nada" : NameList.joined(playingApps, conjunction: "e")
    }

    var micUsersSummary: String {
        micApps.isEmpty ? "Nenhum app" : NameList.joined(micApps, conjunction: "e")
    }

    var outputWarnings: [MediaWarning] {
        otherOutputGroups.map { group in
            let isPlural = group.apps.count > 1
            return MediaWarning(
                title: "\(Self.list(group.apps, article: "O")) também \(isPlural ? "tocam" : "toca") no Mac",
                text: "Saída: \(group.device). O SidePane não deixa essa saída muda. \(Self.list(group.apps, article: "No")), escolha a saída \"\(MediaUIConstants.systemOutputName)\"."
            )
        }
    }

    var micWarnings: [MediaWarning] {
        otherMicGroups.map { group in
            let isPlural = group.apps.count > 1
            let source = "Microfone em uso: \(group.device)."
            return MediaWarning(
                title: "\(Self.list(group.apps, article: "O")) \(isPlural ? "usam" : "usa") outro microfone",
                text: isBlackHoleDefaultInput ? "\(source) \(Self.list(group.apps, article: "No")), escolha \(MediaUIConstants.blackHoleName)." : source
            )
        }
    }

    var offersMicAsDefault: Bool {
        !otherMicApps.isEmpty && !isBlackHoleDefaultInput
    }

    private static func list(_ apps: [String], article: String) -> String {
        NameList.joined(apps.enumerated().map { index, app in "\(index == 0 ? article : article.lowercased()) \(app)" }, conjunction: "e")
    }
}
