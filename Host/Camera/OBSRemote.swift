import Foundation

enum OBSRemote {
    static func prepareVirtualCamera(settings: OBSWebSocketSettings, justLaunched: Bool) async {
        let deadline = Date().addingTimeInterval(OBSConstants.controlTimeout)
        var lastError: Error?
        while Date() < deadline, !Task.isCancelled {
            do {
                let client = try OBSWebSocketClient(port: settings.port)
                defer { client.close() }
                try await withTaskCancellationHandler {
                    try await client.identify(password: settings.password)
                    try await configure(client, justLaunched: justLaunched)
                } onCancel: {
                    client.close()
                }
                return
            } catch {
                if Task.isCancelled { return }
                lastError = error
                try? await Task.sleep(for: OBSConstants.controlRetryInterval)
            }
        }
        if Task.isCancelled { return }
        NSLog("SidePane: could not control OBS: %@", String(describing: lastError))
    }

    static func stopVirtualCamera(settings: OBSWebSocketSettings) async {
        guard let client = try? OBSWebSocketClient(port: settings.port) else { return }
        defer { client.close() }
        do {
            try await withTaskCancellationHandler {
                try await client.identify(password: settings.password)
                if try await isVirtualCameraActive(client) {
                    try require(await client.request("StopVirtualCam"), "StopVirtualCam")
                }
            } onCancel: {
                client.close()
            }
        } catch {
            NSLog("SidePane: could not stop OBS virtual camera: %@", String(describing: error))
        }
    }

    private static func configure(_ client: OBSWebSocketClient, justLaunched: Bool) async throws {
        guard try await useSidePaneCollection(client, mayCreate: justLaunched) else {
            NSLog("SidePane: OBS is on another scene collection, leaving it as is")
            return
        }
        try Task.checkCancellation()
        try await ensureScene(client)
        try Task.checkCancellation()
        try await ensureCapture(client)
        try Task.checkCancellation()
        if try await isVirtualCameraActive(client) {
            NSLog("SidePane: OBS virtual camera already on, reading %@", CameraConstants.localStreamURL)
            return
        }
        if justLaunched {
            try await Task.sleep(for: OBSConstants.virtualCameraWarmUp)
        }
        try Task.checkCancellation()
        try require(await client.request("StartVirtualCam"), "StartVirtualCam")
        try await Task.sleep(for: OBSConstants.virtualCameraCheckDelay)
        guard try await isVirtualCameraActive(client) else { throw OBSWebSocketError.virtualCameraInactive }
        NSLog("SidePane: OBS virtual camera on, reading %@", CameraConstants.localStreamURL)
    }

    private static func useSidePaneCollection(_ client: OBSWebSocketClient, mayCreate: Bool) async throws -> Bool {
        let list = try await client.request("GetSceneCollectionList")
        try require(list, "GetSceneCollectionList")
        if list.data["currentSceneCollectionName"] as? String == OBSConstants.collectionName { return true }
        guard mayCreate else { return false }
        let collections = list.data["sceneCollections"] as? [String] ?? []
        let switchRequest = collections.contains(OBSConstants.collectionName) ? "SetCurrentSceneCollection" : "CreateSceneCollection"
        try require(await client.request(switchRequest, data: ["sceneCollectionName": OBSConstants.collectionName]), switchRequest)
        try await Task.sleep(for: OBSConstants.collectionSwitchDelay)
        throw OBSWebSocketError.collectionSwitched
    }

    private static func ensureScene(_ client: OBSWebSocketClient) async throws {
        let scenes = try await client.request("GetSceneList")
        try require(scenes, "GetSceneList")
        let names = (scenes.data["scenes"] as? [[String: Any]] ?? []).compactMap { $0["sceneName"] as? String }
        if !names.contains(OBSConstants.sceneName) {
            try require(await client.request("CreateScene", data: ["sceneName": OBSConstants.sceneName]), "CreateScene")
        }
        if scenes.data["currentProgramSceneName"] as? String != OBSConstants.sceneName {
            try require(await client.request("SetCurrentProgramScene", data: ["sceneName": OBSConstants.sceneName]), "SetCurrentProgramScene")
        }
    }

    private static func ensureCapture(_ client: OBSWebSocketClient) async throws {
        let inputs = try await client.request("GetInputList")
        try require(inputs, "GetInputList")
        let inputList = inputs.data["inputs"] as? [[String: Any]] ?? []
        var existing = inputList.first { $0["inputName"] as? String == OBSConstants.sourceName }
        if existing == nil, let legacy = inputList.first(where: { $0["inputName"] as? String == OBSConstants.legacySourceName }) {
            try require(await client.request("SetInputName", data: [
                "inputName": OBSConstants.legacySourceName,
                "newInputName": OBSConstants.sourceName
            ]), "SetInputName")
            existing = legacy
        }
        if let existing {
            if existing["inputKind"] as? String == OBSConstants.mediaInputKind {
                try require(await client.request("SetInputSettings", data: [
                    "inputName": OBSConstants.sourceName,
                    "inputSettings": OBSConstants.mediaInputSettings,
                    "overlay": true
                ]), "SetInputSettings")
                return
            }
            try require(await client.request("RemoveInput", data: ["inputName": OBSConstants.sourceName]), "RemoveInput")
            try Task.checkCancellation()
        }
        let created = try await client.request("CreateInput", data: [
            "sceneName": OBSConstants.sceneName,
            "inputName": OBSConstants.sourceName,
            "inputKind": OBSConstants.mediaInputKind,
            "inputSettings": OBSConstants.mediaInputSettings,
            "sceneItemEnabled": true
        ])
        try require(created, "CreateInput")
        guard let itemID = created.data["sceneItemId"] as? Int else { throw OBSWebSocketError.unexpectedMessage }
        let video = try await client.request("GetVideoSettings")
        try require(video, "GetVideoSettings")
        try require(await client.request("SetSceneItemTransform", data: [
            "sceneName": OBSConstants.sceneName,
            "sceneItemId": itemID,
            "sceneItemTransform": [
                "positionX": 0,
                "positionY": 0,
                "alignment": OBSConstants.alignTopLeft,
                "boundsType": OBSConstants.boundsScaleInner,
                "boundsAlignment": OBSConstants.boundsAlignCenter,
                "boundsWidth": video.data["baseWidth"] as? Int ?? 0,
                "boundsHeight": video.data["baseHeight"] as? Int ?? 0
            ]
        ]), "SetSceneItemTransform")
    }

    private static func isVirtualCameraActive(_ client: OBSWebSocketClient) async throws -> Bool {
        let status = try await client.request("GetVirtualCamStatus")
        try require(status, "GetVirtualCamStatus")
        return status.data["outputActive"] as? Bool ?? false
    }

    private static func require(_ result: OBSRequestResult, _ request: String) throws {
        guard result.succeeded else { throw OBSWebSocketError.requestFailed(request, result.code) }
    }
}
