import SwiftUI

/// Botão principal da marca, largura total, com estado de carregamento.
/// Fica desabilitado enquanto `carregando` é verdadeiro (evita duplo envio).
struct BotaoPrincipal: View {
    let titulo: String
    var carregando = false
    var desabilitado = false
    let acao: () -> Void

    init(_ titulo: String, carregando: Bool = false, desabilitado: Bool = false,
         acao: @escaping () -> Void) {
        self.titulo = titulo
        self.carregando = carregando
        self.desabilitado = desabilitado
        self.acao = acao
    }

    var body: some View {
        Button(action: acao) {
            ZStack {
                Text(titulo).opacity(carregando ? 0 : 1)
                if carregando { ProgressView().tint(.textoNaMarca) }
            }
            .font(.headline)
            .foregroundStyle(.textoNaMarca)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: Raio.botao))
        .controlSize(.large)
        .disabled(carregando || desabilitado)
        .accessibilityLabel(carregando ? "\(titulo), carregando" : titulo)
    }
}

/// Versão assíncrona: cuida sozinha do estado de carregamento.
struct BotaoAssincrono: View {
    let titulo: String
    var desabilitado = false
    let acao: () async -> Void
    @State private var carregando = false

    init(_ titulo: String, desabilitado: Bool = false, acao: @escaping () async -> Void) {
        self.titulo = titulo
        self.desabilitado = desabilitado
        self.acao = acao
    }

    var body: some View {
        BotaoPrincipal(titulo, carregando: carregando, desabilitado: desabilitado) {
            Task {
                carregando = true
                await acao()
                carregando = false
            }
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        BotaoPrincipal("Focar agora") {}
        BotaoPrincipal("Entrando", carregando: true) {}
        BotaoAssincrono("Assíncrono") { try? await Task.sleep(for: .seconds(1)) }
    }
    .padding()
    .tint(.marca)
}
