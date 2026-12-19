//
//  ProofreadingView.swift
//  ProofReader
//
//  Created by Михайло Грошевий on 09/12/2025.
//

import SwiftUI

// MARK: - ViewModel
@Observable
class ProofreadingModel {
    
    var originalText: String = ""
    var followUpText: String = ""
    var selectedGoal: ProofingGoal = .fixGrammar
    var showDiff: Bool = true
    var isLoading = false
    
    private(set) var errorMessage: String?
    
    private(set) var sentText: String = ""
    
    private(set) var history: [[String: String]] = []
    
    private var task: URLSessionDataTask?
    private var requestID = 0
    
    var resultText: String {
        return history.last?["content"] ?? ""
    }
    
    var hasResult: Bool {
        return !resultText.isEmpty
    }
    
    var isDiffShown: Bool {
        return selectedGoal.showsDiff && showDiff && hasResult
    }
    
    func reset() {
        start("")
    }
    
    func runProofreading() {
        start(originalText)
    }
    
    func runFollowUp() {
        guard !followUpText.isEmpty && !isLoading && !history.isEmpty else { return }
        send(history + [["role": "user", "content": followUpText]])
    }
    
    private func start(_ text: String) {
        cancel()
        originalText = text
        sentText = text
        followUpText = ""
        history = []
        errorMessage = nil
        
        guard !text.isEmpty && ConfigurationService.shared.isConfigured else { return }
        send(selectedGoal.messages(for: text))
    }
    
    private func cancel() {
        task?.cancel()
        task = nil
        requestID += 1
        isLoading = false
    }
    
    private func send(_ messages: [[String: String]]) {
        cancel()
        let id = requestID
        isLoading = true
        errorMessage = nil
        
        task = proofread(messages: messages) { [weak self] success, text in
            DispatchQueue.main.async {
                guard let self = self, self.requestID == id else { return }
                self.task = nil
                self.isLoading = false
                
                if success {
                    self.history = messages + [["role": "assistant", "content": text]]
                    self.followUpText = ""
                } else {
                    self.errorMessage = text
                }
            }
        }
    }
}

// MARK: - View
struct ProofreadingView: View {
    
    @Binding var showSettings: Bool
    
    @Environment(UpdaterModel.self) var updater
    @State var vm = ProofreadingModel()
    @FocusState var focused

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    sectionHeader("Goal")
                    Spacer()
                    if updater.isUpdateAvailable {
                        Button {
                            updater.checkForUpdates()
                        } label: {
                            Label("Update Available", systemImage: "arrow.down.circle.fill")
                                .font(.caption)
                        }
                        .buttonStyle(.borderless)
                        .help("Install the new version of ProofReader")
                    }
                    Button(action: {
                        showSettings = true
                    }) {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Settings")
                }
                
                Picker(String(""), selection: $vm.selectedGoal) {
                    ForEach(ProofingGoal.allCases) { goal in
                        Text(goal.title).tag(goal)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 200)
            }
            
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    sectionHeader("Original Text")
                    Spacer()
                    Button(role: .destructive) {
                        vm.reset()
                    } label: {
                        Label("Clear", systemImage: "trash")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(.borderless)
                    .help("Clear all text")
                }
                
                MacEditor(content: $vm.originalText, isResult: false)
                    .frame(height: 150)
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                    )
                    .focused($focused)
                    .onAppear {
                        DispatchQueue.main.async {
                            focused = true
                        }
                    }
            }
            
            HStack {
                Button {
                    vm.runProofreading()
                } label: {
                    Label("Run Proofreading", systemImage: "wand.and.stars")
                }
                .buttonStyle(.borderedProminent)
                .disabled(vm.originalText.isEmpty || vm.isLoading)
                
                if vm.isLoading && !vm.hasResult {
                    ProgressView()
                        .controlSize(.small)
                        .padding(.leading, 8)
                }
            }
            
            if let error = vm.errorMessage {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Could not get a response from the API.")
                    Text(verbatim: error)
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
            }
            
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    sectionHeader("Result")
                    Spacer()
                    Toggle("Show Diff", isOn: $vm.showDiff)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .opacity(vm.selectedGoal.showsDiff ? 1 : 0)
                        .disabled(!vm.selectedGoal.showsDiff)
                }
                
                MacEditor(
                    content: .constant(vm.resultText),
                    isResult: true,
                    oldTextForDiff: vm.sentText,
                    isDiffMode: vm.isDiffShown
                )
                .frame(height: 150)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                )
            }
            
            if vm.hasResult {
                HStack {
                    TextField("Follow up...", text: $vm.followUpText)
                        .textFieldStyle(.roundedBorder)
                        .disabled(vm.isLoading)
                        .onSubmit {
                            vm.runFollowUp()
                        }
                    
                    if vm.isLoading {
                        ProgressView()
                            .controlSize(.small)
                            .padding(.horizontal, 4)
                    } else {
                        Button {
                            vm.runFollowUp()
                        } label: {
                            Image(systemName: "paperplane.fill")
                        }
                        .buttonStyle(.plain)
                        .disabled(vm.followUpText.isEmpty || vm.isLoading)
                    }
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
                
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(vm.resultText, forType: .string)
                } label: {
                    Label("Copy Result", systemImage: "doc.on.doc")
                }
                .keyboardShortcut("c", modifiers: [.command, .option])
                .disabled(!vm.hasResult)
            }
        }
        .padding(20)
    }
}

// MARK: - UI Helpers
@ViewBuilder
func sectionHeader(_ title: LocalizedStringKey) -> some View {
    Text(title)
        .font(.headline)
        .foregroundStyle(.secondary)
}

// MARK: - Preview
#Preview {
    struct Preview: View {
        
        @State var show = false

        var body: some View {
            ProofreadingView(showSettings: $show)
                .frame(width: 400)
                .environment(UpdaterModel(startingUpdater: false))
        }
    }

    return Preview()
}
