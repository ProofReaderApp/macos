//
//  MacEditor.swift
//  ProofReader
//
//  Created by Михайло Грошевий on 13/06/2026.
//

import SwiftUI

struct MacEditor: NSViewRepresentable {
    
    @Binding var content: String
    var isResult: Bool
    
    var oldTextForDiff: String? = nil
    var isDiffMode: Bool = false

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.autohidesScrollers = true
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        
        let textView = DiffNSTextView()
        textView.autoresizingMask = [.width]
        textView.delegate = context.coordinator
        
        textView.isEditable = !isResult
        textView.isSelectable = true
        textView.isRichText = false
        textView.allowsUndo = true
        
        textView.font = .systemFont(ofSize: 14)
        textView.textContainerInset = NSSize(width: 4, height: 4)
        
        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        
        guard let textView = nsView.documentView as? DiffNSTextView else { return }
        
        if isResult {
            let rendered = Rendered(oldText: isDiffMode ? oldTextForDiff : nil, text: content)
            guard context.coordinator.rendered != rendered else { return }
            context.coordinator.rendered = rendered
            
            let parts = rendered.oldText.map { Diff.words(from: $0, to: content) } ?? [DiffPart(change: .same, text: content)]
            textView.textStorage?.setAttributedString(attributedString(for: parts))
            return
        }
        
        if textView.string != content {
            textView.string = content
        }
    }
    
    private func attributedString(for parts: [DiffPart]) -> NSAttributedString {
        let result = NSMutableAttributedString()
        
        for part in parts {
            var attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 14),
                .foregroundColor: NSColor.textColor
            ]
            switch part.change {
            case .same:
                break
            case .added:
                attributes[.foregroundColor] = NSColor.systemGreen
                attributes[.backgroundColor] = NSColor.systemGreen.withAlphaComponent(0.2)
            case .removed:
                attributes[.foregroundColor] = NSColor.systemRed
                attributes[.backgroundColor] = NSColor.systemRed.withAlphaComponent(0.2)
                attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            }
            result.append(NSAttributedString(string: part.text, attributes: attributes))
        }
        
        return result
    }
    
    struct Rendered: Equatable {
        var oldText: String?
        var text: String
    }
    
    class Coordinator: NSObject, NSTextViewDelegate {
        
        var parent: MacEditor
        var rendered: Rendered?

        init(_ parent: MacEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            self.parent.content = textView.string
        }
    }
}

class DiffNSTextView: NSTextView {
    
    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event)
        
        let allowedActions: [Selector] = [
            #selector(NSText.cut(_:)),
            #selector(NSText.copy(_:)),
            #selector(NSText.paste(_:)),
        ]
        
        menu?.items.removeAll { item in
            guard let action = item.action else { return true }
            return !allowedActions.contains(action)
        }
        
        menu?.allowsContextMenuPlugIns = false
        
        return menu
    }

    override func copy(_ sender: Any?) {
        let selectedRange = self.selectedRange()
        guard selectedRange.length > 0, let attrString = self.textStorage?.attributedSubstring(from: selectedRange) else {
            super.copy(sender)
            return
        }
        
        let mutable = NSMutableAttributedString(attributedString: attrString)
        mutable.beginEditing()
        var offset = 0
        attrString.enumerateAttribute(.strikethroughStyle, in: NSRange(location: 0, length: attrString.length), options: []) { value, range, stop in
            if value != nil {
                mutable.deleteCharacters(in: NSRange(location: range.location - offset, length: range.length))
                offset += range.length
            }
        }
        mutable.endEditing()
        
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(mutable.string, forType: .string)
    }
}
