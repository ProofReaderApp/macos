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
    private(set) var didSave = false
    
    private var task: URLSessionDataTask?
    private var testID = 0
    private var saved: (apiUrl: String, apiKey: String, model: String)

    var isComplete: Bool {
        return !apiUrl.isEmpty && !apiKey.isEmpty && !model.isEmpty
    }

    var isConfigured: Bool {
        return !saved.apiUrl.isEmpty && !saved.apiKey.isEmpty && !saved.model.isEmpty
    }

    /// Only a configuration that passed the connection test is saved, even if it did not change.
    var canSave: Bool {
        return testStatus == .success && !didSave
    }

    init() {
        let config = ConfigurationService.shared
        self.apiUrl = config.apiUrl
        self.apiKey = config.apiKey
        self.model = config.model
        self.saved = (config.apiUrl, config.apiKey, config.model)
    }
    
    func save() {
        ConfigurationService.shared.apiUrl = apiUrl
        ConfigurationService.shared.apiKey = apiKey
        ConfigurationService.shared.model = model
        saved = (apiUrl, apiKey, model)
        didSave = true
    }

    func cancelTest() {
        task?.cancel()
        task = nil
        testID += 1
        testStatus = .unknown
        didSave = false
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
    
    @Environment(UpdaterModel.self) var updater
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
                
                Spacer()
                
                Button {
                    vm.save()
                } label: {
                    if vm.didSave {
                        Label("Saved", systemImage: "checkmark")
                    } else {
                        Text("Save")
                            .frame(minWidth: 50)
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!vm.canSave)
                .help("Save the configuration after a successful connection test")
            }
            
            Divider()
            
            VStack(alignment: .leading, spacing: 8) {
                Label("Updates", systemImage: "arrow.down.circle.fill")
                    .font(.headline)
                
                Text("Version \(updater.version)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            HStack {
                Toggle("Check Automatically", isOn: Bindable(updater).automaticallyChecksForUpdates)
                
                Spacer()
                
                Button("Check Now") {
                    updater.checkForUpdates()
                }
                .disabled(!updater.canCheckForUpdates)
            }
            
            Divider()
            
            HStack {
                Button(role: .destructive) {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Label("Exit", systemImage: "power")
                }
                
                Spacer()
                
                // Unsaved configuration edits are dropped; the update settings already apply as they change.
                if vm.isConfigured {
                    Button {
                        vm.cancelTest()
                        onClose()
                    } label: {
                        Text("Close")
                            .frame(minWidth: 50)
                    }
                    .keyboardShortcut(.cancelAction)
                }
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
        .environment(UpdaterModel(startingUpdater: false))
}
