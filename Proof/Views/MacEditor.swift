//
//  MacEditor.swift
//  Proof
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
        
        if isDiffMode, let oldText = oldTextForDiff {
            textView.textStorage?.setAttributedString(NSAttributedString(attributedString(from: oldText, to: content)))
            return
        }
        
        if isResult {
            textView.textStorage?.setAttributedString(NSAttributedString(string: content, attributes: [.font: NSFont.systemFont(ofSize: 14)]))
            return
        }
        
        if textView.string != content {
            textView.string = content
        }
    }
    
    private func attributedString(from old: String, to new: String) -> AttributedString {
        let diff = new.difference(from: old)
        var removals: [Int: Character] = [:]
        var insertions: [Int: Character] = [:]

        for change in diff {
            switch change {
            case .remove(let offset, let element, _):
                removals[offset] = element
            case .insert(let offset, let element, _):
                insertions[offset] = element
            }
        }

        let oldArray = Array(old)
        let newArray = Array(new)
        var oldIdx = 0
        var newIdx = 0
        var result = AttributedString()
        
        let defaultContainer = AttributeContainer([
            .font: NSFont.systemFont(ofSize: 14),
            .foregroundColor: NSColor.textColor
        ])

        while oldIdx < oldArray.count || newIdx < newArray.count {
            if let removed = removals[oldIdx] {
                var attr = AttributedString(String(removed), attributes: defaultContainer)
                attr.appKit.backgroundColor = NSColor.systemRed.withAlphaComponent(0.2)
                attr.appKit.foregroundColor = NSColor.systemRed
                attr.appKit.strikethroughStyle = .single
                result.append(attr)
                oldIdx += 1
            } else if let inserted = insertions[newIdx] {
                var attr = AttributedString(String(inserted), attributes: defaultContainer)
                attr.appKit.backgroundColor = NSColor.systemGreen.withAlphaComponent(0.2)
                attr.appKit.foregroundColor = NSColor.systemGreen
                result.append(attr)
                newIdx += 1
            } else {
                if oldIdx < oldArray.count && newIdx < newArray.count && oldArray[oldIdx] == newArray[newIdx] {
                    result.append(AttributedString(String(oldArray[oldIdx]), attributes: defaultContainer))
                    oldIdx += 1
                    newIdx += 1
                } else {
                    oldIdx += 1
                    newIdx += 1
                }
            }
        }
        
        return result
    }
    
    class Coordinator: NSObject, NSTextViewDelegate {
        
        var parent: MacEditor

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
