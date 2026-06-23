//
//  ProofingInterfaceView.swift
//  Proof
//
//  Created by Михайло Грошевий on 09/12/2025.
//

import SwiftUI

// MARK: - ViewModel
@Observable
class ProofreadingModel {
    
    var task: URLSessionDataTask?
    var originalText: String = ""
    var proofreadText: String = ""
    var selectedGoal: ProofingGoal = .fixGrammar {
        didSet {
            showDiff = (selectedGoal == .fixGrammar)
        }
    }
    var showDiff: Bool = true
    var isLoading = false
    
    var conversationHistory: [[String: String]] = []
    var lastProofreadOriginalText: String = ""
    var hasCurrentResult: Bool = false
    var isFollowingUp: Bool = false
    var followUpText: String = ""
    
    func reset() {
        task?.cancel()
        originalText = ""
        proofreadText = ""
        conversationHistory = []
        lastProofreadOriginalText = ""
        hasCurrentResult = false
        followUpText = ""
        isLoading = false
        isFollowingUp = false
    }
    
    func runProofreading() {
        guard !originalText.isEmpty && ConfigurationService.shared.isConfigured else { return }
        
        isLoading = true
        hasCurrentResult = false
        
        conversationHistory = [
            ["role": "system", "content": selectedGoal.promptText],
            ["role": "user", "content": originalText]
        ]
        
        task = proofread(messages: conversationHistory) { [weak self] status, text in
            guard let self = self else { return }
            self.proofreadText = text
            if status {
                self.conversationHistory.append(["role": "assistant", "content": text])
                self.hasCurrentResult = true
                self.lastProofreadOriginalText = self.originalText
            }
            self.isLoading = false
        }
    }
    
    func runFollowUp() {
        guard !followUpText.isEmpty && ConfigurationService.shared.isConfigured && !conversationHistory.isEmpty else { return }
        
        isFollowingUp = true
        conversationHistory.append(["role": "user", "content": followUpText])
        
        task = proofread(messages: conversationHistory) { [weak self] status, text in
            guard let self = self else { return }
            if status {
                self.proofreadText = text
                self.conversationHistory.append(["role": "assistant", "content": text])
                self.followUpText = ""
            } else {
                self.proofreadText = text
                self.conversationHistory.removeLast()
            }
            self.isFollowingUp = false
        }
    }
}

// MARK: - View
struct ProofreadingView: View {
    
    @Binding var showSettings: Bool
    
    @State var vm = ProofreadingModel()
    @FocusState var focused

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    sectionHeader("Goal")
                    Spacer()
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
                .disabled(vm.originalText.isEmpty || vm.isLoading || vm.isFollowingUp)
                
                if vm.isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .padding(.leading, 8)
                }
            }
            
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    sectionHeader("Result")
                    Spacer()
                    Toggle("Show Diff", isOn: $vm.showDiff)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }
                
                MacEditor(
                    content: $vm.proofreadText,
                    isResult: true,
                    oldTextForDiff: vm.lastProofreadOriginalText,
                    isDiffMode: vm.showDiff
                )
                .frame(height: 150)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                )
            }
            
            if vm.hasCurrentResult {
                HStack {
                    TextField("Follow up...", text: $vm.followUpText)
                        .textFieldStyle(.roundedBorder)
                        .disabled(vm.isLoading || vm.isFollowingUp)
                        .onSubmit {
                            if !vm.isLoading && !vm.isFollowingUp {
                                vm.runFollowUp()
                            }
                        }
                    
                    if vm.isFollowingUp {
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
                    NSPasteboard.general.setString(vm.proofreadText, forType: .string)
                } label: {
                    Label("Copy Result", systemImage: "doc.on.doc")
                }
                .disabled(vm.proofreadText.isEmpty)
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
        }
    }

    return Preview()
}
