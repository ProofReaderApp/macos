//
//  ProofreadingService.swift
//  ProofReader
//
//  Created by Михайло Грошевий on 25/11/2025.
//

import Foundation

@discardableResult
func proofread(messages: [[String: String]],
               apiUrl: String? = nil,
               apiKey: String? = nil,
               model: String? = nil,
               completion: @escaping (Bool, String) -> Void) -> URLSessionDataTask? {

    let config = ConfigurationService.shared
    let resolvedApiUrl = apiUrl ?? config.apiUrl
    let resolvedApiKey = apiKey ?? config.apiKey
    let resolvedModel = model ?? config.model

    let isConfigured = !resolvedApiUrl.isEmpty && !resolvedApiKey.isEmpty && !resolvedModel.isEmpty
    guard isConfigured else {
        complete(completion, success: false)
        return nil
    }

    var urlString = resolvedApiUrl
    if !urlString.hasSuffix("/chat/completions") {
        if !urlString.hasSuffix("/") {
            urlString += "/"
        }
        urlString += "chat/completions"
    }

    guard let endpointURL = URL(string: urlString) else {
        complete(completion, success: false)
        return nil
    }

    var request = URLRequest(url: endpointURL)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("Bearer \(resolvedApiKey)", forHTTPHeaderField: "Authorization")

    let body: [String: Any] = [
        "model": resolvedModel,
        "messages": messages
    ]
    
    do {
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
    } catch {
        complete(completion, success: false)
        return nil
    }

    let task = URLSession.shared.dataTask(with: request) { data, response, urlError in
        if let error = urlError as? URLError, error.code == .cancelled {
            return
        }
        
        if let urlError = urlError {
            complete(completion, success: false, result: urlError.localizedDescription)
            return
        }
        
        guard let httpResponse = response as? HTTPURLResponse, let data = data else {
            complete(completion, success: false)
            return
        }
        
        guard (200..<300).contains(httpResponse.statusCode) else {
            complete(completion, success: false, result: String(localized: "API Error") + ": \(httpResponse.statusCode)")
            return
        }

        do {
            guard let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
                  let choices = json["choices"] as? [[String: Any]],
                  let firstChoice = choices.first,
                  let message = firstChoice["message"] as? [String: Any],
                  let content = message["content"] as? String else {

                complete(completion, success: false)
                return
            }
            
            let cleanContent = content
                .replacingOccurrences(of: "(?s)<(think|thought)>.*?</\\1>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)

            complete(completion, success: !cleanContent.isEmpty, result: cleanContent)
            return

        } catch {
            complete(completion, success: false)
            return
        }
    }
    
    task.resume()
    return task
}

func complete(_ completion: @escaping (Bool, String) -> Void, success: Bool, result: String = "") {
    if (success) {
        completion(true, result)
    } else {
        completion(false, result.isEmpty ? String(localized: "API Error") : result)
    }
}
