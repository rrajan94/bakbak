import AppKit
import Testing
@testable import BakbakCore

/// Uses private pasteboards, never the real clipboard.
@MainActor struct ClipboardLoanTests {
    let board = NSPasteboard.withUniqueName()

    @Test func restoresSeveralItemsWithNonTextContent() {
        let custom = NSPasteboard.PasteboardType("com.example.custom")
        let png = Data([0x89, 0x50, 0x4E, 0x47, 0, 1, 2])
        let first = NSPasteboardItem(), second = NSPasteboardItem()
        first.setData(png, forType: .png)
        first.setString("caption", forType: .string)
        second.setData(Data([9, 8, 7]), forType: custom)
        board.clearContents()
        board.writeObjects([first, second])

        let loan = ClipboardLoan("dictated", on: board)
        #expect(board.string(forType: .string) == "dictated")
        #expect(board.data(forType: .png) == nil)
        loan.restore()

        let items = board.pasteboardItems ?? []
        #expect(items.count == 2)
        #expect(items.first?.data(forType: .png) == png)
        #expect(items.first?.string(forType: .string) == "caption")
        #expect(items.last?.data(forType: custom) == Data([9, 8, 7]))
    }

    @Test func leavesAnEmptyClipboardEmpty() {
        board.clearContents()
        ClipboardLoan("dictated", on: board).restore()
        #expect((board.pasteboardItems ?? []).isEmpty)
    }

    @Test func keepsSomethingCopiedDuringThePaste() {
        board.clearContents()
        board.setString("old", forType: .string)
        let loan = ClipboardLoan("dictated", on: board)
        board.clearContents()
        board.setString("newer", forType: .string)
        loan.restore()
        #expect(board.string(forType: .string) == "newer")
    }

    @Test func reportsOnlyTheFirstRead() {
        var reads = 0
        let loan = ClipboardLoan("dictated", on: board) { reads += 1 }
        #expect(reads == 0)
        _ = board.string(forType: .string)
        _ = board.string(forType: .string)
        #expect(reads == 1)
        loan.restore()
    }
}
