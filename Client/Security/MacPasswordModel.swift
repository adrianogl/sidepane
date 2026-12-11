import Foundation
import SidePaneKit

@MainActor
final class MacPasswordModel: ObservableObject {
    @Published private(set) var hasPassword = false
    @Published var isEditing = false
    var onSend: (String) -> Void = { _ in }
    var onNotice: (String) -> Void = { _ in }
    private var fingerprint: String?
    private var isReading = false

    func setHost(fingerprint: String) {
        self.fingerprint = fingerprint
        isEditing = false
        hasPassword = MacPasswordStore.contains(fingerprint: fingerprint)
    }

    func save(_ password: String) {
        guard let fingerprint, !password.isEmpty else { return }
        guard password.count <= ControlConstants.maxSecretTextCharacters else {
            onNotice(MacPasswordConstants.tooLongNotice)
            return
        }
        if let failure = MacPasswordStore.save(password, fingerprint: fingerprint) {
            onNotice(Self.notice(for: failure))
            return
        }
        isEditing = false
        hasPassword = true
    }

    func forget() {
        guard let fingerprint else { return }
        MacPasswordStore.delete(fingerprint: fingerprint)
        hasPassword = false
    }

    func typeOnMac() {
        guard let fingerprint, !isReading else { return }
        isReading = true
        Task.detached { [weak self] in
            let result = MacPasswordStore.read(fingerprint: fingerprint, reason: MacPasswordConstants.authenticationReason)
            await self?.finishReading(result)
        }
    }

    func showResult(_ result: SecretTextResult) {
        switch result {
        case .typed: onNotice(MacPasswordConstants.typedNotice)
        case .noSecureField: onNotice(MacPasswordConstants.noSecureFieldNotice)
        case .unsupportedCharacter: onNotice(MacPasswordConstants.unsupportedCharacterNotice)
        }
    }

    private func finishReading(_ result: Result<String, MacPasswordFailure>) {
        isReading = false
        switch result {
        case let .success(password):
            guard password.count <= ControlConstants.maxSecretTextCharacters else {
                onNotice(MacPasswordConstants.tooLongNotice)
                return
            }
            onSend(password)
        case .failure(.canceled):
            break
        case let .failure(failure):
            if failure == .missing {
                hasPassword = false
            }
            onNotice(Self.notice(for: failure))
        }
    }

    private static func notice(for failure: MacPasswordFailure) -> String {
        switch failure {
        case .canceled, .authenticationFailed: MacPasswordConstants.authenticationFailedNotice
        case .missing: MacPasswordConstants.missingNotice
        case .biometryUnavailable: MacPasswordConstants.biometryUnavailableNotice
        }
    }
}
