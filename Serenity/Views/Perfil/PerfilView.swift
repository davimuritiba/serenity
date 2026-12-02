import SwiftUI
import UserNotifications

struct PerfilView: View {
    @Environment(AuthService.self) private var auth
    @Environment(ScreenTimeService.self) private var screenTime
    @Environment(ProgressoService.self) private var progresso
    @Environment(NotificacaoService.self) private var notificacoes

    @State private var confirmarSaida = false
    @State private var mostrarExclusao = false
    @State private var erroSaida: String?
    @AppStorage(Aparencia.chave) private var aparencia: Aparencia = .automatica
    /// No App Group: a tela de bloqueio (extensão) lê para mostrar ou não o botão.
    @AppStorage(PausaStore.chaveAtivada, store: AppGroup.defaults) private var pausaAtivada = true

    var body: some View {
        NavigationStack {
            Form {
                cabecalho

                if !auth.emailVerificado, let perfil = auth.perfil {
                    AvisoVerificacaoSection(
                        email: perfil.email,
                        reenviar: { try await auth.reenviarVerificacao() },
                        verificar: {
                            await auth.atualizarVerificacao()
                            return auth.emailVerificado
                        }
                    )
                }

                Section("Conta") {
                    NavigationLink {
                        AlterarNomeUsuarioView()
                    } label: {
                        Label("Alterar nome de usuário", systemImage: "at")
                    }
                    NavigationLink {
                        AlterarSenhaView()
                    } label: {
                        Label("Alterar senha", systemImage: "key")
                    }
                }
                .secaoSerenity()

                secaoNotificacoes

                Section {
                    Toggle(isOn: $pausaAtivada) {
                        Label("Pausa com intenção", systemImage: "wind")
                    }
                } footer: {
                    Text("Mostra “Preciso mesmo usar” na tela de bloqueio: você respira, diz o motivo e decide. Se liberar, o app fica livre por \(PausaStore.minutosLiberacao) minutos. Durante uma sessão de foco não há liberação.")
                }
                .secaoSerenity()

                Section {
                    Picker("Tema", selection: $aparencia) {
                        ForEach(Aparencia.allCases) { opcao in
                            Text(opcao.titulo).tag(opcao)   // segmentado mostra só texto ou só ícone
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .accessibilityLabel("Tema")
                } header: {
                    Text("Aparência")
                } footer: {
                    Text("Automática acompanha o modo claro ou escuro do iPhone.")
                }
                .secaoSerenity()

                Section("Privacidade") {
                    NavigationLink {
                        PrivacidadeView()
                    } label: {
                        Label("Seus dados e privacidade", systemImage: "hand.raised")
                    }
                    if let url = PerfilLinks.politicaPrivacidade {
                        Link(destination: url) {
                            HStack {
                                Label("Política de privacidade", systemImage: "doc.text")
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .font(.footnote)
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityHint("Abre no navegador")
                    }
                }
                .secaoSerenity()

                Section {
                    Button {
                        confirmarSaida = true
                    } label: {
                        Label("Sair", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                }
                .secaoSerenity()

                Section {
                    Button(role: .destructive) {
                        mostrarExclusao = true
                    } label: {
                        Label("Excluir conta", systemImage: "trash")
                            .foregroundStyle(.red)
                    }
                } footer: {
                    if let versao = PerfilAmbiente.versaoApp {
                        Text("Serenity \(versao)")
                            .frame(maxWidth: .infinity)
                            .padding(.top, Espaco.medio)
                    }
                }
                .secaoSerenity()
            }
            .fundoSerenity()
            .navigationTitle("Perfil")
            .confirmationDialog("Sair da conta?", isPresented: $confirmarSaida, titleVisibility: .visible) {
                Button("Sair", role: .destructive) { Task { await sair() } }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Os bloqueios, limites e sessões de foco deste iPhone serão removidos.")
            }
            .alert("Não foi possível sair", isPresented: Binding(
                get: { erroSaida != nil },
                set: { if !$0 { erroSaida = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(erroSaida ?? "")
            }
            .sheet(isPresented: $mostrarExclusao) {
                ExcluirContaView()
            }
            .task { await notificacoes.atualizarStatus() }
        }
    }

    // MARK: Seções

    private var cabecalho: some View {
        Section {
            HStack(spacing: Espaco.medio) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.marca)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(nomeExibido)
                        .font(.titulo3)
                    Text(auth.perfil?.email ?? "")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
            .padding(.vertical, Espaco.pequeno)
            .accessibilityElement(children: .combine)
        }
        .secaoSerenity()
    }

    private var nomeExibido: String {
        guard let nome = auth.perfil?.nomeUsuario, !nome.isEmpty else { return "Sua conta" }
        return nome
    }

    private var secaoNotificacoes: some View {
        Section {
            LabeledContent {
                Text(statusNotificacoes)
            } label: {
                Label("Notificações", systemImage: notificacoes.permitidas ? "bell" : "bell.slash")
            }
            if notificacoes.status == .notDetermined {
                Button("Ativar notificações") {
                    Task { await notificacoes.pedirPermissao() }
                }
            } else {
                Button("Abrir Ajustes do iPhone") { notificacoes.abrirAjustes() }
                    .accessibilityHint("Para ligar ou desligar as notificações do Serenity")
            }
        } header: {
            Text("Notificações")
        } footer: {
            Text("O Serenity avisa 5 minutos antes de um limite diário acabar e quando uma sessão de foco termina.")
        }
        .secaoSerenity()
    }

    private var statusNotificacoes: String {
        if notificacoes.permitidas { return "Ativadas" }
        return notificacoes.status == .notDetermined ? "Não configuradas" : "Desativadas"
    }

    // MARK: Ações

    /// Remove bloqueios e progresso do aparelho ANTES de sair, para não deixar apps
    /// bloqueados sem uma conta que os gerencie (nem misturar o progresso de outra conta).
    @MainActor
    private func sair() async {
        screenTime.limparTudo()
        // Envia o que a extensão registrou desde a última sincronização (até 5 s) e só então apaga.
        await progresso.encerrarSessao(uid: auth.perfil?.uid)
        do {
            try auth.sair()
        } catch {
            erroSaida = ErroAuth.de(error).localizedDescription
        }
    }
}

/// Aviso de e-mail não verificado. Recebe as ações por parâmetro para poder ser visto em #Preview
/// (o `AuthService` de preview sempre considera o e-mail verificado).
private struct AvisoVerificacaoSection: View {
    let email: String
    let reenviar: @MainActor () async throws -> Void
    let verificar: @MainActor () async -> Bool

    @State private var enviando = false
    @State private var verificando = false
    @State private var mensagem: String?
    @State private var erro: String?

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Label("Confirme seu e-mail", systemImage: "envelope.badge")
                    .font(.headline)
                Text("Enviamos um link de confirmação para \(email). Se não encontrar, olhe a caixa de spam.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)

            Button {
                Task { await reenviarEmail() }
            } label: {
                HStack {
                    Text("Reenviar e-mail")
                    Spacer()
                    if enviando { ProgressView() }
                }
            }
            .disabled(enviando || verificando)

            Button {
                Task { await checar() }
            } label: {
                HStack {
                    Text("Já confirmei")
                    Spacer()
                    if verificando { ProgressView() }
                }
            }
            .disabled(enviando || verificando)
        } footer: {
            if let erro {
                Text(erro).foregroundStyle(.red)
            } else if let mensagem {
                Text(mensagem)
            }
        }
        .secaoSerenity()
    }

    @MainActor
    private func reenviarEmail() async {
        enviando = true
        erro = nil
        mensagem = nil
        do {
            try await reenviar()
            mensagem = "E-mail reenviado. Pode levar alguns minutos para chegar."
        } catch {
            erro = ErroAuth.de(error).localizedDescription
        }
        enviando = false
    }

    @MainActor
    private func checar() async {
        verificando = true
        erro = nil
        mensagem = nil
        if !(await verificar()) {
            mensagem = "Ainda não recebemos a confirmação. Toque no link do e-mail e tente de novo."
        }
        verificando = false
    }
}

#Preview {
    PerfilView().comServicosDePreview()
}

#Preview("Aviso de e-mail") {
    Form {
        AvisoVerificacaoSection(
            email: "ana@exemplo.com",
            reenviar: { try await Task.sleep(for: .seconds(1)) },
            verificar: { false }
        )
    }
    .comServicosDePreview()
}
