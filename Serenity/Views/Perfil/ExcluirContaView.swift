import SwiftUI

/// Apresentada em sheet a partir do Perfil. Pede a senha e uma confirmação final.
struct ExcluirContaView: View {
    @Environment(AuthService.self) private var auth
    @Environment(ScreenTimeService.self) private var screenTime
    @Environment(ProgressoService.self) private var progresso
    @Environment(\.dismiss) private var dismiss

    @State private var senha = ""
    @State private var erroSenha: String?
    @State private var erroGeral: String?
    @State private var confirmar = false
    @State private var excluindo = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Espaco.grande) {
                    VStack(alignment: .leading, spacing: Espaco.pequeno) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundStyle(.red)
                            .accessibilityHidden(true)
                        Text("Excluir sua conta")
                            .font(.titulo2)
                        Text("Isso não pode ser desfeito. Ao excluir, o Serenity apaga:")
                            .foregroundStyle(.secondary)
                    }

                    Card {
                        VStack(alignment: .leading, spacing: Espaco.medio) {
                            item("Seu perfil, e-mail e nome de usuário", simbolo: "person.crop.circle.badge.xmark")
                            item("Seu progresso guardado na nuvem", simbolo: "chart.bar")
                            item("Os bloqueios, limites e sessões de foco deste iPhone", simbolo: "lock.open")
                        }
                    }

                    CampoComErro(titulo: "Sua senha", texto: $senha, tipo: .senha, erro: erroSenha)
                        .disabled(excluindo)
                    Text("Por segurança, confirme com a senha da sua conta.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    if let erroGeral {
                        Label(erroGeral, systemImage: "exclamationmark.circle")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }

                    BotaoPrincipal("Excluir conta", carregando: excluindo, desabilitado: senha.isEmpty) {
                        confirmar = true
                    }
                    .tint(.red)
                }
                .padding(Espaco.medio)
            }
            .fundoSerenity()
            .navigationTitle("Excluir conta")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                        .disabled(excluindo)
                }
            }
            .interactiveDismissDisabled(excluindo)
            .onChange(of: senha) { erroSenha = nil }
            .confirmationDialog("Excluir a conta para sempre?", isPresented: $confirmar,
                                titleVisibility: .visible) {
                Button("Excluir conta", role: .destructive) {
                    Task { await excluir() }
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Seu perfil, seu progresso e os bloqueios deste iPhone serão apagados.")
            }
        }
    }

    private func item(_ texto: String, simbolo: String) -> some View {
        Label {
            Text(texto)
        } icon: {
            Image(systemName: simbolo).foregroundStyle(.red)
        }
    }

    @MainActor
    private func excluir() async {
        // Pega os serviços antes do await: quando a conta some, a raiz troca de tela e esta
        // view sai da hierarquia (ler @Environment depois disso não é seguro).
        let screenTime = screenTime
        let progresso = progresso
        excluindo = true
        erroSenha = nil
        erroGeral = nil
        do {
            try await auth.excluirConta(senha: senha)
            screenTime.limparTudo()
            progresso.limparLocal()
        } catch {
            let erro = ErroAuth.de(error)
            if erro == .credenciaisInvalidas {
                erroSenha = "Senha incorreta."
            } else {
                erroGeral = erro.localizedDescription
            }
        }
        excluindo = false
    }
}

#Preview {
    Text("Perfil")
        .sheet(isPresented: .constant(true)) { ExcluirContaView() }
        .comServicosDePreview()
}
