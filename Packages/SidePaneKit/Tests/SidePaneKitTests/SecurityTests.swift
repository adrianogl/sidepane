import CryptoKit
import Foundation
import Testing
@testable import SidePaneKit

private struct PairedSides {
    let host = Pairing.makePrivateKey()
    let client = Pairing.makePrivateKey()
    let hostPairNonce = Pairing.makeNonce()
    let clientPairNonce = Pairing.makeNonce()

    func code(pairingKey: SymmetricKey, hostPairNonce: Data? = nil, clientPairNonce: Data? = nil) throws -> String {
        try PairingCode.make(
            hostPublic: host.publicKey,
            clientPublic: client.publicKey,
            hostPairNonce: hostPairNonce ?? self.hostPairNonce,
            clientPairNonce: clientPairNonce ?? self.clientPairNonce,
            pairingKey: pairingKey
        )
    }

    func hostKey() throws -> SymmetricKey {
        try PairingSecret.derive(
            localPrivate: host,
            peerPublic: client.publicKey,
            hostPublic: host.publicKey,
            clientPublic: client.publicKey
        )
    }

    func clientKey() throws -> SymmetricKey {
        try PairingSecret.derive(
            localPrivate: client,
            peerPublic: host.publicKey,
            hostPublic: host.publicKey,
            clientPublic: client.publicKey
        )
    }
}

private func rawBytes(_ key: SymmetricKey) -> Data {
    key.withUnsafeBytes { Data($0) }
}

private func makeCipherPair(strict: Bool = false) -> (SessionCipher, SessionOpener) {
    let key = SymmetricKey(size: .bits256)
    return (SessionCipher(key: key), SessionOpener(key: key, requiresIncreasingCounter: strict))
}

@Suite struct PairingTests {
    @Test func bothSidesDeriveSameKeyAndCode() throws {
        let sides = PairedSides()
        let hostKey = try sides.hostKey()
        let clientKey = try sides.clientKey()
        #expect(rawBytes(hostKey) == rawBytes(clientKey))
        #expect(rawBytes(hostKey).count == 32)

        let hostCode = try sides.code(pairingKey: hostKey)
        let clientCode = try sides.code(pairingKey: clientKey)
        #expect(hostCode == clientCode)
        #expect(hostCode.count == 6)
        #expect(hostCode.allSatisfy { $0.isNumber })
    }

    @Test func differentPeerKeyGivesDifferentCode() throws {
        let sides = PairedSides()
        let attacker = Pairing.makePrivateKey()
        let hostKey = try sides.hostKey()
        let attackerKey = try PairingSecret.derive(
            localPrivate: sides.host,
            peerPublic: attacker.publicKey,
            hostPublic: sides.host.publicKey,
            clientPublic: attacker.publicKey
        )
        #expect(rawBytes(hostKey) != rawBytes(attackerKey))

        let genuine = try sides.code(pairingKey: hostKey)
        let tampered = try PairingCode.make(
            hostPublic: sides.host.publicKey,
            clientPublic: attacker.publicKey,
            hostPairNonce: sides.hostPairNonce,
            clientPairNonce: sides.clientPairNonce,
            pairingKey: attackerKey
        )
        #expect(genuine != tampered)
    }

    @Test func codeChangesWhenAnyPairNonceChanges() throws {
        let sides = PairedSides()
        let key = try sides.hostKey()
        let genuine = try sides.code(pairingKey: key)
        #expect(try sides.code(pairingKey: key, hostPairNonce: Pairing.makeNonce()) != genuine)
        #expect(try sides.code(pairingKey: key, clientPairNonce: Pairing.makeNonce()) != genuine)
        var flipped = sides.clientPairNonce
        flipped[0] ^= 0x01
        #expect(try sides.code(pairingKey: key, clientPairNonce: flipped) != genuine)
    }

    @Test func codeRejectsWrongPairNonceLength() throws {
        let sides = PairedSides()
        let key = try sides.hostKey()
        #expect(throws: SecurityError.invalidNonceLength) { try sides.code(pairingKey: key, hostPairNonce: Data(count: 31)) }
    }

    @Test func fullCommitRevealFlowAgreesOnBothSides() throws {
        let sides = PairedSides()
        let commitment = PairingCommitment.make(clientPublic: sides.client.publicKey, clientPairNonce: sides.clientPairNonce)
        let request = ControlMessage.pairRequest(deviceID: UUID(), deviceName: "iPad", publicKey: sides.client.publicKey.rawRepresentation, commitment: commitment)
        guard case let .pairRequest(_, _, clientKeyData, receivedCommitment) = try ControlMessage(decoding: request.encoded()) else {
            Issue.record("expected pairRequest")
            return
        }
        let response = ControlMessage.pairResponse(hostName: "Mac", publicKey: sides.host.publicKey.rawRepresentation, hostPairNonce: sides.hostPairNonce)
        guard case let .pairResponse(_, hostKeyData, receivedHostNonce) = try ControlMessage(decoding: response.encoded()) else {
            Issue.record("expected pairResponse")
            return
        }
        let reveal = ControlMessage.pairReveal(clientPairNonce: sides.clientPairNonce)
        guard case let .pairReveal(revealedNonce) = try ControlMessage(decoding: reveal.encoded()) else {
            Issue.record("expected pairReveal")
            return
        }

        let clientPublicAtHost = try Pairing.publicKey(from: clientKeyData)
        try PairingCommitment.verify(receivedCommitment, clientPublic: clientPublicAtHost, clientPairNonce: revealedNonce)
        let hostPublicAtClient = try Pairing.publicKey(from: hostKeyData)

        let hostKey = try PairingSecret.derive(localPrivate: sides.host, peerPublic: clientPublicAtHost, hostPublic: sides.host.publicKey, clientPublic: clientPublicAtHost)
        let clientKey = try PairingSecret.derive(localPrivate: sides.client, peerPublic: hostPublicAtClient, hostPublic: hostPublicAtClient, clientPublic: sides.client.publicKey)
        let hostCode = try PairingCode.make(hostPublic: sides.host.publicKey, clientPublic: clientPublicAtHost, hostPairNonce: sides.hostPairNonce, clientPairNonce: revealedNonce, pairingKey: hostKey)
        let clientCode = try PairingCode.make(hostPublic: hostPublicAtClient, clientPublic: sides.client.publicKey, hostPairNonce: receivedHostNonce, clientPairNonce: sides.clientPairNonce, pairingKey: clientKey)
        #expect(hostCode == clientCode)
    }

    @Test func codeIsZeroPaddedSixDigits() throws {
        let host = Pairing.makePrivateKey().publicKey
        let client = Pairing.makePrivateKey().publicKey
        for _ in 0..<200 {
            let code = try PairingCode.make(
                hostPublic: host,
                clientPublic: client,
                hostPairNonce: Pairing.makeNonce(),
                clientPairNonce: Pairing.makeNonce(),
                pairingKey: SymmetricKey(size: .bits256)
            )
            #expect(code.count == 6)
            #expect(code.allSatisfy { $0.isNumber })
        }
    }

    @Test func commitmentVerifiesRevealedNonce() throws {
        let sides = PairedSides()
        let commitment = PairingCommitment.make(clientPublic: sides.client.publicKey, clientPairNonce: sides.clientPairNonce)
        #expect(commitment.count == 32)
        #expect(PairingCommitment.matches(commitment, clientPublic: sides.client.publicKey, clientPairNonce: sides.clientPairNonce))
        try PairingCommitment.verify(commitment, clientPublic: sides.client.publicKey, clientPairNonce: sides.clientPairNonce)
    }

    @Test func commitmentFailsWithWrongNonceOrKey() {
        let sides = PairedSides()
        let commitment = PairingCommitment.make(clientPublic: sides.client.publicKey, clientPairNonce: sides.clientPairNonce)
        let other = Pairing.makePrivateKey().publicKey
        #expect(!PairingCommitment.matches(commitment, clientPublic: sides.client.publicKey, clientPairNonce: Pairing.makeNonce()))
        #expect(!PairingCommitment.matches(commitment, clientPublic: other, clientPairNonce: sides.clientPairNonce))
        #expect(!PairingCommitment.matches(commitment.prefix(31), clientPublic: sides.client.publicKey, clientPairNonce: sides.clientPairNonce))
        #expect(!PairingCommitment.matches(commitment, clientPublic: sides.client.publicKey, clientPairNonce: sides.clientPairNonce.prefix(16)))
        #expect(throws: SecurityError.commitmentMismatch) {
            try PairingCommitment.verify(commitment, clientPublic: other, clientPairNonce: sides.clientPairNonce)
        }
    }

    @Test func publicKeyParsingRejectsWrongLength() {
        #expect(throws: SecurityError.invalidPublicKey) {
            try Pairing.publicKey(from: Data(repeating: 1, count: 31))
        }
    }

    @Test func publicKeyRoundTrips() throws {
        let key = Pairing.makePrivateKey().publicKey
        let parsed = try Pairing.publicKey(from: key.rawRepresentation)
        #expect(parsed.rawRepresentation == key.rawRepresentation)
    }
}

@Suite struct SessionKeysTests {
    @Test func keysDifferPerDirectionAndChannel() throws {
        let keys = try SessionKeys.derive(pairingKey: SymmetricKey(size: .bits256), hostNonce: SessionKeys.makeNonce(), clientNonce: SessionKeys.makeNonce())
        let all = [keys.hostToClient, keys.clientToHost, keys.videoHostToClient, keys.videoClientToHost, keys.audioHostToClient, keys.audioClientToHost].map(rawBytes)
        #expect(Set(all).count == 6)
    }

    @Test func keysDifferPerNonce() throws {
        let pairingKey = SymmetricKey(size: .bits256)
        let clientNonce = SessionKeys.makeNonce()
        let first = try SessionKeys.derive(pairingKey: pairingKey, hostNonce: SessionKeys.makeNonce(), clientNonce: clientNonce)
        let second = try SessionKeys.derive(pairingKey: pairingKey, hostNonce: SessionKeys.makeNonce(), clientNonce: clientNonce)
        #expect(rawBytes(first.hostToClient) != rawBytes(second.hostToClient))
        #expect(rawBytes(first.clientToHost) != rawBytes(second.clientToHost))
    }

    @Test func bothSidesDeriveSameSessionKeys() throws {
        let pairingKey = SymmetricKey(size: .bits256)
        let hostNonce = SessionKeys.makeNonce()
        let clientNonce = SessionKeys.makeNonce()
        let host = try SessionKeys.derive(pairingKey: pairingKey, hostNonce: hostNonce, clientNonce: clientNonce)
        let client = try SessionKeys.derive(pairingKey: pairingKey, hostNonce: hostNonce, clientNonce: clientNonce)
        #expect(rawBytes(host.hostToClient) == rawBytes(client.hostToClient))
        #expect(rawBytes(host.clientToHost) == rawBytes(client.clientToHost))
        #expect(rawBytes(host.videoHostToClient) == rawBytes(client.videoHostToClient))
        #expect(rawBytes(host.videoClientToHost) == rawBytes(client.videoClientToHost))
        #expect(rawBytes(host.audioHostToClient) == rawBytes(client.audioHostToClient))
        #expect(rawBytes(host.audioClientToHost) == rawBytes(client.audioClientToHost))
    }

    @Test func micKeyCarriesVoiceFromClientToHost() throws {
        let pairingKey = SymmetricKey(size: .bits256)
        let hostNonce = SessionKeys.makeNonce()
        let clientNonce = SessionKeys.makeNonce()
        let client = try SessionKeys.derive(pairingKey: pairingKey, hostNonce: hostNonce, clientNonce: clientNonce)
        let host = try SessionKeys.derive(pairingKey: pairingKey, hostNonce: hostNonce, clientNonce: clientNonce)
        #expect(SecurityConstants.clientToHostAudioLabel == Data("audio-c2h".utf8))
        var sealer = AudioDatagramSealer(cipher: SessionCipher(key: client.audioClientToHost))
        let packet = AudioPacket(sequence: 3, captureTimestamp: 99, payload: Data(repeating: 5, count: 60))
        let datagram = try #require(try sealer.datagram(for: packet))
        var opener = AudioDatagramOpener(opener: SessionOpener(key: host.audioClientToHost))
        #expect(try opener.open(datagram) == packet)
        var wrongOpener = AudioDatagramOpener(opener: SessionOpener(key: host.audioHostToClient))
        #expect(throws: (any Error).self) { try wrongOpener.open(datagram) }
    }

    @Test func audioKeyCarriesSoundFromHostToClient() throws {
        let pairingKey = SymmetricKey(size: .bits256)
        let hostNonce = SessionKeys.makeNonce()
        let clientNonce = SessionKeys.makeNonce()
        let host = try SessionKeys.derive(pairingKey: pairingKey, hostNonce: hostNonce, clientNonce: clientNonce)
        let client = try SessionKeys.derive(pairingKey: pairingKey, hostNonce: hostNonce, clientNonce: clientNonce)
        var sealer = AudioDatagramSealer(cipher: SessionCipher(key: host.audioHostToClient))
        let packet = AudioPacket(sequence: 7, captureTimestamp: 42, payload: Data(repeating: 3, count: 160))
        let datagram = try #require(try sealer.datagram(for: packet))
        var opener = AudioDatagramOpener(opener: SessionOpener(key: client.audioHostToClient))
        #expect(try opener.open(datagram) == packet)
        var wrongOpener = AudioDatagramOpener(opener: SessionOpener(key: client.videoHostToClient))
        #expect(throws: (any Error).self) { try wrongOpener.open(datagram) }
    }

    @Test func cameraKeyCarriesVideoBothWays() throws {
        let pairingKey = SymmetricKey(size: .bits256)
        let hostNonce = SessionKeys.makeNonce()
        let clientNonce = SessionKeys.makeNonce()
        let client = try SessionKeys.derive(pairingKey: pairingKey, hostNonce: hostNonce, clientNonce: clientNonce)
        let host = try SessionKeys.derive(pairingKey: pairingKey, hostNonce: hostNonce, clientNonce: clientNonce)
        var sealer = VideoDatagramSealer(cipher: SessionCipher(key: client.videoClientToHost))
        let frame = EncodedFrame(frameID: 0, captureTimestamp: 42, isKeyframe: true, data: Data(repeating: 7, count: 3000))
        let datagrams = try sealer.datagrams(for: frame)
        var opener = VideoDatagramOpener(opener: SessionOpener(key: host.videoClientToHost))
        let now = ContinuousClock.now
        let events = try datagrams.flatMap { try opener.ingest($0, now: now) }
        #expect(events == [.frame(frame)])
        var wrongOpener = VideoDatagramOpener(opener: SessionOpener(key: host.videoHostToClient))
        #expect(throws: (any Error).self) { try wrongOpener.ingest(datagrams[0], now: now) }
    }

    @Test func cameraRestartKeepsCounterAndRejectsReplay() throws {
        let key = SymmetricKey(size: .bits256)
        var sealer = VideoDatagramSealer(cipher: SessionCipher(key: key))
        let first = EncodedFrame(frameID: 0, captureTimestamp: 1, isKeyframe: true, data: Data(repeating: 1, count: 100))
        let firstDatagrams = try sealer.datagrams(for: first)
        var opener = VideoDatagramOpener(opener: SessionOpener(key: key))
        let now = ContinuousClock.now
        _ = try firstDatagrams.flatMap { try opener.ingest($0, now: now) }
        var restartedSealer = VideoDatagramSealer(cipher: sealer.cipher)
        let second = EncodedFrame(frameID: 0, captureTimestamp: 2, isKeyframe: true, data: Data(repeating: 2, count: 100))
        let secondDatagrams = try restartedSealer.datagrams(for: second)
        #expect(secondDatagrams.first?.prefix(8) != firstDatagrams.first?.prefix(8))
        var restartedOpener = VideoDatagramOpener(opener: opener.sessionOpener)
        #expect(throws: SecurityError.replayedCounter) { try restartedOpener.ingest(firstDatagrams[0], now: now) }
        let events = try secondDatagrams.flatMap { try restartedOpener.ingest($0, now: now) }
        #expect(events == [.frame(second)])
    }

    @Test func rejectsWrongNonceLength() {
        #expect(throws: SecurityError.invalidNonceLength) {
            try SessionKeys.derive(pairingKey: SymmetricKey(size: .bits256), hostNonce: Data(count: 16), clientNonce: SessionKeys.makeNonce())
        }
    }

    @Test func nonceIsRandomAndSized() {
        let first = SessionKeys.makeNonce()
        #expect(first.count == 32)
        #expect(first != SessionKeys.makeNonce())
    }
}

@Suite struct SessionCipherTests {
    @Test func sealOpenRoundTrip() throws {
        var (cipher, opener) = makeCipherPair()
        let message = Data("hello ipad".utf8)
        let sealed = try cipher.seal(message)
        #expect(sealed.count == message.count + SessionCipher.overhead)
        #expect(SessionCipher.overhead == 24)
        #expect(try opener.open(sealed) == message)
        #expect(try opener.open(cipher.seal(Data())) == Data())
    }

    @Test func counterIsBigEndianPrefix() throws {
        var (cipher, _) = makeCipherPair()
        _ = try cipher.seal(Data([1]))
        let second = try cipher.seal(Data([2]))
        #expect(Array(second.prefix(8)) == [0, 0, 0, 0, 0, 0, 0, 1])
    }

    @Test func tamperedByteIsRejected() throws {
        let key = SymmetricKey(size: .bits256)
        var cipher = SessionCipher(key: key)
        let sealed = try cipher.seal(Data("payload".utf8))
        for index in sealed.indices {
            var opener = SessionOpener(key: key)
            var tampered = sealed
            tampered[index] ^= 0x01
            #expect(throws: SecurityError.self) { try opener.open(tampered) }
        }
    }

    @Test func wrongKeyIsRejected() throws {
        var (cipher, _) = makeCipherPair()
        var stranger = SessionOpener(key: SymmetricKey(size: .bits256))
        let sealed = try cipher.seal(Data("secret".utf8))
        #expect(throws: SecurityError.authenticationFailed) { try stranger.open(sealed) }
    }

    @Test func tooShortIsRejected() {
        var (_, opener) = makeCipherPair()
        #expect(throws: SecurityError.sealedDataTooShort) { try opener.open(Data(count: 23)) }
    }

    @Test func replayIsRejected() throws {
        var (cipher, opener) = makeCipherPair()
        let sealed = try cipher.seal(Data("click".utf8))
        _ = try opener.open(sealed)
        #expect(throws: SecurityError.replayedCounter) { try opener.open(sealed) }
    }

    @Test func outOfOrderWithinWindowIsAccepted() throws {
        var (cipher, opener) = makeCipherPair()
        let packets = try (0..<70).map { try cipher.seal(Data([UInt8($0)])) }
        #expect(try opener.open(packets[69]) == Data([69]))
        #expect(try opener.open(packets[10]) == Data([10]))
        #expect(try opener.open(packets[6]) == Data([6]))
        #expect(try opener.open(packets[68]) == Data([68]))
        #expect(throws: SecurityError.replayedCounter) { try opener.open(packets[10]) }
    }

    @Test func olderThanWindowIsRejected() throws {
        var (cipher, opener) = makeCipherPair()
        let packets = try (0..<70).map { try cipher.seal(Data([UInt8($0)])) }
        _ = try opener.open(packets[69])
        #expect(throws: SecurityError.replayedCounter) { try opener.open(packets[5]) }
        #expect(throws: SecurityError.replayedCounter) { try opener.open(packets[0]) }
    }

    @Test func tamperedPacketDoesNotAdvanceWindow() throws {
        var (cipher, opener) = makeCipherPair()
        let packets = try (0..<2).map { try cipher.seal(Data([UInt8($0)])) }
        var forged = packets[1]
        forged[forged.count - 1] ^= 0xFF
        #expect(throws: SecurityError.authenticationFailed) { try opener.open(forged) }
        #expect(try opener.open(packets[1]) == Data([1]))
        #expect(try opener.open(packets[0]) == Data([0]))
    }

    @Test func strictModeAcceptsSequence() throws {
        var (cipher, opener) = makeCipherPair(strict: true)
        for value in 0..<5 {
            #expect(try opener.open(cipher.seal(Data([UInt8(value)]))) == Data([UInt8(value)]))
        }
    }

    @Test func strictModeRejectsOutOfOrderAndGaps() throws {
        var (cipher, opener) = makeCipherPair(strict: true)
        let packets = try (0..<3).map { try cipher.seal(Data([UInt8($0)])) }
        #expect(throws: SecurityError.replayedCounter) { try opener.open(packets[1]) }
        _ = try opener.open(packets[0])
        #expect(throws: SecurityError.replayedCounter) { try opener.open(packets[0]) }
        #expect(throws: SecurityError.replayedCounter) { try opener.open(packets[2]) }
        _ = try opener.open(packets[1])
        _ = try opener.open(packets[2])
    }
}
