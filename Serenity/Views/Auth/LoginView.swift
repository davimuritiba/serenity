import SwiftUI

/// Entrar com e-mail e senha. "Esqueci minha senha" abre um sheet e "Criar conta" leva ao
/// cadastro dentro desta NavigationStack. Com sucesso, a `RaizView` troca de tela sozinha.
struct LoginView: View {
    private enum Campo: Hashable { case email, senha }

    @Environment(AuthService.self) private var auth
    @State private var email = ""
    @State private var senha = ""
    @State private var enviando = false
    @State private var tentouEnviar = false
    @State private var emailTocado = false
    @State private var errosServidor: [Campo: String] = [:]
    @State private var erroGeral: String?
    @State private var mostrarEsqueciSenha = false
    @FocusState private var foco: Campo?
    @ScaledMetric(relativeTo: .largeTitle) private var tamanhoLogo: CGFloat = 44

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Espaco.grande) {
                    cabecalho
                    formulario
                    rodape
                }
                .padding(Espaco.grande)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .fundoSerenity()
            .sheet(isPresented: $mostrarEsqueciSenha) {
                EsqueciSenhaView(email: email)
            }
            .onChange(of: email) { errosServidor[.email] = nil; erroGeral = nil }
            .onChange(of: senha) { errosServidor[.senha] = nil; erroGeral = nil }
            .onChange(of: foco) { antigo, _ in
                if antigo == .email, !email.isEmpty { emailTocado = true }
            }
        }
    }

    // MARK: - Partes

    private var cabecalho: some View {
        VStack(spacing: Espaco.pequeno) {
            Image(systemName: "leaf.fill")
                .font(.system(size: tamanhoLogo))
                .foregroundStyle(.marca)
                .accessibilityHidden(true)
            Text("Serenity")
                .font(.tituloGrande)
                .accessibilityAddTraits(.isHeader)
            Text("Que bom ter você aqui.")
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(.top, Espaco.grande)
    }

    private var formulario: some View {
        VStack(alignment: .leading, spacing: Espaco.medio) {
            CampoComErro(titulo: "E-mail", texto: $email, tipo: .email, erro: erro(.email))
                .focused($foco, equals: .email)
                .submitLabel(.next)
                .onSubmit { foco = .senha }

            CampoComErro(titulo: "Senha", texto: $senha, tipo: .senha, erro: erro(.senha))
                .focused($foco, equals: .senha)
                .submitLabel(.go)
                .onSubmit { Task { await entrar() } }

            HStack {
                Spacer()
                Button("Esqueci minha senha") { mostrarEsqueciSenha = true }
                    .font(.subheadline.weight(.medium))
                    .frame(minHeight: 44)
            }

            if let erroGeral {
                AvisoErroFormulario(mensagem: erroGeral)
            }

            BotaoPrincipal("Entrar", carregando: enviando) {
                Task { await entrar() }
            }
        }
        .disabled(enviando)
    }

    private var rodape: some View {
        ViewThatFits {
            HStack(spacing: 4) { textoRodape; linkCriarConta }
            VStack(spacing: 0) { textoRodape; linkCriarConta }
        }
        .font(.subheadline)
        .disabled(enviando)
    }

    private var textoRodape: some View {
        Text("Ainda não tem conta?").foregroundStyle(.secondary)
    }

    private var linkCriarConta: some View {
        NavigationLink {
            CadastroView()
        } label: {
            Text("Criar conta").fontWeight(.semibold)
                .frame(minHeight: 44)
        }
    }

    // MARK: - Validação

    /// Erro do servidor tem prioridade; o de formato aparece depois de sair do campo ou
    /// de tocar em "Entrar", e daí em diante acompanha a digitação.
    private func erro(_ campo: Campo) -> String? {
        if let doServidor = errosServidor[campo] { return doServidor }
        switch campo {
        case .email:
            guard tentouEnviar || emailTocado else { return nil }
            let normalizado = Validacao.normalizar(email)
            if normalizado.isEmpty { return "Digite seu e-mail." }
            return Validacao.email(normalizado) ? nil : ErroAuth.emailInvalido.textoFormulario
        case .senha:
            guard tentouEnviar else { return nil }
            return senha.isEmpty ? "Digite sua senha." : nil
        }
    }

    // MARK: - Ação

    private func entrar() async {
        guard !enviando else { return }
        tentouEnviar = true
        erroGeral = nil
        if let primeiroInvalido = [Campo.email, .senha].first(where: { erro($0) != nil }) {
            foco = primeiroInvalido
            if let mensagem = erro(primeiroInvalido) { anunciarErroAuth(mensagem) }
            return
        }

        foco = nil
        enviando = true
        defer { enviando = false }
        do {
            try await auth.entrar(email: email, senha: senha)
        } catch {
            let erroAuth = ErroAuth.de(error)
            let mensagem = erroAuth.textoFormulario
            switch erroAuth {
            case .emailInvalido:
                errosServidor[.email] = mensagem
            case .credenciaisInvalidas:
                errosServidor[.senha] = mensagem
            default:
                erroGeral = mensagem
            }
            anunciarErroAuth(mensagem)
        }
    }
}

#Preview {
    LoginView().comServicosDePreview(estado: .deslogado)
}
