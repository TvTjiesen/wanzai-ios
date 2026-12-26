import SwiftUI
import WanzaiCore

struct LoginSheetView: View {
    @Environment(AppGraph.self) private var graph
    @Environment(\.dismiss) private var dismiss

    @State private var account = ""
    @State private var password = ""
    @State private var submitting = false
    @State private var statusMessage: String?
    @State private var diagnosticChain: [String] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("学号 / 工号", text: $account)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.asciiCapable)
                    SecureField("统一身份认证密码", text: $password)
                } header: {
                    Text("城院统一认证 (CAS)")
                } footer: {
                    Text("密码仅在本次 AES-128-ECB 加密提交过程中使用，永不写入日志；会话令牌与 Cookie 成对保存在 iOS Keychain（AfterFirstUnlockThisDeviceOnly）。")
                }

                Section {
                    Button {
                        submit()
                    } label: {
                        HStack {
                            Spacer()
                            if submitting {
                                ProgressView().padding(.trailing, 6)
                            }
                            Text(submitting ? "认证中…" : "登录门户")
                                .fontWeight(.semibold)
                            Spacer()
                        }
                    }
                    .disabled(submitting || account.trimmingCharacters(in: .whitespaces).isEmpty || password.isEmpty)
                }

                if let statusMessage {
                    Section("状态反馈") {
                        Text(statusMessage)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        ForEach(diagnosticChain, id: \.self) { hop in
                            Text(hop)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
            .navigationTitle("统一认证登录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func submit() {
        let trimmedAccount = account.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawPassword = password
        password = ""
        submitting = true
        statusMessage = nil
        diagnosticChain = []
        Task { @MainActor in
            defer { submitting = false }
            do {
                let result = try await graph.loginPortal(account: trimmedAccount, password: rawPassword)
                WanzaiHaptics.success()
                statusMessage = "登录成功（探针：\(result.probeName)，跳数：\(result.chain.count)）"
                dismiss()
            } catch let error as HzcuError {
                switch error {
                case .authenticationRejected:
                    statusMessage = "账号或密码被拒绝，已停止自动重试以防锁号，请核对后重试。"
                case let .tokenSourceUnverified(chain):
                    statusMessage = "认证流程已完成，但尚未匹配到门户 token 来源；请保留下方脱敏跳转摘要排查。"
                    diagnosticChain = chain
                default:
                    statusMessage = error.userText
                }
            } catch {
                statusMessage = "请求失败，请检查校园网或网络状态。"
            }
        }
    }
}
