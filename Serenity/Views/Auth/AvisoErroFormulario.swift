import SwiftUI

/// Erro que não pertence a um campo específico (sem internet, muitas tentativas…).
/// Usado em LoginView, CadastroView e EsqueciSenhaView.
struct AvisoErroFormulario: View {
    let mensagem: String

    var body: some View {
        Label(mensagem, systemImage: "exclamationmark.triangle.fill")
            .font(.subheadline)
            .foregroundStyle(.red)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.red.opacity(0.1), in: .rect(cornerRadius: 12))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Erro: \(mensagem)")
    }
}

extension ErroAuth {
    /// Texto para mostrar ao usuário (sempre em português).
    var textoFormulario: String { errorDescription ?? "Algo deu errado. Tente de novo." }
}

/// Lê o erro em voz alta no VoiceOver (o texto aparece longe do botão tocado).
@MainActor
func anunciarErroAuth(_ mensagem: String) {
    let texto = "Erro: \(mensagem)"
    AccessibilityNotification.Announcement(texto).post()
}

#Preview {
    AvisoErroFormulario(mensagem: ErroAuth.semInternet.textoFormulario)
        .padding()
        .comServicosDePreview(estado: .deslogado)
}
