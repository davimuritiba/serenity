import SwiftUI

/// Campo de formulário com rótulo e mensagem de erro abaixo (em português).
/// Para senha, use `tipo: .senha` ou `.novaSenha` (mostra botão de mostrar/ocultar).
struct CampoComErro: View {
    enum Tipo { case texto, email, nomeUsuario, senha, novaSenha }

    let titulo: String
    @Binding var texto: String
    var tipo: Tipo = .texto
    var erro: String?
    @State private var mostrarSenha = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titulo).font(.subheadline.weight(.medium))
            HStack {
                campo
                if ehSenha {
                    Button {
                        mostrarSenha.toggle()
                    } label: {
                        Image(systemName: mostrarSenha ? "eye.slash" : "eye")
                            .frame(width: 44, height: 44)
                    }
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(mostrarSenha ? "Ocultar senha" : "Mostrar senha")
                }
            }
            .padding(.leading, 12)
            .frame(minHeight: 44)
            .background(.superficie, in: .rect(cornerRadius: Raio.campo))
            .overlay {
                RoundedRectangle(cornerRadius: Raio.campo)
                    .strokeBorder(erro == nil ? Color.clear : Color.red, lineWidth: 1)
            }
            if let erro {
                Text(erro)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Erro: \(erro)")
            }
        }
    }

    private var ehSenha: Bool { tipo == .senha || tipo == .novaSenha }

    @ViewBuilder private var campo: some View {
        switch tipo {
        case .senha, .novaSenha:
            Group {
                if mostrarSenha { TextField(titulo, text: $texto) } else { SecureField(titulo, text: $texto) }
            }
            .textContentType(tipo == .senha ? .password : .newPassword)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        case .email:
            TextField(titulo, text: $texto)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .nomeUsuario:
            TextField(titulo, text: $texto)
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .texto:
            TextField(titulo, text: $texto)
        }
    }
}

#Preview {
    @Previewable @State var email = "ana@exemplo.com"
    @Previewable @State var senha = ""
    VStack(spacing: 16) {
        CampoComErro(titulo: "E-mail", texto: $email, tipo: .email)
        CampoComErro(titulo: "Senha", texto: $senha, tipo: .novaSenha,
                     erro: "A senha precisa ter 8 caracteres, com letras e números.")
    }
    .padding()
}
