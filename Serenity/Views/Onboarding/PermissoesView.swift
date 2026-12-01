import SwiftUI
import UserNotifications

/// Explica o Tempo de Uso e as notificações ANTES dos pedidos do sistema.
/// Ao terminar grava `permissoesVistas`; se o Tempo de Uso for autorizado a `RaizView`
/// já passa para o app principal. Se for negado, a pessoa pode tentar de novo ou seguir
/// sem bloqueios (as telas de bloqueio mostram `AvisoAutorizacaoView` depois).
struct PermissoesView: View {
    @Environment(ScreenTimeService.self) private var screenTime
    @Environment(NotificacaoService.self) private var notificacoes
    @AppStorage("permissoesVistas") private var permissoesVistas = false
    @State private var pedindo = false
    @State private var tempoDeUsoNegado: Bool

    /// `mostrarNegado` só existe para o #Preview do estado de recusa.
    init(mostrarNegado: Bool = false) {
        _tempoDeUsoNegado = State(initialValue: mostrarNegado)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espaco.grande) {
                if tempoDeUsoNegado {
                    conteudoNegado
                } else {
                    conteudoExplicacao
                }
                if notificacoes.status == .denied {
                    avisoNotificacoesNegadas
                }
            }
            .padding(Espaco.grande)
        }
        .scrollBounceBehavior(.basedOnSize)
        .fundoSerenity()
        .safeAreaInset(edge: .bottom) { botoes }
        .task { await notificacoes.atualizarStatus() }
    }

    // MARK: - Conteúdo

    private var conteudoExplicacao: some View {
        VStack(alignment: .leading, spacing: Espaco.grande) {
            VStack(alignment: .leading, spacing: Espaco.pequeno) {
                Text("Duas permissões rápidas")
                    .font(.tituloGrande)
                    .accessibilityAddTraits(.isHeader)
                Text("Para o Serenity cuidar das suas distrações, ele precisa da sua autorização. Você continua no controle e pode mudar isso quando quiser.")
                    .foregroundStyle(.secondary)
            }

            ItemPermissao(simbolo: "hourglass",
                          titulo: "Tempo de Uso",
                          texto: "Permite bloquear os apps e sites que você escolher, nos horários e limites que você definir. O que você usa em cada app fica só no seu iPhone.")

            ItemPermissao(simbolo: "bell.badge",
                          titulo: "Notificações",
                          texto: "Para avisar 5 minutos antes de um limite acabar e quando uma sessão de foco terminar. Nada de propaganda.")

            Label("Em seguida o iPhone vai pedir sua confirmação para cada uma.",
                  systemImage: "info.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var conteudoNegado: some View {
        VStack(alignment: .leading, spacing: Espaco.grande) {
            VStack(alignment: .leading, spacing: Espaco.pequeno) {
                Image(systemName: "exclamationmark.shield")
                    .font(.largeTitle)
                    .foregroundStyle(.marca)
                    .accessibilityHidden(true)
                Text("Tempo de Uso não autorizado")
                    .font(.titulo)
                    .accessibilityAddTraits(.isHeader)
                Text("Sem essa permissão o Serenity não consegue bloquear apps. Tudo bem, você pode tentar de novo agora ou depois.")
                    .foregroundStyle(.secondary)
            }

            Card {
                VStack(alignment: .leading, spacing: Espaco.pequeno) {
                    Text("Como autorizar").font(.secao)
                    Text("1. Toque em “Tentar novamente” e escolha “Continuar” no aviso do iPhone.")
                    Text("2. Se o aviso não aparecer, abra Ajustes → Tempo de Uso e confira se ele está ativado.")
                    Text("3. Volte ao Serenity e toque em “Tentar novamente”.")
                }
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            }

            Text("Se seguir sem autorizar, as abas Início e Regras vão mostrar um botão para tentar de novo.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var avisoNotificacoesNegadas: some View {
        Card {
            VStack(alignment: .leading, spacing: Espaco.pequeno) {
                Label("Notificações desativadas", systemImage: "bell.slash")
                    .font(.headline)
                Text("Sem elas você não recebe o aviso de 5 minutos antes do limite. Dá para ativar nos Ajustes do iPhone.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Abrir Ajustes") { notificacoes.abrirAjustes() }
                    .frame(minHeight: 44)
            }
        }
    }

    private var botoes: some View {
        VStack(spacing: Espaco.pequeno) {
            BotaoPrincipal(tempoDeUsoNegado ? "Tentar novamente" : "Continuar",
                           carregando: pedindo) {
                Task { await pedirPermissoes() }
            }
            if tempoDeUsoNegado {
                Button("Continuar sem bloquear por enquanto") {
                    permissoesVistas = true
                }
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 44)
                .disabled(pedindo)
            }
        }
        .padding(.horizontal, Espaco.grande)
        .padding(.vertical, Espaco.medio)
        .background(.bar)
    }

    // MARK: - Ações

    private func pedirPermissoes() async {
        pedindo = true
        defer { pedindo = false }
        // Notificações primeiro: quando o Tempo de Uso é autorizado a RaizView troca de tela na hora.
        if notificacoes.status == .notDetermined {
            await notificacoes.pedirPermissao()
        }
        await screenTime.pedirAutorizacao()
        if screenTime.autorizado {
            permissoesVistas = true
        } else {
            withAnimation { tempoDeUsoNegado = true }
            AccessibilityNotification.Announcement("Tempo de Uso não autorizado").post()
        }
    }
}

private struct ItemPermissao: View {
    let simbolo: String
    let titulo: String
    let texto: String

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: Espaco.medio) {
                Image(systemName: simbolo)
                    .font(.title2)
                    .foregroundStyle(.marca)
                    .frame(minWidth: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(titulo).font(.headline)
                    Text(texto)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Explicação") {
    PermissoesView().comServicosDePreview()
}

#Preview("Tempo de Uso negado") {
    PermissoesView(mostrarNegado: true).comServicosDePreview()
}
