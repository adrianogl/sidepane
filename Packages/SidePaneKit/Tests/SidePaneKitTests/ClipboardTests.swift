import Foundation
import Testing
@testable import SidePaneKit

@Suite struct ClipboardItemTests {
    @Test func kindsUseWireValuesAndLimits() {
        #expect(ClipboardKind.text.rawValue == 1)
        #expect(ClipboardKind.png.rawValue == 2)
        #expect(ClipboardKind.jpeg.rawValue == 3)
        #expect(ClipboardKind.text.maxByteCount == 4_194_304)
        #expect(ClipboardKind.png.maxByteCount == 16_777_216)
        #expect(ClipboardKind.jpeg.maxByteCount == 16_777_216)
    }

    @Test func constantsMatchSpec() {
        #expect(ClipboardConstants.chunkByteCount == 32_768)
        #expect(ClipboardConstants.localChunkInterval == .milliseconds(10))
        #expect(ClipboardConstants.tailscaleChunkInterval == .milliseconds(40))
        #expect(ClipboardConstants.jpegFallbackQuality == 0.85)
    }

    @Test func digestIsStableForSameBytes() {
        let bytes = Data("olá".utf8)
        #expect(ClipboardItem(kind: .text, data: bytes).digest == ClipboardItem(kind: .text, data: bytes).digest)
        #expect(ClipboardItem(kind: .text, data: bytes).digest.count == 32)
    }

    @Test func digestChangesWithKind() {
        let bytes = Data(repeating: 7, count: 64)
        #expect(ClipboardItem(kind: .text, data: bytes).digest != ClipboardItem(kind: .png, data: bytes).digest)
    }

    @Test func digestChangesWithBytes() {
        #expect(ClipboardItem(kind: .png, data: Data([1])).digest != ClipboardItem(kind: .png, data: Data([2])).digest)
    }
}

@Suite struct ClipboardTransferTests {
    private func messages(of item: ClipboardItem, transferID: UInt32) -> [ControlMessage] {
        var transfer = ClipboardTransfer(item: item, transferID: transferID)
        var messages: [ControlMessage] = []
        while let message = transfer.next() {
            messages.append(message)
        }
        return messages
    }

    @Test func largestImageSplitsIntoContiguousChunks() {
        let data = Data((0..<ClipboardConstants.maxImageByteCount).map { UInt8(truncatingIfNeeded: $0 &* 31) })
        let item = ClipboardItem(kind: .png, data: data)
        let messages = messages(of: item, transferID: 5)
        #expect(messages.count == 513)
        #expect(messages.first == .clipboardOffer(transferID: 5, kind: .png, totalLength: UInt32(data.count)))
        var joined = Data()
        for message in messages.dropFirst() {
            guard case let .clipboardChunk(transferID, offset, chunk) = message else {
                Issue.record("expected chunk, got \(message)")
                return
            }
            #expect(transferID == 5)
            #expect(Int(offset) == joined.count)
            #expect(chunk.count == ClipboardConstants.chunkByteCount)
            joined.append(chunk)
        }
        #expect(joined == data)
    }

    @Test func singleByteItemIsOfferAndOneChunk() {
        let item = ClipboardItem(kind: .text, data: Data([0x41]))
        #expect(messages(of: item, transferID: 1) == [
            .clipboardOffer(transferID: 1, kind: .text, totalLength: 1),
            .clipboardChunk(transferID: 1, offset: 0, data: Data([0x41])),
        ])
    }

    @Test func lastChunkCarriesRemainder() {
        let item = ClipboardItem(kind: .jpeg, data: Data(repeating: 3, count: ClipboardConstants.chunkByteCount + 10))
        let messages = messages(of: item, transferID: 2)
        #expect(messages.count == 3)
        #expect(messages.last == .clipboardChunk(transferID: 2, offset: UInt32(ClipboardConstants.chunkByteCount), data: Data(repeating: 3, count: 10)))
    }

    @Test func slicedItemDataStartsAtZero() {
        let backing = Data([9, 9, 1, 2, 3])
        let item = ClipboardItem(kind: .png, data: backing.dropFirst(2))
        #expect(messages(of: item, transferID: 1).last == .clipboardChunk(transferID: 1, offset: 0, data: Data([1, 2, 3])))
    }
}

@Suite struct ClipboardAssemblerTests {
    private func feed(_ item: ClipboardItem, transferID: UInt32, into assembler: inout ClipboardAssembler) -> [ClipboardAssemblyResult] {
        var transfer = ClipboardTransfer(item: item, transferID: transferID)
        var results: [ClipboardAssemblyResult] = []
        while let message = transfer.next() {
            switch message {
            case let .clipboardOffer(transferID, kind, totalLength):
                assembler.offer(transferID: transferID, kind: kind, totalLength: totalLength)
            case let .clipboardChunk(transferID, offset, data):
                results.append(assembler.chunk(transferID: transferID, offset: offset, data: data))
            default:
                Issue.record("unexpected \(message)")
            }
        }
        return results
    }

    @Test func completesItemFromTransfer() {
        let item = ClipboardItem(kind: .png, data: Data(repeating: 0x5A, count: ClipboardConstants.chunkByteCount * 3 + 1))
        var assembler = ClipboardAssembler()
        let results = feed(item, transferID: 1, into: &assembler)
        #expect(results.dropLast().allSatisfy { $0 == .pending })
        #expect(results.last == .complete(item))
    }

    @Test func completesTextItem() {
        let item = ClipboardItem(kind: .text, data: Data("área de transferência".utf8))
        var assembler = ClipboardAssembler()
        #expect(feed(item, transferID: 9, into: &assembler) == [.complete(item)])
    }

    @Test func newOfferDiscardsIncompleteItem() {
        var assembler = ClipboardAssembler()
        assembler.offer(transferID: 1, kind: .png, totalLength: 10)
        #expect(assembler.chunk(transferID: 1, offset: 0, data: Data(repeating: 1, count: 4)) == .pending)
        assembler.offer(transferID: 2, kind: .text, totalLength: 2)
        #expect(assembler.chunk(transferID: 1, offset: 4, data: Data(repeating: 1, count: 6)) == .ignored)
        #expect(assembler.chunk(transferID: 2, offset: 0, data: Data("ok".utf8)) == .complete(ClipboardItem(kind: .text, data: Data("ok".utf8))))
    }

    @Test func chunkWithoutOfferIsIgnored() {
        var assembler = ClipboardAssembler()
        #expect(assembler.chunk(transferID: 1, offset: 0, data: Data([1])) == .ignored)
    }

    @Test func chunkAfterCompletionIsIgnored() {
        var assembler = ClipboardAssembler()
        assembler.offer(transferID: 1, kind: .png, totalLength: 1)
        #expect(assembler.chunk(transferID: 1, offset: 0, data: Data([1])) == .complete(ClipboardItem(kind: .png, data: Data([1]))))
        #expect(assembler.chunk(transferID: 1, offset: 1, data: Data([2])) == .ignored)
    }

    @Test func outOfOrderOffsetIsDiscarded() {
        var assembler = ClipboardAssembler()
        assembler.offer(transferID: 1, kind: .png, totalLength: 10)
        #expect(assembler.chunk(transferID: 1, offset: 4, data: Data(repeating: 1, count: 4)) == .discarded)
        #expect(assembler.chunk(transferID: 1, offset: 0, data: Data(repeating: 1, count: 4)) == .ignored)
    }

    @Test func bytesBeyondTotalLengthAreDiscarded() {
        var assembler = ClipboardAssembler()
        assembler.offer(transferID: 1, kind: .jpeg, totalLength: 3)
        #expect(assembler.chunk(transferID: 1, offset: 0, data: Data(repeating: 1, count: 2)) == .pending)
        #expect(assembler.chunk(transferID: 1, offset: 2, data: Data(repeating: 1, count: 2)) == .discarded)
    }

    @Test func invalidUTF8TextIsDiscarded() {
        var assembler = ClipboardAssembler()
        assembler.offer(transferID: 1, kind: .text, totalLength: 2)
        #expect(assembler.chunk(transferID: 1, offset: 0, data: Data([0xC3, 0x28])) == .discarded)
    }

    @Test func invalidUTF8IsAcceptedForImages() {
        var assembler = ClipboardAssembler()
        assembler.offer(transferID: 1, kind: .png, totalLength: 2)
        #expect(assembler.chunk(transferID: 1, offset: 0, data: Data([0xC3, 0x28])) == .complete(ClipboardItem(kind: .png, data: Data([0xC3, 0x28]))))
    }

    @Test func resetDropsIncompleteItem() {
        var assembler = ClipboardAssembler()
        assembler.offer(transferID: 1, kind: .png, totalLength: 2)
        assembler.reset()
        #expect(assembler.chunk(transferID: 1, offset: 0, data: Data([1, 2])) == .ignored)
    }
}

@Suite struct ClipboardEchoGuardTests {
    private let first = ClipboardItem(kind: .text, data: Data("primeiro".utf8)).digest
    private let second = ClipboardItem(kind: .text, data: Data("segundo".utf8)).digest

    @Test func newContentIsSent() {
        let guardState = ClipboardEchoGuard()
        #expect(guardState.shouldSend(changeCount: 1, digest: first))
    }

    @Test func appliedChangeCountIsNotSentBack() {
        var guardState = ClipboardEchoGuard()
        guardState.markApplied(changeCount: 4, digest: first)
        #expect(guardState.handledChangeCount == 4)
        #expect(guardState.syncedDigest == first)
        #expect(!guardState.shouldSend(changeCount: 4, digest: second))
    }

    @Test func syncedDigestIsNotSentAgain() {
        var guardState = ClipboardEchoGuard()
        guardState.markSent(changeCount: 2, digest: first)
        #expect(guardState.handledChangeCount == 2)
        #expect(guardState.syncedDigest == first)
        #expect(!guardState.shouldSend(changeCount: 3, digest: first))
        #expect(guardState.shouldSend(changeCount: 3, digest: second))
    }

    @Test func universalClipboardEchoIsNotSent() {
        var guardState = ClipboardEchoGuard()
        guardState.markSent(changeCount: 10, digest: first)
        #expect(!guardState.shouldSend(changeCount: 11, digest: first))
    }

    @Test func markHandledKeepsDigest() {
        var guardState = ClipboardEchoGuard(handledChangeCount: 1)
        #expect(guardState.isHandled(changeCount: 1))
        guardState.markApplied(changeCount: 2, digest: first)
        guardState.markHandled(changeCount: 3)
        #expect(guardState.handledChangeCount == 3)
        #expect(guardState.syncedDigest == first)
        #expect(!guardState.shouldSend(changeCount: 3, digest: second))
        #expect(guardState.shouldSend(changeCount: 4, digest: second))
    }
}
