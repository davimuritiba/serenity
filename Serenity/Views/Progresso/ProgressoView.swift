import SwiftUI
import DeviceActivity

/// Aba Progresso: tempo de uso (relatório do sistema), métricas do Serenity e gráficos.
struct ProgressoView: View {
    @Environment(ProgressoService.self) private var progresso
    @Environment(ScreenTimeService.self) private var screenTime
    @State private var periodo = Periodo.hoje
    /// Muda no "puxar para atualizar", para o relatório do sistema ser recriado.
    @State private var atualizacao = UUID()

    enum Periodo: String, CaseIterable, Identifiable {
        case hoje = "Hoje", semana = "Semana"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Espaco.grande) {
                    secaoUso
                    secaoMetricas
                    ImpulsosView()
                    GraficoProgressoView()
                }
                .padding(Espaco.medio)
            }
            .fundoSerenity()
            .navigationTitle("Progresso")
            .task { progresso.recarregar() }
            .refreshable {
                progresso.recarregar()
                atualizacao = UUID()
            }
        }
    }

    // MARK: - Tempo de uso

    private var secaoUso: some View {
        VStack(alignment: .leading, spacing: Espaco.medio) {
            Text("Tempo de uso").font(.titulo3)

            Picker("Período do tempo de uso", selection: $periodo) {
                ForEach(Periodo.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            if !Self.relatorioDisponivel {
                Card {
                    Label("O relatório de uso aparece só no iPhone. No Simulador e no preview do Xcode o sistema não entrega esses dados.",
                          systemImage: "iphone")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else if !screenTime.autorizado {
                AvisoAutorizacaoView()
            } else {
                DeviceActivityReport(.usoTotal, filter: filtro)
                    .frame(minHeight: 300)
                    // Recria o relatório ao trocar o período ou atualizar.
                    .id("\(periodo.rawValue)-\(atualizacao)")
            }

            Label("O tempo de uso por app fica só neste iPhone.", systemImage: "lock")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var filtro: DeviceActivityFilter {
        DeviceActivityFilter(segment: .daily(during: Self.intervalo(periodo)))
    }

    /// Hoje: o dia inteiro. Semana: a semana do calendário (começa no domingo ou na
    /// segunda, conforme a região do aparelho).
    static func intervalo(_ periodo: Periodo, agora: Date = .now,
                          calendario: Calendar = .current) -> DateInterval {
        let componente: Calendar.Component = periodo == .hoje ? .day : .weekOfYear
        return calendario.dateInterval(of: componente, for: agora)
            ?? DateInterval(start: calendario.startOfDay(for: agora), duration: 24 * 60 * 60)
    }

    /// O DeviceActivityReport fica em branco no Simulador e nos previews.
    private static var relatorioDisponivel: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1"
        #endif
    }

    // MARK: - Métricas

    private var secaoMetricas: some View {
        VStack(alignment: .leading, spacing: Espaco.medio) {
            CardMetrica(titulo: progresso.sequencia == 1
                            ? "dia seguido dentro dos limites"
                            : "dias seguidos dentro dos limites",
                        valor: "\(progresso.sequencia)",
                        simbolo: "flame",
                        cor: .sequencia)

            Text("Últimos 7 dias").font(.secao)

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Espaco.medio) { cardsSemana }
                VStack(spacing: Espaco.medio) { cardsSemana }
            }
        }
    }

    @ViewBuilder
    private var cardsSemana: some View {
        CardMetrica(titulo: progresso.minutosFocoSemana == 1 ? "minuto de foco" : "minutos de foco",
                    valor: "\(progresso.minutosFocoSemana)",
                    simbolo: "timer")
        CardMetrica(titulo: progresso.sessoesSemana == 1 ? "sessão concluída" : "sessões concluídas",
                    valor: "\(progresso.sessoesSemana)",
                    simbolo: "checkmark.circle")
    }
}

#Preview {
    ProgressoView().comServicosDePreview()
}
