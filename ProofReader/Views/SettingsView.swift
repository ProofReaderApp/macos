//
//  SettingsView.swift
//  ProofReader
//
//  Created by Михайло Грошевий on 09/12/2025.
//

import SwiftUI

// MARK: - ViewModel
@Observable
class SettingsViewModel {
    
    enum TestResult {
        case success
        case failure
        case progress
        case unknown
    }
    
    var apiUrl: String {
        didSet { cancelTest() }
    }
    var apiKey: String {
        didSet { cancelTest() }
    }
    var model: String {
        didSet { cancelTest() }
    }

    var testStatus = TestResult.unknown
    
    private var task: URLSessionDataTask?
    private var testID = 0

    var isComplete: Bool {
        return !apiUrl.isEmpty && !apiKey.isEmpty && !model.isEmpty
    }

    init() {
        let config = ConfigurationService.shared
        self.apiUrl = config.apiUrl
        self.apiKey = config.apiKey
        self.model = config.model
    }
    
    func save() {
        ConfigurationService.shared.apiUrl = apiUrl
        ConfigurationService.shared.apiKey = apiKey
        ConfigurationService.shared.model = model
    }

    func cancelTest() {
        task?.cancel()
        task = nil
        testID += 1
        testStatus = .unknown
    }

    func testConnection() {
        cancelTest()
        let id = testID
        testStatus = .progress

        let messages = [["role": "user", "content": "Hello"]]
        task = proofread(messages: messages, apiUrl: apiUrl, apiKey: apiKey, model: model) { [weak self] success, _ in
            DispatchQueue.main.async {
                guard let self = self, self.testID == id else { return }
                self.task = nil
                self.testStatus = success ? .success : .failure
            }
        }
    }
}

// MARK: - View
struct SettingsView: View {
    
    var onClose: () -> Void = {}
    
    @State var vm = SettingsViewModel()
    @FocusState var focused
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            
            VStack(alignment: .leading, spacing: 8) {
                Label("Configuration", systemImage: "gearshape.fill")
                    .font(.headline)
                
                Text("ProofReader works with any Model Provider that supports an OpenAI-compatible API.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    Text("API URL")
                        .gridColumnAlignment(.trailing)
                    TextField(String(""), text: $vm.apiUrl)
                        .textFieldStyle(.roundedBorder)
                        .focused($focused)
                        .onAppear {
                            DispatchQueue.main.async {
                                focused = true
                            }
                        }
                }
                
                GridRow {
                    Text("API Key")
                        .gridColumnAlignment(.trailing)
                    SecureField(String(""), text: $vm.apiKey)
                        .textFieldStyle(.roundedBorder)
                }
                
                GridRow {
                    Text("Model")
                        .gridColumnAlignment(.trailing)
                    TextField(String(""), text: $vm.model)
                        .textFieldStyle(.roundedBorder)
                }
            }
            
            HStack {
                Button {
                    if vm.testStatus == .progress {
                        vm.cancelTest()
                    } else {
                        vm.testConnection()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if vm.testStatus == .progress {
                            ProgressView().controlSize(.small)
                            Text("Cancel")
                        } else {
                            Text("Test Connection")
                        }
                    }
                }
                .disabled(!vm.isComplete)
                
                if vm.testStatus == .success || vm.testStatus == .failure  {
                    Text(vm.testStatus == .success ? "Connection Successful" : "Connection Failed")
                        .font(.caption)
                        .foregroundStyle(vm.testStatus == .success ? .green : .red)
                }
            }
            
            Divider()
            
            HStack {
                Button(role: .destructive) {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Label("Exit", systemImage: "power")
                }
                
                Spacer()
                
                if ConfigurationService.shared.isConfigured {
                    Button("Cancel") {
                        vm.cancelTest()
                        onClose()
                    }
                    .keyboardShortcut(.cancelAction)
                }
                
                Button {
                    vm.save()
                    onClose()
                } label: {
                    Text("Save & Close")
                        .frame(minWidth: 80)
                }
                .buttonStyle(.borderedProminent)
                .disabled(vm.testStatus != .success)
            }
        }
        .padding(20)
        .onDisappear {
            vm.cancelTest()
        }
    }
}

// MARK: - Preview
#Preview {
    SettingsView(onClose: {})
        .frame(width: 400)
}
