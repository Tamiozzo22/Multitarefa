import AppKit
import SwiftUI

/// Controla o editor a partir dos botões da barra de formatação.
final class EditorController: ObservableObject {
    weak var textView: NSTextView?

    /// Envolve a seleção (ex.: **negrito**). Sem seleção, insere os marcadores e posiciona o cursor no meio.
    func wrap(_ prefix: String, _ suffix: String) {
        guard let tv = textView else { return }
        let range = tv.selectedRange()
        let ns = tv.string as NSString
        let selected = ns.substring(with: range)
        if selected.hasPrefix(prefix) && selected.hasSuffix(suffix) && selected.count >= prefix.count + suffix.count {
            let inner = String(selected.dropFirst(prefix.count).dropLast(suffix.count))
            replace(range, with: inner, select: NSRange(location: range.location, length: (inner as NSString).length))
            return
        }
        let text = prefix + selected + suffix
        let caret = range.length == 0
            ? NSRange(location: range.location + (prefix as NSString).length, length: 0)
            : NSRange(location: range.location, length: (text as NSString).length)
        replace(range, with: text, select: caret)
    }

    /// Alterna um prefixo de linha (título, lista, checklist, citação) nas linhas selecionadas.
    func toggleLinePrefix(_ prefix: String) {
        guard let tv = textView else { return }
        let ns = tv.string as NSString
        let lineRange = ns.lineRange(for: tv.selectedRange())
        let block = ns.substring(with: lineRange)
        var lines = block.components(separatedBy: "\n")
        let trailingNewline = block.hasSuffix("\n")
        if trailingNewline { lines.removeLast() }
        let known = ["### ", "## ", "# ", "- [ ] ", "- [x] ", "> ", "- ", "1. "]
        let allHave = lines.allSatisfy { $0.hasPrefix(prefix) }
        let newLines = lines.enumerated().map { (i, line) -> String in
            var l = line
            if allHave { return String(l.dropFirst(prefix.count)) }
            for k in known where l.hasPrefix(k) {
                l.removeFirst(k.count)
                break
            }
            let p = prefix == "1. " ? "\(i + 1). " : prefix
            return p + l
        }
        var result = newLines.joined(separator: "\n")
        if trailingNewline { result += "\n" }
        let caretEnd = lineRange.location + (result as NSString).length - (trailingNewline ? 1 : 0)
        replace(lineRange, with: result, select: NSRange(location: caretEnd, length: 0))
    }

    func insert(_ text: String, caretOffset: Int? = nil) {
        guard let tv = textView else { return }
        let range = tv.selectedRange()
        let len = (text as NSString).length
        replace(range, with: text, select: NSRange(location: range.location + (caretOffset ?? len), length: 0))
    }

    private func replace(_ range: NSRange, with text: String, select: NSRange) {
        guard let tv = textView else { return }
        if tv.shouldChangeText(in: range, replacementString: text) {
            tv.textStorage?.replaceCharacters(in: range, with: text)
            tv.didChangeText()
            tv.setSelectedRange(select)
        }
        tv.window?.makeFirstResponder(tv)
    }
}

/// Aplica o estilo visual do Markdown sobre o texto.
enum MarkdownStyler {
    static let baseSize: CGFloat = 14.5

    static var baseFont: NSFont { NSFont.systemFont(ofSize: baseSize) }
    static let textColor = NSColor(white: 0.92, alpha: 1)
    static let mutedColor = NSColor(white: 1, alpha: 0.32)
    static let accent = NSColor(red: 0.851, green: 0.604, blue: 0.169, alpha: 1)

    static var baseAttributes: [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.lineSpacing = 3
        p.paragraphSpacing = 4
        return [.font: baseFont, .foregroundColor: textColor, .paragraphStyle: p]
    }

    private static func regex(_ pattern: String, _ options: NSRegularExpression.Options = [.anchorsMatchLines]) -> NSRegularExpression {
        // Os padrões são fixos e válidos.
        return try! NSRegularExpression(pattern: pattern, options: options)
    }

    private static let heading = regex("^(#{1,3}) (.*)$")
    private static let bold = regex("\\*\\*(.+?)\\*\\*")
    private static let italic = regex("(?<![\\*\\w])\\*(?!\\*)(.+?)(?<!\\*)\\*(?![\\*\\w])")
    private static let strike = regex("~~(.+?)~~")
    private static let highlight = regex("==(.+?)==")
    private static let code = regex("`([^`\\n]+)`")
    private static let checkbox = regex("^(\\s*)- \\[( |x|X)\\] ?(.*)$")
    private static let bullet = regex("^(\\s*)([-*]|\\d+\\.) ")
    private static let quote = regex("^> ?(.*)$")
    private static let wikiLink = regex("\\[\\[([^\\[\\]\\n]+)\\]\\]")
    private static let url = regex("https?://[^\\s)]+")
    private static let rule = regex("^---+$")

    static func style(_ storage: NSTextStorage) {
        let full = NSRange(location: 0, length: storage.length)
        let text = storage.string
        storage.setAttributes(baseAttributes, range: full)

        func each(_ re: NSRegularExpression, _ body: (NSTextCheckingResult) -> Void) {
            re.enumerateMatches(in: text, options: [], range: full) { m, _, _ in
                if let m = m { body(m) }
            }
        }
        func font(_ range: NSRange, _ transform: (NSFont) -> NSFont) {
            storage.enumerateAttribute(.font, in: range, options: []) { value, r, _ in
                let f = (value as? NSFont) ?? baseFont
                storage.addAttribute(.font, value: transform(f), range: r)
            }
        }
        func trait(_ f: NSFont, _ t: NSFontTraitMask) -> NSFont {
            NSFontManager.shared.convert(f, toHaveTrait: t)
        }
        func mute(_ r: NSRange) { storage.addAttribute(.foregroundColor, value: mutedColor, range: r) }

        each(heading) { m in
            let level = m.range(at: 1).length
            let size: CGFloat = level == 1 ? 24 : (level == 2 ? 19 : 16.5)
            storage.addAttribute(.font, value: NSFont.systemFont(ofSize: size, weight: .bold), range: m.range)
            storage.addAttribute(.foregroundColor, value: NSColor.white, range: m.range)
            mute(NSRange(location: m.range(at: 1).location, length: m.range(at: 1).length + 1))
        }
        each(bold) { m in
            font(m.range) { trait($0, .boldFontMask) }
            mute(NSRange(location: m.range.location, length: 2))
            mute(NSRange(location: NSMaxRange(m.range) - 2, length: 2))
        }
        each(italic) { m in
            font(m.range) { trait($0, .italicFontMask) }
            mute(NSRange(location: m.range.location, length: 1))
            mute(NSRange(location: NSMaxRange(m.range) - 1, length: 1))
        }
        each(strike) { m in
            storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: m.range(at: 1))
            storage.addAttribute(.foregroundColor, value: NSColor(white: 1, alpha: 0.5), range: m.range(at: 1))
            mute(NSRange(location: m.range.location, length: 2))
            mute(NSRange(location: NSMaxRange(m.range) - 2, length: 2))
        }
        each(highlight) { m in
            storage.addAttribute(.backgroundColor, value: accent.withAlphaComponent(0.3), range: m.range(at: 1))
            mute(NSRange(location: m.range.location, length: 2))
            mute(NSRange(location: NSMaxRange(m.range) - 2, length: 2))
        }
        each(code) { m in
            storage.addAttribute(.font, value: NSFont.monospacedSystemFont(ofSize: baseSize - 1.5, weight: .regular), range: m.range)
            storage.addAttribute(.backgroundColor, value: NSColor(white: 1, alpha: 0.08), range: m.range)
            storage.addAttribute(.foregroundColor, value: NSColor(red: 0.95, green: 0.75, blue: 0.55, alpha: 1), range: m.range(at: 1))
            mute(NSRange(location: m.range.location, length: 1))
            mute(NSRange(location: NSMaxRange(m.range) - 1, length: 1))
        }
        each(bullet) { m in
            storage.addAttribute(.foregroundColor, value: accent, range: m.range(at: 2))
            storage.addAttribute(.font, value: NSFont.systemFont(ofSize: baseSize, weight: .bold), range: m.range(at: 2))
        }
        each(checkbox) { m in
            let indent = m.range(at: 1).length
            let box = NSRange(location: m.range.location + indent, length: 5)
            let done = (text as NSString).substring(with: m.range(at: 2)).lowercased() == "x"
            storage.addAttribute(.foregroundColor, value: accent, range: box)
            storage.addAttribute(.font, value: NSFont.monospacedSystemFont(ofSize: baseSize, weight: .bold), range: box)
            storage.addAttribute(.link, value: "mtcheck:\(box.location)", range: box)
            if done {
                storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: m.range(at: 3))
                storage.addAttribute(.foregroundColor, value: NSColor(white: 1, alpha: 0.4), range: m.range(at: 3))
            }
        }
        each(quote) { m in
            font(m.range) { trait($0, .italicFontMask) }
            storage.addAttribute(.foregroundColor, value: NSColor(white: 1, alpha: 0.62), range: m.range)
            storage.addAttribute(.foregroundColor, value: accent, range: NSRange(location: m.range.location, length: 1))
        }
        each(rule) { m in
            storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range)
        }
        each(url) { m in
            let s = (text as NSString).substring(with: m.range)
            storage.addAttribute(.link, value: s, range: m.range)
            storage.addAttribute(.foregroundColor, value: NSColor(red: 0.45, green: 0.75, blue: 1, alpha: 1), range: m.range)
            storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: m.range)
        }
        each(wikiLink) { m in
            let title = (text as NSString).substring(with: m.range(at: 1))
            let encoded = title.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? title
            storage.addAttribute(.link, value: "mtnote:\(encoded)", range: m.range)
            storage.addAttribute(.foregroundColor, value: accent, range: m.range(at: 1))
            storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: m.range(at: 1))
            storage.addAttribute(.underlineColor, value: accent.withAlphaComponent(0.5), range: m.range(at: 1))
            mute(NSRange(location: m.range.location, length: 2))
            mute(NSRange(location: NSMaxRange(m.range) - 2, length: 2))
        }
    }
}

/// Editor de Markdown com formatação visual ao digitar.
struct MarkdownEditor: NSViewRepresentable {
    let noteID: UUID
    let text: String
    var editable = true
    let controller: EditorController
    let onChange: (String) -> Void
    let onOpenNote: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = false
        scroll.scrollerStyle = .overlay
        guard let tv = scroll.documentView as? NSTextView else { return scroll }
        tv.drawsBackground = false
        tv.isRichText = false
        tv.allowsUndo = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isContinuousSpellCheckingEnabled = true
        tv.textContainerInset = NSSize(width: 22, height: 18)
        tv.insertionPointColor = MarkdownStyler.accent
        tv.selectedTextAttributes = [.backgroundColor: MarkdownStyler.accent.withAlphaComponent(0.35)]
        tv.linkTextAttributes = [.cursor: NSCursor.pointingHand]
        tv.typingAttributes = MarkdownStyler.baseAttributes
        tv.delegate = context.coordinator
        tv.textStorage?.delegate = context.coordinator
        tv.string = text
        tv.isEditable = editable
        context.coordinator.noteID = noteID
        controller.textView = tv
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let tv = scroll.documentView as? NSTextView else { return }
        tv.isEditable = editable
        controller.textView = tv
        if context.coordinator.noteID != noteID {
            context.coordinator.noteID = noteID
            tv.string = text
            tv.undoManager?.removeAllActions()
            tv.setSelectedRange(NSRange(location: 0, length: 0))
            tv.scrollToBeginningOfDocument(nil)
        } else if tv.string != text && !context.coordinator.isEditing {
            let sel = tv.selectedRange()
            tv.string = text
            let len = (text as NSString).length
            tv.setSelectedRange(NSRange(location: min(sel.location, len), length: 0))
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate, NSTextStorageDelegate {
        var parent: MarkdownEditor
        var noteID: UUID?
        var isEditing = false

        init(_ parent: MarkdownEditor) { self.parent = parent }

        func textStorage(_ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions,
                         range editedRange: NSRange, changeInLength delta: Int) {
            guard editedMask.contains(.editedCharacters) else { return }
            MarkdownStyler.style(textStorage)
        }

        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            isEditing = true
            parent.onChange(tv.string)
            DispatchQueue.main.async { self.isEditing = false }
        }

        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            let value = (link as? String) ?? (link as? URL)?.absoluteString ?? ""
            if value.hasPrefix("mtcheck:"), let loc = Int(value.dropFirst("mtcheck:".count)) {
                let ns = textView.string as NSString
                let markRange = NSRange(location: loc + 3, length: 1)
                guard NSMaxRange(markRange) <= ns.length else { return true }
                let current = ns.substring(with: markRange)
                let replacement = current == " " ? "x" : " "
                if textView.shouldChangeText(in: markRange, replacementString: replacement) {
                    textView.textStorage?.replaceCharacters(in: markRange, with: replacement)
                    textView.didChangeText()
                }
                return true
            }
            if value.hasPrefix("mtnote:") {
                let raw = String(value.dropFirst("mtnote:".count))
                parent.onOpenNote(raw.removingPercentEncoding ?? raw)
                return true
            }
            if let url = URL(string: value) {
                NSWorkspace.shared.open(url)
                return true
            }
            return false
        }

        /// Enter em lista ou checklist continua a lista; Enter em item vazio encerra a lista.
        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard selector == #selector(NSResponder.insertNewline(_:)) else { return false }
            let ns = textView.string as NSString
            let sel = textView.selectedRange()
            let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
            var line = ns.substring(with: lineRange)
            if line.hasSuffix("\n") { line.removeLast() }
            let indent = String(line.prefix { $0 == " " || $0 == "\t" })
            let body = line.dropFirst(indent.count)
            var marker: String?
            if body.hasPrefix("- [ ] ") || body.hasPrefix("- [x] ") || body.hasPrefix("- [X] ") {
                marker = "- [ ] "
            } else if body.hasPrefix("- ") {
                marker = "- "
            } else if body.hasPrefix("* ") {
                marker = "* "
            } else if body.hasPrefix("> ") {
                marker = "> "
            } else if let dot = body.firstIndex(of: "."), let n = Int(body[body.startIndex..<dot]),
                      body[dot...].hasPrefix(". ") {
                marker = "\(n + 1). "
            }
            guard let m = marker else { return false }
            let content = body.drop { $0 != " " }.dropFirst()
            let isEmptyItem: Bool = {
                if m == "- [ ] " { return body.count <= 6 }
                return content.trimmingCharacters(in: .whitespaces).isEmpty
            }()
            if isEmptyItem {
                let range = NSRange(location: lineRange.location, length: (line as NSString).length)
                if textView.shouldChangeText(in: range, replacementString: "") {
                    textView.textStorage?.replaceCharacters(in: range, with: "")
                    textView.didChangeText()
                }
                return true
            }
            textView.insertText("\n" + indent + m, replacementRange: sel)
            return true
        }
    }
}
