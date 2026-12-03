import Foundation
import Testing
@testable import SidePane

private func makeDefaults() -> UserDefaults {
    let name = "SidePaneTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

private func makeHost(_ fingerprint: String = TestConstants.fingerprint) -> SavedHost {
    SavedHost(name: "Mac", publicKey: Data([1]), fingerprint: fingerprint, pairingKey: Data([2]))
}

private func encoded(_ address: HostAddress) -> Data {
    try! JSONEncoder().encode(address)
}

@Test func lanAddressGoesToLastAddressKey() {
    let store = HostStore(defaults: makeDefaults())
    store.setLastAddress(TestConstants.lanAddress, for: TestConstants.fingerprint)
    #expect(store.lastAddress(for: TestConstants.fingerprint) == TestConstants.lanAddress)
    #expect(store.tailscaleAddress(for: TestConstants.fingerprint) == nil)
}

@Test func tailscaleAddressGoesToSeparateKey() {
    let store = HostStore(defaults: makeDefaults())
    store.setLastAddress(TestConstants.tailscaleAddress, for: TestConstants.fingerprint)
    #expect(store.tailscaleAddress(for: TestConstants.fingerprint) == TestConstants.tailscaleAddress)
    #expect(store.lastAddress(for: TestConstants.fingerprint) == nil)
}

@Test func bothAddressesCoexist() {
    let store = HostStore(defaults: makeDefaults())
    store.setLastAddress(TestConstants.lanAddress, for: TestConstants.fingerprint)
    store.setLastAddress(TestConstants.tailscaleAddress, for: TestConstants.fingerprint)
    #expect(store.lastAddress(for: TestConstants.fingerprint) == TestConstants.lanAddress)
    #expect(store.tailscaleAddress(for: TestConstants.fingerprint) == TestConstants.tailscaleAddress)
}

@Test func hostAtAddressMatchesLanAndTailscale() {
    let store = HostStore(defaults: makeDefaults())
    let host = makeHost()
    store.save(host, address: TestConstants.lanAddress)
    store.setLastAddress(TestConstants.tailscaleAddress, for: host.fingerprint)
    defer { store.remove(fingerprint: host.fingerprint) }
    #expect(store.host(at: TestConstants.lanAddress)?.fingerprint == host.fingerprint)
    #expect(store.host(at: TestConstants.tailscaleAddress)?.fingerprint == host.fingerprint)
    #expect(store.host(at: HostAddress(host: "10.0.0.1", port: 7000)) == nil)
}

@Test func initMigratesTailscaleAddressStoredAsLastAddress() {
    let defaults = makeDefaults()
    let seed = HostStore(defaults: makeDefaults())
    let host = makeHost("fp-migrate-\(UUID().uuidString)")
    seed.save(host, address: nil)
    defer { seed.remove(fingerprint: host.fingerprint) }
    defaults.set(encoded(TestConstants.tailscaleAddress), forKey: NetworkConstants.lastAddressKeyPrefix + host.fingerprint)

    let store = HostStore(defaults: defaults)

    #expect(store.tailscaleAddress(for: host.fingerprint) == TestConstants.tailscaleAddress)
    #expect(store.lastAddress(for: host.fingerprint) == nil)
}

@Test func initKeepsLanLastAddress() {
    let defaults = makeDefaults()
    let seed = HostStore(defaults: makeDefaults())
    let host = makeHost("fp-keep-\(UUID().uuidString)")
    seed.save(host, address: nil)
    defer { seed.remove(fingerprint: host.fingerprint) }
    defaults.set(encoded(TestConstants.lanAddress), forKey: NetworkConstants.lastAddressKeyPrefix + host.fingerprint)

    let store = HostStore(defaults: defaults)

    #expect(store.lastAddress(for: host.fingerprint) == TestConstants.lanAddress)
    #expect(store.tailscaleAddress(for: host.fingerprint) == nil)
}

@Test func removeClearsBothAddressesAndHost() {
    let store = HostStore(defaults: makeDefaults())
    let host = makeHost("fp-remove-\(UUID().uuidString)")
    store.save(host, address: TestConstants.lanAddress)
    store.setLastAddress(TestConstants.tailscaleAddress, for: host.fingerprint)

    store.remove(fingerprint: host.fingerprint)

    #expect(store.lastAddress(for: host.fingerprint) == nil)
    #expect(store.tailscaleAddress(for: host.fingerprint) == nil)
    #expect(store.host(withFingerprint: host.fingerprint) == nil)
}
