import AppKit
import Testing
@testable import Turm

@MainActor
struct GlyphFitTests {
    private let size: CGFloat = 13

    private func lines(_ text: String, wide: Range<Int>? = nil, columns: Int, fit: Bool) -> Int {
        let font = NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        let cell = ("M" as NSString).size(withAttributes: [.font: font]).width
        let string = NSMutableAttributedString(string: text, attributes: [.font: font])
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byCharWrapping
        string.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: string.length))
        if let wide {
            for index in wide { string.addAttribute(.cellSpan, value: 2, range: NSRange(location: index, length: 1)) }
        }
        if fit { GlyphFit.apply(to: string, cellWidth: cell) }
        let storage = NSTextStorage(attributedString: string)
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: CGFloat(columns) * cell, height: 10_000_000))
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        layout.ensureLayout(for: container)
        var count = 0
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, _, _ in count += 1 }
        return count
    }

    @Test func aLineOfFallbackGlyphsFillsExactlyTheColumnsItWasSizedFor() {
        let columns = 60
        let samples = [
            "\u{23FA} " + String(repeating: "a", count: columns - 2),
            "\u{23BF}  " + String(repeating: "b", count: columns - 3),
            "\u{273B} \u{2762} \u{2605} " + String(repeating: "c", count: columns - 6),
            String(repeating: "\u{23FA}", count: columns),
            String(repeating: "\u{280B}", count: columns),
        ]
        for sample in samples {
            #expect(lines(sample, columns: columns, fit: true) == 1)
        }
    }

    @Test func wideGlyphsTakeTwoCells() {
        let columns = 60
        let text = String(repeating: "\u{2728}", count: columns / 2)
        #expect(lines(text, wide: 0..<(columns / 2), columns: columns, fit: true) == 1)
    }

    @Test func plainTextIsLeftAlone() {
        let string = NSMutableAttributedString(string: "plain ascii \u{2502} box \u{2500}\u{2500}", attributes: [.font: NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)])
        let before = string.copy() as! NSAttributedString
        GlyphFit.apply(to: string, cellWidth: ("M" as NSString).size(withAttributes: [.font: NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)]).width)
        #expect(string.isEqual(to: before))
    }
}
