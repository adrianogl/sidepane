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
        case let .hello(protocolVersion, deviceID, deviceName, clientNonce, videoPort, display, isAutomatic, role, video):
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
            writer.write(video)
        case let .helloAck(hostNonce, hostFingerprint, displayWidth, displayHeight, video):
            writer.write(ControlMessageType.helloAck.rawValue)
            writer.write(hostNonce)
            writer.write(hostFingerprint)
            writer.write(displayWidth)
            writer.write(displayHeight)
            writer.write(video)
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
        case let .displayChange(sequence, display, video):
            writer.write(ControlMessageType.displayChange.rawValue)
            writer.write(sequence)
            writer.write(display.pixelWidth)
            writer.write(display.pixelHeight)
            writer.write(display.scale)
            writer.write(video)
        case let .displayChanged(sequence, displayWidth, displayHeight, video):
            writer.write(ControlMessageType.displayChanged.rawValue)
            writer.write(sequence)
            writer.write(displayWidth)
            writer.write(displayHeight)
            writer.write(video)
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
        case let .hostAppearance(isDark):
            writer.write(ControlMessageType.hostAppearance.rawValue)
            writer.write(isDark)
        case let .hostStats(stats):
            writer.write(ControlMessageType.hostStats.rawValue)
            writer.write(stats.framesPerSecond)
            writer.write(stats.targetFrameRate)
            writer.write(stats.targetBitRate)
            writer.write(stats.encodeP50Micros)
            writer.write(stats.encodeP95Micros)
            writer.write(stats.encoderSkipsPerSecond)
            writer.write(stats.retransmitPercent)
            writer.write(stats.sendDropsPerSecond)
            writer.write(stats.macCPUPercent)
            writer.write(stats.memoryUsedBytes)
            writer.write(stats.memoryTotalBytes)
            writer.write(stats.memoryPressure.rawValue)
        case let .hostSettings(settings):
            writer.write(ControlMessageType.hostSettings.rawValue)
            writer.write(settings.silencesDisplays)
            writer.write(settings.sharesClipboard)
            writer.write(settings.quality.rawValue)
            writer.write(settings.isAirDropOn)
            writer.write(settings.isUniversalControlOn)
            writer.write(UInt8(settings.otherDeviceNames.count))
            for name in settings.otherDeviceNames {
                writer.write(name)
            }
        case let .changeHostSetting(change):
            writer.write(ControlMessageType.changeHostSetting.rawValue)
            switch change {
            case let .silencesDisplays(enabled):
                writer.write(HostSettingKind.silencesDisplays.rawValue)
                writer.write(enabled)
            case let .sharesClipboard(enabled):
                writer.write(HostSettingKind.sharesClipboard.rawValue)
                writer.write(enabled)
            case let .quality(mode):
                writer.write(HostSettingKind.quality.rawValue)
                writer.write(mode.rawValue)
            }
        case let .openMacSettings(pane):
            writer.write(ControlMessageType.openMacSettings.rawValue)
            writer.write(pane.rawValue)
        case .appUsageRequest:
            writer.write(ControlMessageType.appUsageRequest.rawValue)
        case let .appUsage(apps):
            writer.write(ControlMessageType.appUsage.rawValue)
            writer.write(UInt8(apps.count))
            for app in apps {
                writer.write(app.pid)
                writer.write(app.name)
                writer.write(app.cpuPercent)
                writer.write(app.memoryBytes)
            }
        case let .appIcon(pid, icon):
            writer.write(ControlMessageType.appIcon.rawValue)
            writer.write(pid)
            writer.write(icon)
        case let .quitApp(pid):
            writer.write(ControlMessageType.quitApp.rawValue)
            writer.write(pid)
        case .forgetOtherDevices:
            writer.write(ControlMessageType.forgetOtherDevices.rawValue)
        case let .mediaUsage(usage):
            writer.write(ControlMessageType.mediaUsage.rawValue)
            writer.write(UInt8(usage.micApps.count))
            for app in usage.micApps {
                writer.write(app)
            }
            writer.write(UInt8(usage.otherMicApps.count))
            for entry in usage.otherMicApps {
                writer.write(entry.app)
                writer.write(entry.device)
            }
            writer.write(usage.isBlackHoleDefaultInput)
            writer.write(usage.defaultInputName)
            writer.write(UInt8(usage.outputApps.count))
            for app in usage.outputApps {
                writer.write(app)
            }
            writer.write(UInt8(usage.otherOutputApps.count))
            for entry in usage.otherOutputApps {
                writer.write(entry.app)
                writer.write(entry.device)
            }
        case .useMicAsMacDefault:
            writer.write(ControlMessageType.useMicAsMacDefault.rawValue)
        case let .secretText(text):
            writer.write(ControlMessageType.secretText.rawValue)
            writer.write(text)
        case let .secretTextResult(result):
            writer.write(ControlMessageType.secretTextResult.rawValue)
            writer.write(result.rawValue)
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
                role: decodeSessionRole(from: &reader),
                video: decodeVideoSize(from: &reader)
            )
        case .helloAck:
            return try .helloAck(
                hostNonce: reader.readData(),
                hostFingerprint: reader.readString(),
                displayWidth: reader.read(),
                displayHeight: reader.read(),
                video: decodeVideoSize(from: &reader)
            )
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
            return try .displayChange(sequence: reader.read(), display: decodeClientDisplay(from: &reader), video: decodeVideoSize(from: &reader))
        case .displayChanged:
            return try .displayChanged(sequence: reader.read(), displayWidth: reader.read(), displayHeight: reader.read(), video: decodeVideoSize(from: &reader))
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
        case .hostAppearance:
            return try .hostAppearance(isDark: reader.readBool())
        case .hostStats:
            let framesPerSecond = try reader.readFloat()
            let targetFrameRate: UInt8 = try reader.read()
            let targetBitRate: UInt32 = try reader.read()
            let encodeP50Micros: UInt32 = try reader.read()
            let encodeP95Micros: UInt32 = try reader.read()
            let encoderSkipsPerSecond = try reader.readFloat()
            let retransmitPercent = try reader.readFloat()
            let sendDropsPerSecond = try reader.readFloat()
            let macCPUPercent = try reader.readFloat()
            let memoryUsedBytes: UInt64 = try reader.read()
            let memoryTotalBytes: UInt64 = try reader.read()
            let rawPressure: UInt8 = try reader.read()
            guard let memoryPressure = MacMemoryPressure(rawValue: rawPressure) else { throw ControlMessageError.unknownMemoryPressure(rawPressure) }
            return .hostStats(HostStreamStats(
                framesPerSecond: framesPerSecond,
                targetFrameRate: targetFrameRate,
                targetBitRate: targetBitRate,
                encodeP50Micros: encodeP50Micros,
                encodeP95Micros: encodeP95Micros,
                encoderSkipsPerSecond: encoderSkipsPerSecond,
                retransmitPercent: retransmitPercent,
                sendDropsPerSecond: sendDropsPerSecond,
                macCPUPercent: macCPUPercent,
                memoryUsedBytes: memoryUsedBytes,
                memoryTotalBytes: memoryTotalBytes,
                memoryPressure: memoryPressure
            ))
        case .hostSettings:
            return try .hostSettings(decodeHostSettings(from: &reader))
        case .changeHostSetting:
            return try .changeHostSetting(decodeHostSettingChange(from: &reader))
        case .openMacSettings:
            let rawPane: UInt8 = try reader.read()
            guard let pane = MacSettingsPane(rawValue: rawPane) else { throw ControlMessageError.unknownMacSettingsPane(rawPane) }
            return .openMacSettings(pane)
        case .appUsageRequest:
            return .appUsageRequest
        case .appUsage:
            return try .appUsage(decodeAppUsage(from: &reader))
        case .appIcon:
            let pid: Int32 = try reader.read()
            let icon = try reader.readData()
            guard icon.count <= ControlConstants.maxAppIconByteCount else { throw ControlMessageError.appIconTooLarge(icon.count) }
            return .appIcon(pid: pid, icon: icon)
        case .quitApp:
            return try .quitApp(pid: reader.read())
        case .forgetOtherDevices:
            return .forgetOtherDevices
        case .mediaUsage:
            return try .mediaUsage(decodeMediaUsage(from: &reader))
        case .useMicAsMacDefault:
            return .useMicAsMacDefault
        case .secretText:
            let text = try reader.readString()
            guard (1...ControlConstants.maxSecretTextCharacters).contains(text.count) else { throw ControlMessageError.invalidSecretTextLength(text.count) }
            return .secretText(text)
        case .secretTextResult:
            let rawResult: UInt8 = try reader.read()
            guard let result = SecretTextResult(rawValue: rawResult) else { throw ControlMessageError.unknownSecretTextResult(rawResult) }
            return .secretTextResult(result)
        }
    }

    private static func decodeQualityMode(from reader: inout ControlMessageReader) throws -> VideoQualityMode {
        let rawMode: UInt8 = try reader.read()
        guard let mode = VideoQualityMode(rawValue: rawMode) else { throw ControlMessageError.unknownQualityMode(rawMode) }
        return mode
    }

    private static func decodeHostSettings(from reader: inout ControlMessageReader) throws -> HostSettings {
        let silencesDisplays = try reader.readBool()
        let sharesClipboard = try reader.readBool()
        let quality = try decodeQualityMode(from: &reader)
        let isAirDropOn = try reader.readBool()
        let isUniversalControlOn = try reader.readBool()
        let count: UInt8 = try reader.read()
        guard Int(count) <= ControlConstants.maxOtherDeviceNames else { throw ControlMessageError.tooManyDeviceNames(Int(count)) }
        let names = try (0..<count).map { _ in try reader.readString() }
        return HostSettings(
            silencesDisplays: silencesDisplays,
            sharesClipboard: sharesClipboard,
            quality: quality,
            isAirDropOn: isAirDropOn,
            isUniversalControlOn: isUniversalControlOn,
            otherDeviceNames: names
        )
    }

    private static func decodeHostSettingChange(from reader: inout ControlMessageReader) throws -> HostSettingChange {
        let rawKind: UInt8 = try reader.read()
        guard let kind = HostSettingKind(rawValue: rawKind) else { throw ControlMessageError.unknownHostSettingKind(rawKind) }
        switch kind {
        case .silencesDisplays:
            return try .silencesDisplays(reader.readBool())
        case .sharesClipboard:
            return try .sharesClipboard(reader.readBool())
        case .quality:
            return try .quality(decodeQualityMode(from: &reader))
        }
    }

    private static func decodeAppUsage(from reader: inout ControlMessageReader) throws -> [AppUsage] {
        let count: UInt8 = try reader.read()
        guard Int(count) <= ControlConstants.maxAppUsageCount else { throw ControlMessageError.tooManyApps(Int(count)) }
        return try (0..<count).map { _ in
            let pid: Int32 = try reader.read()
            let name = try reader.readString()
            let cpuPercent = try reader.readFloat()
            let memoryBytes: UInt64 = try reader.read()
            return AppUsage(pid: pid, name: name, cpuPercent: cpuPercent, memoryBytes: memoryBytes)
        }
    }

    private static func decodeMediaUsage(from reader: inout ControlMessageReader) throws -> MacMediaUsage {
        let micApps = try readMediaNames(from: &reader)
        let otherMicApps = try readDeviceApps(from: &reader)
        let isBlackHoleDefaultInput = try reader.readBool()
        let defaultInputName = try readMediaName(from: &reader)
        return try MacMediaUsage(
            micApps: micApps,
            otherMicApps: otherMicApps,
            isBlackHoleDefaultInput: isBlackHoleDefaultInput,
            defaultInputName: defaultInputName,
            outputApps: readMediaNames(from: &reader),
            otherOutputApps: readDeviceApps(from: &reader)
        )
    }

    private static func readMediaNames(from reader: inout ControlMessageReader) throws -> [String] {
        let count: UInt8 = try reader.read()
        guard Int(count) <= ControlConstants.maxMediaAppCount else { throw ControlMessageError.tooManyMediaApps(Int(count)) }
        return try (0..<count).map { _ in try readMediaName(from: &reader) }
    }

    private static func readDeviceApps(from reader: inout ControlMessageReader) throws -> [DeviceApp] {
        let count: UInt8 = try reader.read()
        guard Int(count) <= ControlConstants.maxMediaAppCount else { throw ControlMessageError.tooManyMediaApps(Int(count)) }
        return try (0..<count).map { _ in
            try DeviceApp(app: readMediaName(from: &reader), device: readMediaName(from: &reader))
        }
    }

    private static func readMediaName(from reader: inout ControlMessageReader) throws -> String {
        let name = try reader.readString()
        let byteCount = name.utf8.count
        guard byteCount <= ControlConstants.maxMediaNameByteCount else { throw ControlMessageError.mediaNameTooLong(byteCount) }
        return name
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

    private static func decodeVideoSize(from reader: inout ControlMessageReader) throws -> VideoSize {
        try VideoSize(width: reader.read(), height: reader.read())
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
