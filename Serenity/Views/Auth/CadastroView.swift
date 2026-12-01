import SwiftUI

/// Cadastro: nome de usuário, e-mail, senha e confirmação, com validação ao digitar e
/// checagem de disponibilidade do nome (debounce de 500 ms). Aberto pela LoginView, dentro
/// da NavigationStack dela. Com sucesso, a `RaizView` passa para as permissões.
struct CadastroView: View {
    private enum Campo: Hashable, CaseIterable { case nome, email, senha, confirmacao }

    private enum Disponibilidade: Equatable {
        case desconhecida, verificando, disponivel, emUso, naoVerificada
    }

    @Environment(AuthService.self) private var auth
    @Environment(\.dismiss) private var dismiss
    @State private var nome = ""
    @State private var email = ""
    @State private var senha = ""
    @State private var confirmacao = ""
    @State private var disponibilidade = Disponibilidade.desconhecida
    @State private var tocados: Set<Campo> = []
    @State private var tentouEnviar = false
    @State private var enviando = false
    @State private var errosServidor: [Campo: String] = [:]
    @State private var erroGeral: String?
    @FocusState private var foco: Campo?

    private var nomeNormalizado: String { Validacao.normalizar(nome) }
    private var emailNormalizado: String { Validacao.normalizar(email) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espaco.medio) {
                Text("Leva menos de um minuto. Seu nome de usuário é como você aparece no app.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 6) {
                    CampoComErro(titulo: "Nome de usuário", texto: $nome, tipo: .nomeUsuario,
                                 erro: erro(.nome))
                        .focused($foco, equals: .nome)
                        .submitLabel(.next)
                        .onSubmit { foco = .email }
                    statusDisponibilidade
                }

                CampoComErro(titulo: "E-mail", texto: $email, tipo: .email, erro: erro(.email))
                    .focused($foco, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { foco = .senha }

                CampoComErro(titulo: "Senha", texto: $senha, tipo: .novaSenha, erro: erro(.senha))
                    .focused($foco, equals: .senha)
                    .submitLabel(.next)
                    .onSubmit { foco = .confirmacao }

                if erro(.senha) == nil {
                    Text("Mínimo de 8 caracteres, com letras e números.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                CampoComErro(titulo: "Confirme a senha", texto: $confirmacao, tipo: .novaSenha,
                             erro: erro(.confirmacao))
                    .focused($foco, equals: .confirmacao)
                    .submitLabel(.join)
                    .onSubmit { Task { await criarConta() } }

                if let erroGeral {
                    AvisoErroFormulario(mensagem: erroGeral)
                }

                BotaoPrincipal("Criar conta", carregando: enviando) {
                    Task { await criarConta() }
                }
                .padding(.top, Espaco.pequeno)

                Label("Vamos enviar um e-mail para confirmar seu endereço.",
                      systemImage: "envelope")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                ViewThatFits {
                    HStack(spacing: 4) { textoJaTemConta; botaoEntrar }
                    VStack(spacing: 0) { textoJaTemConta; botaoEntrar }
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity)
            }
            .padding(Espaco.grande)
            .disabled(enviando)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .fundoSerenity()
        .navigationTitle("Criar conta")
        .navigationBarBackButtonHidden(enviando)
        .task(id: nomeNormalizado) { await verificarDisponibilidade(nomeNormalizado) }
        .onChange(of: nome) {
            // Nome de usuário só tem minúsculas: converte enquanto a pessoa digita.
            let minusculo = nome.lowercased()
            if minusculo != nome { nome = minusculo }
            limparErroServidor(.nome)
        }
        .onChange(of: email) { limparErroServidor(.email) }
        .onChange(of: senha) { limparErroServidor(.senha) }
        .onChange(of: confirmacao) { limparErroServidor(.confirmacao) }
        .onChange(of: foco) { antigo, _ in
            if let antigo, !texto(de: antigo).isEmpty { tocados.insert(antigo) }
        }
    }

    // MARK: - Partes

    @ViewBuilder private var statusDisponibilidade: some View {
        if erro(.nome) == nil {
            switch disponibilidade {
            case .verificando:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("Verificando disponibilidade…")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .combine)
            case .disponivel:
                Label("@\(nomeNormalizado) está disponível", systemImage: "checkmark.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(.green)
            case .naoVerificada:
                Text("Não deu para verificar agora. Vamos conferir ao criar a conta.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            case .desconhecida, .emUso:
                EmptyView()
            }
        }
    }

    private var textoJaTemConta: some View {
        Text("Já tem conta?").foregroundStyle(.secondary)
    }

    private var botaoEntrar: some View {
        Button { dismiss() } label: {
            Text("Entrar").fontWeight(.semibold).frame(minHeight: 44)
        }
    }

    // MARK: - Validação

    private func texto(de campo: Campo) -> String {
        switch campo {
        case .nome: nome
        case .email: email
        case .senha: senha
        case .confirmacao: confirmacao
        }
    }

    /// Erro de formato do campo, sem considerar se já deve aparecer.
    private func erroDeFormato(_ campo: Campo) -> String? {
        switch campo {
        case .nome:
            if nomeNormalizado.isEmpty { return "Escolha um nome de usuário." }
            return Validacao.nomeUsuario(nomeNormalizado) ? nil : ErroAuth.nomeUsuarioInvalido.textoFormulario
        case .email:
            if emailNormalizado.isEmpty { return "Digite seu e-mail." }
            return Validacao.email(emailNormalizado) ? nil : ErroAuth.emailInvalido.textoFormulario
        case .senha:
            if senha.isEmpty { return "Crie uma senha." }
            return Validacao.senha(senha) ? nil : ErroAuth.senhaFraca.textoFormulario
        case .confirmacao:
            if confirmacao.isEmpty { return "Repita a senha." }
            return confirmacao == senha ? nil : ErroAuth.senhasDiferentes.textoFormulario
        }
    }

    /// Quando mostrar o erro: depois de sair do campo ou de tocar em "Criar conta"; a partir
    /// daí ele acompanha a digitação. Alguns casos aparecem na hora, enquanto se digita.
    private func deveMostrar(_ campo: Campo) -> Bool {
        if tentouEnviar || tocados.contains(campo) { return true }
        switch campo {
        case .nome:
            // Caractere proibido ou nome longo demais: não adianta esperar.
            return nomeNormalizado.count > 20
                || nomeNormalizado.range(of: "[^a-z0-9_.]", options: .regularExpression) != nil
        case .confirmacao:
            // Já digitou tanto quanto a senha e não bate.
            return !confirmacao.isEmpty && confirmacao.count >= senha.count
        case .email, .senha:
            return false
        }
    }

    private func erro(_ campo: Campo) -> String? {
        if let doServidor = errosServidor[campo] { return doServidor }
        if campo == .nome, disponibilidade == .emUso, erroDeFormato(.nome) == nil {
            return ErroAuth.nomeUsuarioEmUso.textoFormulario
        }
        return deveMostrar(campo) ? erroDeFormato(campo) : nil
    }

    private func limparErroServidor(_ campo: Campo) {
        errosServidor[campo] = nil
        erroGeral = nil
    }

    // MARK: - Ações

    /// Roda a cada mudança do nome; `.task(id:)` cancela a checagem anterior (debounce).
    private func verificarDisponibilidade(_ nome: String) async {
        disponibilidade = .desconhecida
        guard Validacao.nomeUsuario(nome) else { return }
        try? await Task.sleep(for: .milliseconds(500))
        guard !Task.isCancelled else { return }
        disponibilidade = .verificando
        let resultado = await auth.nomeDisponivel(nome)
        guard !Task.isCancelled else { return }
        switch resultado {
        case true?: disponibilidade = .disponivel
        case false?: disponibilidade = .emUso
        case nil: disponibilidade = .naoVerificada
        }
    }

    private func criarConta() async {
        guard !enviando else { return }
        tentouEnviar = true
        erroGeral = nil
        if let primeiroInvalido = Campo.allCases.first(where: { erro($0) != nil }) {
            foco = primeiroInvalido
            if let mensagem = erro(primeiroInvalido) { anunciarErroAuth(mensagem) }
            return
        }

        foco = nil
        enviando = true
        defer { enviando = false }
        do {
            try await auth.cadastrar(nomeUsuario: nome, email: email,
                                     senha: senha, confirmacao: confirmacao)
        } catch {
            let erroAuth = ErroAuth.de(error)
            let mensagem = erroAuth.textoFormulario
            switch erroAuth {
            case .nomeUsuarioInvalido:
                errosServidor[.nome] = mensagem
            case .nomeUsuarioEmUso:
                disponibilidade = .emUso
                errosServidor[.nome] = mensagem
            case .emailInvalido, .emailEmUso:
                errosServidor[.email] = mensagem
            case .senhaFraca:
                errosServidor[.senha] = mensagem
            case .senhasDiferentes:
                errosServidor[.confirmacao] = mensagem
            default:
                erroGeral = mensagem
            }
            anunciarErroAuth(mensagem)
        }
    }
}

#Preview {
    NavigationStack {
        CadastroView()
    }
    .comServicosDePreview(estado: .deslogado)
}
