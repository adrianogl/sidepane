import Network

extension NWParameters {
    static func udp(followingControlPath path: NWPath?, serviceClass: NWParameters.ServiceClass) -> NWParameters {
        let parameters = NWParameters.udp
        parameters.serviceClass = serviceClass
        guard let path else { return parameters }
        if case let .hostPort(localHost, _) = path.localEndpoint {
            parameters.requiredLocalEndpoint = .hostPort(host: localHost, port: .any)
        }
        if let interface = path.availableInterfaces.first {
            parameters.requiredInterface = interface
        }
        return parameters
    }
}
