import SwiftUI
import UniformTypeIdentifiers

// MARK: - PPTX Export View
// OpenXML (.pptx) 形式でプレゼンをエクスポート
// ZIPファイル構造を手動で構築 (ZipFoundationなしの純Swift実装)

struct PPTXExportView: View {
    let presentation: Presentation
    @Environment(\.dismiss) private var dismiss
    @State private var isGenerating = false
    @State private var exportURL: URL?
    @State private var showShareSheet = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                Image(systemName: "doc.richtext")
                    .font(.system(size: 72))
                    .foregroundStyle(.secondary)

                VStack(spacing: 8) {
                    Text("PPTXエクスポート")
                        .font(.title2).fontWeight(.bold)
                    Text("\(presentation.slides.count)枚のスライドを\nPowerPoint形式で書き出します")
                        .font(.body).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                if let error = errorMessage {
                    Text(error).font(.caption).foregroundStyle(.red)
                        .multilineTextAlignment(.center).padding(.horizontal)
                }

                if let url = exportURL {
                    VStack(spacing: 12) {
                        Label("生成完了", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.headline)

                        Button {
                            showShareSheet = true
                        } label: {
                            Label("PPTXを共有", systemImage: "square.and.arrow.up")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)

                        let _ = url
                    }
                    .padding(.horizontal)
                } else {
                    Button {
                        Task { await generatePPTX() }
                    } label: {
                        Label(isGenerating ? "生成中..." : "PPTXを生成",
                              systemImage: "doc.badge.plus")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .disabled(isGenerating || presentation.slides.isEmpty)
                    .padding(.horizontal)

                    if isGenerating {
                        ProgressView()
                    }
                }

                Spacer()
            }
            .padding()
            .navigationTitle("PPTX書き出し")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let url = exportURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }

    // MARK: - PPTX Generation

    private func generatePPTX() async {
        isGenerating = true
        errorMessage = nil

        do {
            let url = try PPTXGenerator.generate(from: presentation)
            exportURL = url
        } catch {
            errorMessage = "生成失敗: \(error.localizedDescription)"
        }

        isGenerating = false
    }
}

// MARK: - PPTX Generator (純Swift OOXML生成)

struct PPTXGenerator {
    static func generate(from presentation: Presentation) throws -> URL {
        // PPTXはZIPファイル = 複数XMLファイルの集合
        // 簡易実装: 各スライドをXMLで記述し、ZIPに格納
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        // ディレクトリ構造を作成
        let pptDir = tempDir.appendingPathComponent("ppt")
        let slidesDir = pptDir.appendingPathComponent("slides")
        let relsDir = tempDir.appendingPathComponent("_rels")
        let pptRelsDir = pptDir.appendingPathComponent("_rels")
        let slidesRelsDir = slidesDir.appendingPathComponent("_rels")

        for dir in [pptDir, slidesDir, relsDir, pptRelsDir, slidesRelsDir] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        // [Content_Types].xml
        try contentTypesXML(slideCount: presentation.slides.count)
            .write(to: tempDir.appendingPathComponent("[Content_Types].xml"),
                   atomically: true, encoding: .utf8)

        // _rels/.rels
        try rootRelsXML()
            .write(to: relsDir.appendingPathComponent(".rels"),
                   atomically: true, encoding: .utf8)

        // ppt/presentation.xml
        try presentationXML(slideCount: presentation.slides.count, title: presentation.title)
            .write(to: pptDir.appendingPathComponent("presentation.xml"),
                   atomically: true, encoding: .utf8)

        // ppt/_rels/presentation.xml.rels
        try presentationRelsXML(slideCount: presentation.slides.count)
            .write(to: pptRelsDir.appendingPathComponent("presentation.xml.rels"),
                   atomically: true, encoding: .utf8)

        // 各スライドXML
        for (i, slide) in presentation.slides.enumerated() {
            let slideNum = i + 1
            let xml = slideXML(slide: slide, presentation: presentation)
            try xml.write(to: slidesDir.appendingPathComponent("slide\(slideNum).xml"),
                          atomically: true, encoding: .utf8)
            let relsXml = slideRelsXML()
            try relsXml.write(to: slidesRelsDir.appendingPathComponent("slide\(slideNum).xml.rels"),
                               atomically: true, encoding: .utf8)
        }

        // ZIPに圧縮 (Data書き出し)
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(presentation.title).pptx")

        let zipData = try createZip(from: tempDir)
        try zipData.write(to: outputURL)

        // 一時ディレクトリを削除
        try? FileManager.default.removeItem(at: tempDir)

        return outputURL
    }

    // MARK: - XML Templates

    private static func contentTypesXML(slideCount: Int) -> String {
        var slideTypes = ""
        for i in 1...max(1, slideCount) {
            slideTypes += """
            <Override PartName="/ppt/slides/slide\(i).xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>
            """
        }
        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
          <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
          <Default Extension="xml" ContentType="application/xml"/>
          <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
          \(slideTypes)
        </Types>
        """
    }

    private static func rootRelsXML() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
        </Relationships>
        """
    }

    private static func presentationXML(slideCount: Int, title: String) -> String {
        var sldIdLst = ""
        for i in 1...max(1, slideCount) {
            sldIdLst += "<p:sldId id=\"\(255 + i)\" r:id=\"rId\(i)\"/>"
        }
        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:presentation xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"
                        xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
          <p:sldMasterIdLst/>
          <p:sldIdLst>\(sldIdLst)</p:sldIdLst>
          <p:sldSz cx="9144000" cy="6858000"/>
          <p:notesSz cx="6858000" cy="9144000"/>
        </p:presentation>
        """
    }

    private static func presentationRelsXML(slideCount: Int) -> String {
        var rels = ""
        for i in 1...max(1, slideCount) {
            rels += """
            <Relationship Id="rId\(i)" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide\(i).xml"/>
            """
        }
        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          \(rels)
        </Relationships>
        """
    }

    private static func slideXML(slide: Slide, presentation: Presentation) -> String {
        let escapedTitle = escapeXML(slide.title)
        let escapedBody: String
        if !slide.bulletPoints.isEmpty {
            escapedBody = slide.bulletPoints.map { "• " + escapeXML($0) }.joined(separator: "&#xA;")
        } else {
            escapedBody = escapeXML(slide.bodyText)
        }

        // タイトルと本文の色
        let titleHex = colorHex(presentation.effectiveTitleColor)
        let bodyHex  = colorHex(presentation.effectiveBodyColor)
        let bgHex    = colorHex(presentation.effectiveBackgroundColor)

        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:sld xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"
               xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"
               xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
          <p:cSld>
            <p:bg>
              <p:bgPr>
                <a:solidFill><a:srgbClr val="\(bgHex)"/></a:solidFill>
              </p:bgPr>
            </p:bg>
            <p:spTree>
              <p:sp>
                <p:nvSpPr><p:cNvPr id="2" name="Title"/><p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr><p:nvPr><p:ph type="title"/></p:nvPr></p:nvSpPr>
                <p:spPr><a:xfrm><a:off x="457200" y="274638"/><a:ext cx="8229600" cy="1143000"/></a:xfrm></p:spPr>
                <p:txBody>
                  <a:bodyPr/><a:lstStyle/>
                  <a:p><a:r><a:rPr lang="ja-JP" sz="3600"><a:solidFill><a:srgbClr val="\(titleHex)"/></a:solidFill></a:rPr><a:t>\(escapedTitle)</a:t></a:r></a:p>
                </p:txBody>
              </p:sp>
              <p:sp>
                <p:nvSpPr><p:cNvPr id="3" name="Content"/><p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr><p:nvPr><p:ph idx="1"/></p:nvPr></p:nvSpPr>
                <p:spPr><a:xfrm><a:off x="457200" y="1600200"/><a:ext cx="8229600" cy="4525963"/></a:xfrm></p:spPr>
                <p:txBody>
                  <a:bodyPr/><a:lstStyle/>
                  <a:p><a:r><a:rPr lang="ja-JP" sz="2400"><a:solidFill><a:srgbClr val="\(bodyHex)"/></a:solidFill></a:rPr><a:t>\(escapedBody)</a:t></a:r></a:p>
                </p:txBody>
              </p:sp>
            </p:spTree>
          </p:cSld>
        </p:sld>
        """
    }

    private static func slideRelsXML() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        </Relationships>
        """
    }

    // MARK: - Helpers

    private static func escapeXML(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func colorHex(_ color: Color) -> String {
        let uiColor = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "%02X%02X%02X",
                      Int(r * 255), Int(g * 255), Int(b * 255))
    }

    // MARK: - Minimal ZIP creation

    /// 最小限のZIPファイルを生成（外部ライブラリなし）
    private static func createZip(from directory: URL) throws -> Data {
        var zipData = Data()
        var centralDirectory = Data()
        var fileCount: UInt16 = 0
        var centralDirOffset: UInt32 = 0

        let fileManager = FileManager.default
        let enumerator = fileManager.enumerator(at: directory,
                                                includingPropertiesForKeys: [.isRegularFileKey])

        while let fileURL = enumerator?.nextObject() as? URL {
            let attrs = try fileURL.resourceValues(forKeys: [.isRegularFileKey])
            guard attrs.isRegularFile == true else { continue }

            let relativePath = String(fileURL.path.dropFirst(directory.path.count + 1))
            let fileData = try Data(contentsOf: fileURL)
            let pathBytes = relativePath.data(using: .utf8) ?? Data()

            let localHeaderOffset = UInt32(zipData.count)

            // Local file header
            var localHeader = Data()
            localHeader.append(contentsOf: [0x50, 0x4B, 0x03, 0x04]) // signature
            localHeader.append(contentsOf: [0x14, 0x00])              // version needed
            localHeader.append(contentsOf: [0x00, 0x00])              // flags
            localHeader.append(contentsOf: [0x00, 0x00])              // compression (stored)
            localHeader.append(contentsOf: [0x00, 0x00])              // mod time
            localHeader.append(contentsOf: [0x00, 0x00])              // mod date
            let crc = crc32(data: fileData)
            appendUInt32(&localHeader, crc)
            appendUInt32(&localHeader, UInt32(fileData.count))
            appendUInt32(&localHeader, UInt32(fileData.count))
            appendUInt16(&localHeader, UInt16(pathBytes.count))
            appendUInt16(&localHeader, 0)
            localHeader.append(pathBytes)
            localHeader.append(fileData)
            zipData.append(localHeader)

            // Central directory entry
            var cdEntry = Data()
            cdEntry.append(contentsOf: [0x50, 0x4B, 0x01, 0x02]) // signature
            cdEntry.append(contentsOf: [0x14, 0x00])              // version made by
            cdEntry.append(contentsOf: [0x14, 0x00])              // version needed
            cdEntry.append(contentsOf: [0x00, 0x00])              // flags
            cdEntry.append(contentsOf: [0x00, 0x00])              // compression
            cdEntry.append(contentsOf: [0x00, 0x00])              // mod time
            cdEntry.append(contentsOf: [0x00, 0x00])              // mod date
            appendUInt32(&cdEntry, crc)
            appendUInt32(&cdEntry, UInt32(fileData.count))
            appendUInt32(&cdEntry, UInt32(fileData.count))
            appendUInt16(&cdEntry, UInt16(pathBytes.count))
            appendUInt16(&cdEntry, 0)  // extra
            appendUInt16(&cdEntry, 0)  // comment
            appendUInt16(&cdEntry, 0)  // disk start
            appendUInt16(&cdEntry, 0)  // internal attr
            appendUInt32(&cdEntry, 0)  // external attr
            appendUInt32(&cdEntry, localHeaderOffset)
            cdEntry.append(pathBytes)
            centralDirectory.append(cdEntry)
            fileCount += 1
        }

        centralDirOffset = UInt32(zipData.count)
        zipData.append(centralDirectory)

        // End of central directory
        var eocd = Data()
        eocd.append(contentsOf: [0x50, 0x4B, 0x05, 0x06]) // signature
        appendUInt16(&eocd, 0)           // disk number
        appendUInt16(&eocd, 0)           // start disk
        appendUInt16(&eocd, fileCount)
        appendUInt16(&eocd, fileCount)
        appendUInt32(&eocd, UInt32(centralDirectory.count))
        appendUInt32(&eocd, centralDirOffset)
        appendUInt16(&eocd, 0)           // comment length
        zipData.append(eocd)

        return zipData
    }

    private static func appendUInt16(_ data: inout Data, _ value: UInt16) {
        data.append(UInt8(value & 0xFF))
        data.append(UInt8((value >> 8) & 0xFF))
    }

    private static func appendUInt32(_ data: inout Data, _ value: UInt32) {
        data.append(UInt8(value & 0xFF))
        data.append(UInt8((value >> 8) & 0xFF))
        data.append(UInt8((value >> 16) & 0xFF))
        data.append(UInt8((value >> 24) & 0xFF))
    }

    private static func crc32(data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        let table: [UInt32] = (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 { c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1 }
            return c
        }
        for byte in data {
            crc = table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFFFFFF
    }
}
