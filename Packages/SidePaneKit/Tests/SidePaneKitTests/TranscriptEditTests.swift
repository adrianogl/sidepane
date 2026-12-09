import Testing
@testable import SidePaneKit

struct TranscriptEditTests {
    @Test func appendsWhenTranscriptGrows() {
        #expect(TranscriptEdit(from: "olá", to: "olá mundo") == TranscriptEdit(deleteCount: 0, insertion: " mundo"))
    }

    @Test func rewritesOnlyTheChangedTail() {
        #expect(TranscriptEdit(from: "mas sa", to: "mas a casa") == TranscriptEdit(deleteCount: 2, insertion: "a casa"))
    }

    @Test func deletesWhenTranscriptShrinks() {
        #expect(TranscriptEdit(from: "teste.", to: "teste") == TranscriptEdit(deleteCount: 1, insertion: ""))
    }

    @Test func countsGraphemesNotScalars() {
        #expect(TranscriptEdit(from: "café", to: "cafe") == TranscriptEdit(deleteCount: 1, insertion: "e"))
    }

    @Test func shorterUnrelatedTranscriptStartsNewSegment() {
        #expect(TranscriptEdit.startsNewSegment(from: "primeira frase inteira", to: "nova"))
    }

    @Test func revisionOfSameTextIsNotNewSegment() {
        #expect(!TranscriptEdit.startsNewSegment(from: "mas sa", to: "mas a casa"))
        #expect(!TranscriptEdit.startsNewSegment(from: "teste.", to: "teste"))
        #expect(!TranscriptEdit.startsNewSegment(from: "", to: "olá"))
    }

    @Test func identicalTranscriptIsEmpty() {
        #expect(TranscriptEdit(from: "igual", to: "igual").isEmpty)
    }
}
