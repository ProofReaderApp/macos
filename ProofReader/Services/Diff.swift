//
//  Diff.swift
//  ProofReader
//
//  Created by Михайло Грошевий on 17/12/2026.
//

import Foundation

struct DiffPart: Equatable {

    enum Change {
        case same
        case added
        case removed
    }

    var change: Change
    var text: String
}

enum Diff {

    private enum Kind {
        case space
        case word
        case punctuation
    }

    private static func kind(of character: Character) -> Kind {
        if character.isWhitespace {
            return .space
        }
        if character.isPunctuation || character.isSymbol {
            return .punctuation
        }
        return .word
    }

    private static func tokenize(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var currentKind: Kind?

        for character in text {
            let kind = kind(of: character)
            if kind == currentKind && kind != .punctuation {
                current.append(character)
            } else {
                if !current.isEmpty {
                    tokens.append(current)
                }
                current = String(character)
                currentKind = kind
            }
        }
        if !current.isEmpty {
            tokens.append(current)
        }
        return tokens
    }

    static func words(from oldText: String, to newText: String) -> [DiffPart] {
        let oldTokens = tokenize(oldText)
        let newTokens = tokenize(newText)
        let oldCount = oldTokens.count
        let newCount = newTokens.count
        let width = newCount + 1

        var lcs = [Int](repeating: 0, count: (oldCount + 1) * width)
        for i in stride(from: oldCount - 1, through: 0, by: -1) {
            for j in stride(from: newCount - 1, through: 0, by: -1) {
                lcs[i * width + j] = oldTokens[i] == newTokens[j]
                    ? lcs[(i + 1) * width + j + 1] + 1
                    : max(lcs[(i + 1) * width + j], lcs[i * width + j + 1])
            }
        }

        var parts: [DiffPart] = []
        func append(_ change: DiffPart.Change, _ token: String) {
            if let last = parts.last, last.change == change {
                parts[parts.count - 1].text += token
            } else {
                parts.append(DiffPart(change: change, text: token))
            }
        }

        var oldIndex = 0
        var newIndex = 0
        while oldIndex < oldCount || newIndex < newCount {
            if oldIndex < oldCount && newIndex < newCount && oldTokens[oldIndex] == newTokens[newIndex] {
                append(.same, oldTokens[oldIndex])
                oldIndex += 1
                newIndex += 1
            } else if newIndex == newCount || (oldIndex < oldCount && lcs[(oldIndex + 1) * width + newIndex] >= lcs[oldIndex * width + newIndex + 1]) {
                append(.removed, oldTokens[oldIndex])
                oldIndex += 1
            } else {
                append(.added, newTokens[newIndex])
                newIndex += 1
            }
        }
        return parts
    }
}
