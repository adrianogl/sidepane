import Foundation

extension ControlMessage {
    public func encoded() -> Data {
        var writer = ControlMessageWriter()
        switch self {
        case let .pairRequest(deviceID, deviceName, publicKey, commitment):
            writer.write(ControlMessageType.pairRequest.rawValue)
            writer.write(deviceID)
            writer.write(deviceName)
            writer.write(publicKey)
            writer.write(commitment)
        case let .pairResponse(hostName, publicKey, hostPairNonce):
            writer.write(ControlMessageType.pairResponse.rawValue)
            writer.write(hostName)
            writer.write(publicKey)
            writer.write(hostPairNonce)
        case let .pairReveal(clientPairNonce):
            writer.write(ControlMessageType.pairReveal.rawValue)
            writer.write(clientPairNonce)
        case let .pairConfirm(accepted):
            writer.write(ControlMessageType.pairConfirm.rawValue)
            writer.write(accepted)
        case let .hello(protocolVersion, deviceID, deviceName, clientNonce, videoPort, display, isAutomatic, role):
            writer.write(ControlMessageType.hello.rawValue)
            writer.write(protocolVersion)
            writer.write(deviceID)
            writer.write(deviceName)
            writer.write(clientNonce)
            writer.write(videoPort)
            writer.write(display.pixelWidth)
            writer.write(display.pixelHeight)
            writer.write(display.scale)
            writer.write(isAutomatic)
            writer.write(role.rawValue)
        case let .helloAck(hostNonce, hostFingerprint, displayWidth, displayHeight):
            writer.write(ControlMessageType.helloAck.rawValue)
            writer.write(hostNonce)
            writer.write(hostFingerprint)
            writer.write(displayWidth)
            writer.write(displayHeight)
        case let .ping(clientTime):
            writer.write(ControlMessageType.ping.rawValue)
            writer.write(clientTime)
        case let .pong(clientTime, hostTime):
            writer.write(ControlMessageType.pong.rawValue)
            writer.write(clientTime)
            writer.write(hostTime)
        case .keyframeRequest:
            writer.write(ControlMessageType.keyframeRequest.rawValue)
        case let .input(event):
            writer.write(ControlMessageType.input.rawValue)
            writer.write(event.kind.rawValue)
            writer.write(event.x)
            writer.write(event.y)
            writer.write(event.deltaX)
            writer.write(event.deltaY)
            writer.write(event.timestamp)
            if event.kind.isPencil {
                writer.write(event.pencil.pressure)
                writer.write(event.pencil.tiltX)
                writer.write(event.pencil.tiltY)
                writer.write(event.pencil.rotation)
                writer.write(event.pencil.flags.rawValue)
            }
        case let .bye(reason, deviceName):
            writer.write(ControlMessageType.bye.rawValue)
            writer.write(reason.rawValue)
            if reason.carriesDeviceName {
                writer.write(deviceName)
            }
        case let .lossReport(received, lost):
            writer.write(ControlMessageType.lossReport.rawValue)
            writer.write(received)
            writer.write(lost)
        case let .key(usage, isDown):
            writer.write(ControlMessageType.key.rawValue)
            writer.write(usage)
            writer.write(isDown)
        case let .nack(frameID, fragments):
            writer.write(ControlMessageType.nack.rawValue)
            writer.write(frameID)
            writer.write(UInt16(fragments.count))
            for fragment in fragments {
                writer.write(fragment)
            }
        case let .hostDetails(modelName, tailscaleName, artwork):
            writer.write(ControlMessageType.hostDetails.rawValue)
            writer.write(modelName)
            writer.write(tailscaleName)
            writer.write(artwork)
        case let .cameraOn(videoPort):
            writer.write(ControlMessageType.cameraOn.rawValue)
            writer.write(videoPort)
        case .cameraOff:
            writer.write(ControlMessageType.cameraOff.rawValue)
        case let .cameraStatus(status):
            writer.write(ControlMessageType.cameraStatus.rawValue)
            writer.write(status.rawValue)
        case .cameraKeyframeRequest:
            writer.write(ControlMessageType.cameraKeyframeRequest.rawValue)
        case let .audioRequest(enabled):
            writer.write(ControlMessageType.audioRequest.rawValue)
            writer.write(enabled)
        case let .audioStatus(enabled, port):
            writer.write(ControlMessageType.audioStatus.rawValue)
            writer.write(enabled)
            writer.write(port)
        case .audioUnavailable:
            writer.write(ControlMessageType.audioUnavailable.rawValue)
        case let .clipboardOffer(transferID, kind, totalLength):
            writer.write(ControlMessageType.clipboardOffer.rawValue)
            writer.write(transferID)
            writer.write(kind.rawValue)
            writer.write(totalLength)
        case let .clipboardChunk(transferID, offset, data):
            writer.write(ControlMessageType.clipboardChunk.rawValue)
            writer.write(transferID)
            writer.write(offset)
            writer.write(data)
        case let .clipboardSync(enabled):
            writer.write(ControlMessageType.clipboardSync.rawValue)
            writer.write(enabled)
        case let .displayChange(sequence, display):
            writer.write(ControlMessageType.displayChange.rawValue)
            writer.write(sequence)
            writer.write(display.pixelWidth)
            writer.write(display.pixelHeight)
            writer.write(display.scale)
        case let .displayChanged(sequence, displayWidth, displayHeight):
            writer.write(ControlMessageType.displayChanged.rawValue)
            writer.write(sequence)
            writer.write(displayWidth)
            writer.write(displayHeight)
        case let .micOn(port):
            writer.write(ControlMessageType.micOn.rawValue)
            writer.write(port)
        case let .micOff(reason):
            writer.write(ControlMessageType.micOff.rawValue)
            writer.write(reason.rawValue)
        case let .micStatus(status):
            writer.write(ControlMessageType.micStatus.rawValue)
            writer.write(status.rawValue)
        case let .text(text):
            writer.write(ControlMessageType.text.rawValue)
            writer.write(text)
        case let .trackpadRequest(enabled):
            writer.write(ControlMessageType.trackpadRequest.rawValue)
            writer.write(enabled)
        case let .trackpadStatus(connected):
            writer.write(ControlMessageType.trackpadStatus.rawValue)
            writer.write(connected)
        }
        return writer.data
    }

    public init(decoding data: Data) throws {
        var reader = ControlMessageReader(data)
        let rawType: UInt8 = try reader.read()
        guard let type = ControlMessageType(rawValue: rawType) else { throw ControlMessageError.unknownType(rawType) }
        self = try Self.decodeBody(of: type, from: &reader)
        guard reader.isAtEnd else { throw ControlMessageError.trailingBytes }
    }

    private static func decodeBody(of type: ControlMessageType, from reader: inout ControlMessageReader) throws -> ControlMessage {
        switch type {
        case .pairRequest:
            return try .pairRequest(
                deviceID: reader.readUUID(),
                deviceName: reader.readString(),
                publicKey: reader.readData(),
                commitment: reader.readData()
            )
        case .pairResponse:
            return try .pairResponse(hostName: reader.readString(), publicKey: reader.readData(), hostPairNonce: reader.readData())
        case .pairReveal:
            return try .pairReveal(clientPairNonce: reader.readData())
        case .pairConfirm:
            return try .pairConfirm(accepted: reader.readBool())
        case .hello:
            return try .hello(
                protocolVersion: reader.read(),
                deviceID: reader.readUUID(),
                deviceName: reader.readString(),
                clientNonce: reader.readData(),
                videoPort: reader.read(),
                display: decodeClientDisplay(from: &reader),
                isAutomatic: reader.readBool(),
                role: decodeSessionRole(from: &reader)
            )
        case .helloAck:
            return try .helloAck(hostNonce: reader.readData(), hostFingerprint: reader.readString(), displayWidth: reader.read(), displayHeight: reader.read())
        case .ping:
            return try .ping(clientTime: reader.read())
        case .pong:
            return try .pong(clientTime: reader.read(), hostTime: reader.read())
        case .keyframeRequest:
            return .keyframeRequest
        case .input:
            return try .input(decodeInputEvent(from: &reader))
        case .bye:
            let rawReason: UInt8 = try reader.read()
            guard let reason = ByeReason(rawValue: rawReason) else { throw ControlMessageError.unknownByeReason(rawReason) }
            guard reason.carriesDeviceName else { return .bye(reason) }
            return try .bye(reason, deviceName: reader.readString())
        case .lossReport:
            return try .lossReport(received: reader.read(), lost: reader.read())
        case .key:
            return try .key(usage: reader.read(), isDown: reader.readBool())
        case .nack:
            let frameID: UInt32 = try reader.read()
            let count: UInt16 = try reader.read()
            guard Int(count) <= WireConstants.maxFragmentsPerFrame else { throw ControlMessageError.tooManyFragments(Int(count)) }
            let fragments: [UInt16] = try (0..<count).map { _ in try reader.read() }
            return .nack(frameID: frameID, fragments: fragments)
        case .hostDetails:
            return try .hostDetails(modelName: reader.readString(), tailscaleName: reader.readString(), artwork: reader.readData())
        case .cameraOn:
            return try .cameraOn(videoPort: reader.read())
        case .cameraOff:
            return .cameraOff
        case .cameraStatus:
            let rawStatus: UInt8 = try reader.read()
            guard let status = CameraStatus(rawValue: rawStatus) else { throw ControlMessageError.unknownCameraStatus(rawStatus) }
            return .cameraStatus(status)
        case .cameraKeyframeRequest:
            return .cameraKeyframeRequest
        case .audioRequest:
            return try .audioRequest(enabled: reader.readBool())
        case .audioStatus:
            return try .audioStatus(enabled: reader.readBool(), port: reader.read())
        case .audioUnavailable:
            return .audioUnavailable
        case .clipboardOffer:
            return try decodeClipboardOffer(from: &reader)
        case .clipboardChunk:
            let transferID: UInt32 = try reader.read()
            let offset: UInt32 = try reader.read()
            let data = try reader.readData()
            guard (1...ClipboardConstants.chunkByteCount).contains(data.count) else { throw ControlMessageError.invalidClipboardChunk(data.count) }
            return .clipboardChunk(transferID: transferID, offset: offset, data: data)
        case .clipboardSync:
            return try .clipboardSync(enabled: reader.readBool())
        case .displayChange:
            return try .displayChange(sequence: reader.read(), display: decodeClientDisplay(from: &reader))
        case .displayChanged:
            return try .displayChanged(sequence: reader.read(), displayWidth: reader.read(), displayHeight: reader.read())
        case .micOn:
            return try .micOn(port: reader.read())
        case .micOff:
            let rawReason: UInt8 = try reader.read()
            guard let reason = MicOffReason(rawValue: rawReason) else { throw ControlMessageError.unknownMicOffReason(rawReason) }
            return .micOff(reason: reason)
        case .micStatus:
            let rawStatus: UInt8 = try reader.read()
            guard let status = MicStatus(rawValue: rawStatus) else { throw ControlMessageError.unknownMicStatus(rawStatus) }
            return .micStatus(status)
        case .text:
            let text = try reader.readString()
            let byteCount = text.utf8.count
            guard (1...ControlConstants.maxTextByteCount).contains(byteCount) else { throw ControlMessageError.invalidTextLength(byteCount) }
            return .text(text)
        case .trackpadRequest:
            return try .trackpadRequest(enabled: reader.readBool())
        case .trackpadStatus:
            return try .trackpadStatus(connected: reader.readBool())
        }
    }

    private static func decodeClipboardOffer(from reader: inout ControlMessageReader) throws -> ControlMessage {
        let transferID: UInt32 = try reader.read()
        let rawKind: UInt8 = try reader.read()
        guard let kind = ClipboardKind(rawValue: rawKind) else { throw ControlMessageError.unknownClipboardKind(rawKind) }
        let totalLength: UInt32 = try reader.read()
        guard totalLength > 0, Int(totalLength) <= kind.maxByteCount else {
            throw ControlMessageError.invalidClipboardLength(kind: kind, length: totalLength)
        }
        return .clipboardOffer(transferID: transferID, kind: kind, totalLength: totalLength)
    }

    private static func decodeClientDisplay(from reader: inout ControlMessageReader) throws -> ClientDisplay {
        let display = try ClientDisplay(pixelWidth: reader.read(), pixelHeight: reader.read(), scale: reader.read())
        guard display.isValid else {
            throw ControlMessageError.invalidDisplay(width: display.pixelWidth, height: display.pixelHeight, scale: display.scale)
        }
        return display
    }

    private static func decodeSessionRole(from reader: inout ControlMessageReader) throws -> SessionRole {
        let rawRole: UInt8 = try reader.read()
        guard let role = SessionRole(rawValue: rawRole) else { throw ControlMessageError.unknownSessionRole(rawRole) }
        return role
    }

    private static func decodeInputEvent(from reader: inout ControlMessageReader) throws -> InputEvent {
        let rawKind: UInt8 = try reader.read()
        guard let kind = InputEvent.Kind(rawValue: rawKind) else { throw ControlMessageError.unknownInputKind(rawKind) }
        return try InputEvent(
            kind: kind,
            x: reader.readFloat(),
            y: reader.readFloat(),
            deltaX: reader.readFloat(),
            deltaY: reader.readFloat(),
            timestamp: reader.read(),
            pencil: kind.isPencil ? decodePencilState(from: &reader) : .idle
        )
    }

    private static func decodePencilState(from reader: inout ControlMessageReader) throws -> PencilState {
        let pressure: UInt16 = try reader.read()
        let tiltX: UInt16 = try reader.read()
        let tiltY: UInt16 = try reader.read()
        let rotation: UInt16 = try reader.read()
        let rawFlags: UInt8 = try reader.read()
        let flags = PencilFlags(rawValue: rawFlags)
        guard PencilFlags.known.isSuperset(of: flags) else { throw ControlMessageError.invalidPencilFlags(rawFlags) }
        return PencilState(
            pressure: pressure,
            tiltX: max(Int16(bitPattern: tiltX), -Int16.max),
            tiltY: max(Int16(bitPattern: tiltY), -Int16.max),
            rotation: rotation,
            flags: flags
        )
    }
}
