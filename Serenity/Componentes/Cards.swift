import SwiftUI

/// Card de fundo suave, usado em Início, Progresso e Perfil.
struct Card<Conteudo: View>: View {
    @ViewBuilder var conteudo: Conteudo

    var body: some View {
        conteudo
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Espaco.medio)
            .background(.superficie, in: .rect(cornerRadius: Raio.card))
    }
}

/// Número grande com rótulo (sequência, minutos de foco, sessões).
struct CardMetrica: View {
    let titulo: String
    let valor: String
    var simbolo: String?
    var cor: Color = .marca

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 4) {
                if let simbolo {
                    Image(systemName: simbolo).foregroundStyle(cor).font(.title3)
                }
                Text(valor).font(.numero).monospacedDigit()
                Text(titulo).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Aviso exibido nas telas de bloqueio quando falta a autorização do Tempo de Uso.
struct AvisoAutorizacaoView: View {
    @Environment(ScreenTimeService.self) private var screenTime

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Espaco.pequeno) {
                Label("Tempo de Uso não autorizado", systemImage: "exclamationmark.shield")
                    .font(.headline)
                Text("Sem essa permissão o Serenity não consegue bloquear apps. Toque em “Tentar novamente”. Se nada aparecer, ative em Ajustes → Tempo de Uso.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                BotaoAssincrono("Tentar novamente") { await screenTime.pedirAutorizacao() }
            }
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        HStack {
            CardMetrica(titulo: "dias seguidos", valor: "4", simbolo: "flame", cor: .sequencia)
            CardMetrica(titulo: "min de foco", valor: "95", simbolo: "timer")
        }
        AvisoAutorizacaoView()
    }
    .padding()
    .fundoSerenity()
    .comServicosDePreview()
}
