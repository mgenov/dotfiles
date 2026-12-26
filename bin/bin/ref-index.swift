// ref-index toc|text FILE.pdf — dump a PDF as tab-separated lines for `ref`.
//
//   toc   PAGE <tab> LABEL <tab> CHAPTER   one line per bookmark
//   text  PAGE <tab> LINE                  one line per line of text
//
// PAGE counts from 1 and is the position in the file, not the printed number:
// that is what Skim's #page= expects. Compiled on demand by `ref`.
import PDFKit

func clean(_ s: String) -> String {
    s.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
}

let args = CommandLine.arguments
guard args.count == 3, let doc = PDFDocument(url: URL(fileURLWithPath: args[2])) else {
    FileHandle.standardError.write("ref-index: cannot read PDF\n".data(using: .utf8)!)
    exit(1)
}

func walk(_ node: PDFOutline, chapter: String) {
    for i in 0..<node.numberOfChildren {
        guard let child = node.child(at: i) else { continue }
        let label = clean(child.label ?? "")
        // Some producers attach the target as a go-to action instead.
        let target = child.destination ?? (child.action as? PDFActionGoTo)?.destination
        if let page = target?.page, !label.isEmpty {
            print("\(doc.index(for: page) + 1)\t\(label)\t\(chapter)")
        }
        walk(child, chapter: chapter.isEmpty ? label : chapter)
    }
}

if args[1] == "toc" {
    if let root = doc.outlineRoot { walk(root, chapter: "") }
} else {
    for i in 0..<doc.pageCount {
        autoreleasepool {
            for line in (doc.page(at: i)?.string ?? "").split(whereSeparator: \.isNewline) {
                let text = clean(String(line))
                if !text.isEmpty { print("\(i + 1)\t\(text)") }
            }
        }
    }
}
