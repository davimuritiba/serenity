import SwiftUI

struct AlterarNomeUsuarioView: View {
    @Environment(AuthService.self) private var auth
    @Environment(\.dismiss) private var dismiss

    @State private var nome = ""
    @State private var preenchido = false
    @State private var erroServidor: String?
    /// `nil` = ainda não checado ou não deu para checar (ex.: sem internet).
    @State private var disponivel: Bool?
    @State private var verificando = false
    @State private var salvo = false

    private var atual: String { auth.perfil?.nomeUsuario ?? "" }
    private var normalizado: String { Validacao.normalizar(nome) }
    private var valido: Bool { Validacao.nomeUsuario(normalizado) }
    private var mudou: Bool { normalizado != atual }
    private var podeSalvar: Bool { valido && mudou && disponivel != false }

    private var erroCampo: String? {
        if let erroServidor { return erroServidor }
        if !nome.isEmpty && !valido { return ErroAuth.nomeUsuarioInvalido.localizedDescription }
        if mudou && disponivel == false { return ErroAuth.nomeUsuarioEmUso.localizedDescription }
        return nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espaco.grande) {
                Text("Use de 3 a 20 caracteres: letras minúsculas, números, _ ou .")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: Espaco.pequeno) {
                    CampoComErro(titulo: "Nome de usuário", texto: $nome,
                                 tipo: .nomeUsuario, erro: erroCampo)
                    disponibilidade
                }

                BotaoAssincrono("Salvar", desabilitado: !podeSalvar) { await salvar() }
            }
            .padding(Espaco.medio)
        }
        .fundoSerenity()
        .navigationTitle("Nome de usuário")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !preenchido else { return }
            nome = atual
            preenchido = true
        }
        .onChange(of: nome) { erroServidor = nil }
        .task(id: normalizado) { await checarDisponibilidade() }
        .sensoryFeedback(.success, trigger: salvo)
    }

    @ViewBuilder private var disponibilidade: some View {
        if verificando {
            HStack(spacing: Espaco.pequeno) {
                ProgressView()
                Text("Verificando disponibilidade…")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        } else if erroCampo == nil, valido, mudou, disponivel == true {
            Label("Disponível", systemImage: "checkmark.circle")
                .font(.footnote)
                .foregroundStyle(.marca)
        }
    }

    /// Checagem ao digitar, com espera de ~500 ms (o `.task(id:)` cancela a anterior).
    @MainActor
    private func checarDisponibilidade() async {
        disponivel = nil
        guard valido, mudou, !PerfilAmbiente.emPreview else { return }
        do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
        let alvo = normalizado
        verificando = true
        let resultado = await auth.nomeDisponivel(alvo)
        verificando = false
        if !Task.isCancelled { disponivel = resultado }
    }

    @MainActor
    private func salvar() async {
        erroServidor = nil
        do {
            try await auth.alterarNomeUsuario(normalizado)
            salvo = true
            dismiss()
        } catch {
            erroServidor = ErroAuth.de(error).localizedDescription
        }
    }
}

#Preview {
    NavigationStack { AlterarNomeUsuarioView() }
        .comServicosDePreview()
}
