//
//  ServiceHandler.swift
//  Proof
//
//  Created by Михайло Грошевий on 25/11/2025.
//

import AppKit

class ServiceHandler: NSObject {
    
    var processingStatusCnaged: (Bool) -> Void
    
    init(processingStatusCnaged: @escaping (Bool) -> Void) {
        self.processingStatusCnaged = processingStatusCnaged
    }

    @objc func replaceTextWithAPIResult(_ pasteboard: NSPasteboard, userData: String?, error: NSErrorPointer) {
        if NSApp.isActive {
            return
        }
        
        if !ConfigurationService.shared.isConfigured {
            pasteboard.clearContents()
            pasteboard.setString(String(localized: "Proof needs to be configured before this service can be used"), forType: .string)
            return
        }
        
        processingStatusCnaged(true)
        CFRunLoopRunInMode(.defaultMode, 0.1, false)

        guard let originalText = pasteboard.string(forType: .string) else { return }
        
        var processedResult: String?
        let dispatchGroup = DispatchGroup()
        dispatchGroup.enter()
        
        let messages = [
            ["role": "system", "content": ProofingGoal.fixGrammar.promptText],
            ["role": "user", "content": originalText]
        ]
        
        proofread(messages: messages, completion: { status, text in
            processedResult = text
            dispatchGroup.leave()
        })
        
        let waitResult = dispatchGroup.wait(timeout: .now() + 10.0)
        if waitResult == .timedOut {
            print("API call timed out.")
            processedResult = String(localized: "API Timeout")
        }

        if let result = processedResult {
            pasteboard.clearContents()
            pasteboard.setString(result, forType: .string)
        }
        
        processingStatusCnaged(false)
    }
}
