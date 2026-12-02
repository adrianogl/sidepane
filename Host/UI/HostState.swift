import Observation

@Observable
final class HostState {
    var status: HostStatus = .off
}
