import SwiftUI

/// 用 Email 和密碼登入或註冊。刪除帳號前的重新驗證也用這個畫面，這時信箱固定、不能註冊。
struct EmailSignInView: View {
    /// 不是 nil 時代表重新驗證，內容是目前帳號的信箱（示範帳號沒有信箱，會是空字串）
    var reauthenticatingEmail: String?
    let onSubmit: (SignInCredential) -> Void

    private enum Mode: Hashable {
        case signIn, create
    }

    private enum Field: Hashable {
        case email, password
    }

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var mode = Mode.signIn
    @State private var email = ""
    @State private var password = ""
    @State private var isSendingReset = false
    @State private var isShowingResetSent = false
    @State private var errorMessage: String?
    @FocusState private var focusedField: Field?

    private var form: EmailSignInForm {
        EmailSignInForm(email: email, password: password, createsAccount: mode == .create)
    }

    /// 重新驗證時信箱已經知道，不讓使用者改
    private var isEmailFixed: Bool {
        reauthenticatingEmail?.isEmpty == false
    }

    var body: some View {
        NavigationStack {
            Form {
                if reauthenticatingEmail == nil {
                    Picker("login.email.mode", selection: $mode) {
                        Text("login.email.signIn").tag(Mode.signIn)
                        Text("login.email.create").tag(Mode.create)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    TextField("login.email.address", text: $email)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .password }
                        .disabled(isEmailFixed)
                        .accessibilityIdentifier("email.address")
                    SecureField("login.email.password", text: $password)
                        .textContentType(mode == .create ? .newPassword : .password)
                        .focused($focusedField, equals: .password)
                        .submitLabel(.go)
                        .onSubmit(submit)
                        .accessibilityIdentifier("email.password")
                } footer: {
                    if mode == .create {
                        Text("login.email.password.hint")
                    }
                }

                Section {
                    Button(action: submit) {
                        Text(mode == .create ? "login.email.create" : "login.email.signIn")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!form.isValid)
                    .accessibilityIdentifier("email.submit")

                    if mode == .signIn {
                        Button("login.email.forgot", action: sendReset)
                            .frame(maxWidth: .infinity)
                            .disabled(!form.isEmailValid || isSendingReset)
                    }
                }
            }
            .navigationTitle("login.email")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
            }
            .alert("login.email.reset.title", isPresented: $isShowingResetSent) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text("login.email.reset.message")
            }
            .alert("common.error", isPresented: $errorMessage.isPresent) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .onAppear {
                if let reauthenticatingEmail, isEmailFixed {
                    email = reauthenticatingEmail
                    focusedField = .password
                } else {
                    focusedField = .email
                }
            }
        }
    }

    private func submit() {
        guard form.isValid else { return }
        onSubmit(form.credential)
    }

    private func sendReset() {
        isSendingReset = true
        Task {
            defer { isSendingReset = false }
            do {
                try await environment.auth.sendPasswordReset(to: form.trimmedEmail)
                isShowingResetSent = true
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// Email 登入表單的檢查，和畫面分開方便測試
struct EmailSignInForm {
    /// Firebase 規定密碼至少 6 個字元
    static let minimumPasswordLength = 6

    var email: String
    var password: String
    var createsAccount: Bool

    var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 只擋明顯的錯誤，信箱是否真的能用由 Firebase 判斷
    var isEmailValid: Bool {
        trimmedEmail.wholeMatch(of: /[^@\s]+@[^@\s]+\.[^@\s.]+/) != nil
    }

    var isValid: Bool {
        // 登入時不檢查長度，讓 Firebase 回報「信箱或密碼錯誤」
        isEmailValid && (createsAccount ? password.count >= Self.minimumPasswordLength : !password.isEmpty)
    }

    var credential: SignInCredential {
        .email(address: trimmedEmail, password: password, createsAccount: createsAccount)
    }
}

#Preview {
    EmailSignInView { _ in }
        .environment(AppEnvironment.mock())
}
