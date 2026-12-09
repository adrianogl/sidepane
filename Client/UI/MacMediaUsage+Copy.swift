import SidePaneKit

extension MacMediaUsage {
    func micLines(deviceName: String) -> [MediaUsageLine] {
        var lines: [MediaUsageLine] = []
        if !micApps.isEmpty {
            lines.append(MediaUsageLine(tone: .active, text: "Em uso \(Self.list(micApps, article: "pelo"))"))
        }
        for group in otherMicGroups {
            let subject = Self.list(group.apps, article: "o")
            let verb = group.apps.count > 1 ? "estão" : "está"
            lines.append(MediaUsageLine(tone: .warning, text: "\(subject.prefix(1).uppercased())\(subject.dropFirst()) \(verb) usando o \(group.device), não o do \(deviceName)."))
        }
        if lines.isEmpty {
            lines.append(MediaUsageLine(tone: .idle, text: "Nenhum app do Mac está usando"))
        }
        return lines
    }

    var offersMicAsDefault: Bool {
        !otherMicApps.isEmpty && !isBlackHoleDefaultInput
    }

    var micSwitchNote: String? {
        let apps = otherMicAppNames
        guard !apps.isEmpty else { return nil }
        guard !isBlackHoleDefaultInput else {
            return "\(Self.list(apps, article: "No")), escolha \(MediaUIConstants.blackHoleName)."
        }
        let isPlural = apps.count > 1
        return "Isso muda o microfone padrão do Mac. Se \(Self.list(apps, article: "o")) \(isPlural ? "tiverem" : "tiver") outro escolhido, troque \(isPlural ? "neles" : "nele") para \(MediaUIConstants.blackHoleName)."
    }

    private static func list(_ apps: [String], article: String) -> String {
        NameList.joined(apps.enumerated().map { index, app in "\(index == 0 ? article : article.lowercased()) \(app)" }, conjunction: "e")
    }
}
