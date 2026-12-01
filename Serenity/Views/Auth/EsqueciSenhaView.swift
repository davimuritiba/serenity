import SwiftUI

/// Sheet de "Esqueci minha senha": envia o e-mail de redefinição do Firebase.
struct EsqueciSenhaView: View {
    @Environment(AuthService.self) private var auth
    @Environment(\.dismiss) private var dismiss
    @State private var email: String
    @State private var enviando = false
    @State private var tentouEnviar = false
    @State private var erroEmail: String?
    @State private var erroGeral: String?
    @State private var enviadoPara: String?
    @ScaledMetric(relativeTo: .largeTitle) private var tamanhoIcone: CGFloat = 44

    /// `email` vem preenchido com o que já foi digitado no login.
    init(email: String = "") {
        _email = State(initialValue: email)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if let enviadoPara {
                        sucesso(enviadoPara)
                    } else {
                        formulario
                    }
                }
                .padding(Espaco.grande)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .fundoSerenity()
            .navigationTitle("Redefinir senha")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(enviadoPara == nil ? "Cancelar" : "Fechar") { dismiss() }
                        .disabled(enviando)
                }
            }
            .onChange(of: email) { erroEmail = nil; erroGeral = nil }
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(enviando)
        .sensoryFeedback(.success, trigger: enviadoPara) { _, novo in novo != nil }
    }

    // MARK: - Partes

    private var formulario: some View {
        VStack(alignment: .leading, spacing: Espaco.medio) {
            Text("Digite o e-mail da sua conta. Vamos enviar um link para você criar uma nova senha.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            CampoComErro(titulo: "E-mail", texto: $email, tipo: .email, erro: erroVisivel)
                .submitLabel(.send)
                .onSubmit { Task { await enviar() } }

            if let erroGeral {
                AvisoErroFormulario(mensagem: erroGeral)
            }

            BotaoPrincipal("Enviar link", carregando: enviando) {
                Task { await enviar() }
            }
        }
        .disabled(enviando)
    }

    private func sucesso(_ destino: String) -> some View {
        VStack(spacing: Espaco.medio) {
            Image(systemName: "envelope.badge")
                .font(.system(size: tamanhoIcone))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.marca)
                .accessibilityHidden(true)
            Text("Confira seu e-mail")
                .font(.titulo2)
                .accessibilityAddTraits(.isHeader)
            Text("Se existir uma conta com \(destino), você vai receber um link para criar uma nova senha. Se não encontrar, olhe também a caixa de spam.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            BotaoPrincipal("Voltar para o login") { dismiss() }
                .padding(.top, Espaco.pequeno)

            Button("Não recebi, enviar de novo") {
                withAnimation { self.enviadoPara = nil }
            }
            .font(.subheadline.weight(.medium))
            .frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Validação e ação

    private var erroVisivel: String? {
        if let erroEmail { return erroEmail }
        guard tentouEnviar else { return nil }
        let normalizado = Validacao.normalizar(email)
        if normalizado.isEmpty { return "Digite seu e-mail." }
        return Validacao.email(normalizado) ? nil : ErroAuth.emailInvalido.textoFormulario
    }

    private func enviar() async {
        guard !enviando else { return }
        tentouEnviar = true
        erroGeral = nil
        if let erro = erroVisivel {
            anunciarErroAuth(erro)
            return
        }

        enviando = true
        defer { enviando = false }
        do {
            try await auth.redefinirSenha(email: email)
            withAnimation { enviadoPara = Validacao.normalizar(email) }
        } catch {
            let erroAuth = ErroAuth.de(error)
            if erroAuth == .emailInvalido {
                erroEmail = erroAuth.textoFormulario
            } else {
                erroGeral = erroAuth.textoFormulario
            }
            anunciarErroAuth(erroAuth.textoFormulario)
        }
    }
}

#Preview {
    Text("Login")
        .sheet(isPresented: .constant(true)) {
            EsqueciSenhaView(email: "ana@exemplo.com")
        }
        .comServicosDePreview(estado: .deslogado)
}
