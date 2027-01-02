import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif
import Testing
@testable import OASData

@Suite struct WordExportTests {
    private let report = ReportContent(title: "Speed & \"noise\"", parts: [
        .heading("Result <1>"), .paragraph("p < 0.001"), .table(headers: ["Name", "Value"], rows: [["a", "1.5"], ["b", "−2"], ["c"]]),
        .image(Data([1, 2, 3]), width: 400, height: 300, description: "A plot"), .note("End"),
    ])

    /// Files are stored without compression, so their text can be found in the archive.
    private func text() -> String { String(decoding: WordExport.document(report, pageWidth: 595.28, pageHeight: 841.89), as: UTF8.self) }

    @Test func holdsEveryPart() {
        let text = text()
        for part in ["[Content_Types].xml", "_rels/.rels", "word/document.xml", "word/styles.xml", "word/_rels/document.xml.rels", "word/media/plot1.png"] { #expect(text.contains(part)) }
        #expect(text.contains("Speed &amp; &quot;noise&quot;") && text.contains("Result &lt;1&gt;") && text.contains("p &lt; 0.001"))
        // The missing cell of the last row is there, but empty.
        #expect(text.components(separatedBy: "<w:tc>").count - 1 == 8)
    }

    @Test func documentIsWellFormed() throws {
        let text = text(), start = try #require(text.range(of: "<w:document")), end = try #require(text.range(of: "</w:document>"))
        let parser = XMLParser(data: Data(text[start.lowerBound..<end.upperBound].utf8))
        #expect(parser.parse())
    }

    @Test func titleStaysWithItsPlot() {
        let image = ReportContent.Part.image(Data([1]), width: 400, height: 300, description: "A plot")
        let parts: [ReportContent.Part] = [.paragraph("Free"), .paragraph("Title"), image]
        let text = String(decoding: WordExport.document(ReportContent(title: "", parts: parts), pageWidth: 595.28, pageHeight: 841.89), as: UTF8.self)
        #expect(text.contains("<w:p><w:pPr><w:keepNext/></w:pPr><w:r><w:t xml:space=\"preserve\">Title</w:t>"))
        #expect(text.contains("<w:p><w:r><w:t xml:space=\"preserve\">Free</w:t>"))
    }

    @Test func columnsFitThePage() {
        let widths = WordExport.columnWidths(["Name", "p"], [[String(repeating: "x", count: 500), "0.1"]], total: 100)
        #expect(abs(widths.reduce(0, +) - 100) < 1e-9 && widths[1] > 5)
        #expect(WordExport.numberColumns(["a", "b", "c"], [["x", "-1", ""], ["1", "< 0.001", ""]]) == [false, true, false])
    }
}
