import SwiftUI

struct AlterarSenhaView: View {
    @Environment(AuthService.self) private var auth
    @Environment(\.dismiss) private var dismiss

    @State private var atual = ""
    @State private var nova = ""
    @State private var confirmacao = ""
    @State private var erroAtual: String?
    @State private var erroGeral: String?
    @State private var alterada = false

    private var erroNova: String? {
        guard !nova.isEmpty else { return nil }
        if !Validacao.senha(nova) { return ErroAuth.senhaFraca.localizedDescription }
        if nova == atual { return "A nova senha precisa ser diferente da atual." }
        return nil
    }

    private var erroConfirmacao: String? {
        guard !confirmacao.isEmpty, confirmacao != nova else { return nil }
        return ErroAuth.senhasDiferentes.localizedDescription
    }

    private var podeSalvar: Bool {
        !atual.isEmpty && !nova.isEmpty && erroNova == nil && nova == confirmacao
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espaco.grande) {
                Text("A nova senha precisa ter pelo menos 8 caracteres, com letras e números.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                CampoComErro(titulo: "Senha atual", texto: $atual, tipo: .senha, erro: erroAtual)
                CampoComErro(titulo: "Nova senha", texto: $nova, tipo: .novaSenha, erro: erroNova)
                CampoComErro(titulo: "Confirme a nova senha", texto: $confirmacao,
                             tipo: .novaSenha, erro: erroConfirmacao)

                if let erroGeral {
                    Label(erroGeral, systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                BotaoAssincrono("Alterar senha", desabilitado: !podeSalvar) { await salvar() }
            }
            .padding(Espaco.medio)
        }
        .fundoSerenity()
        .navigationTitle("Alterar senha")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: atual) { erroAtual = nil }
        .sensoryFeedback(.success, trigger: alterada) { _, novo in novo }
        .alert("Senha alterada", isPresented: $alterada) {
            Button("OK") { dismiss() }
        } message: {
            Text("Use a nova senha da próxima vez que entrar.")
        }
    }

    @MainActor
    private func salvar() async {
        erroAtual = nil
        erroGeral = nil
        do {
            try await auth.alterarSenha(atual: atual, nova: nova, confirmacao: confirmacao)
            atual = ""
            nova = ""
            confirmacao = ""
            alterada = true
        } catch {
            let erro = ErroAuth.de(error)
            if erro == .credenciaisInvalidas {
                erroAtual = "Senha atual incorreta."
            } else {
                erroGeral = erro.localizedDescription
            }
        }
    }
}

#Preview {
    NavigationStack { AlterarSenhaView() }
        .comServicosDePreview()
}
