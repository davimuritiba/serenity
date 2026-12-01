import SwiftUI
import Charts

/// Minutos de foco por dia (7 ou 30 dias) e a linha de 30 quadradinhos dos limites.
struct GraficoProgressoView: View {
    @Environment(ProgressoService.self) private var progresso
    @State private var intervalo = Intervalo.semana

    enum Intervalo: Int, CaseIterable, Identifiable {
        case semana = 7, mes = 30
        var id: Int { rawValue }
        var titulo: String { "\(rawValue) dias" }
    }

    /// Um dia já convertido de "yyyy-MM-dd" para `Date`, para o eixo do gráfico.
    struct PontoDia: Identifiable {
        let data: Date
        let registro: RegistroDia
        var id: String { registro.dia }
        var estado: CalculoProgresso.EstadoDia { CalculoProgresso.estado(registro) }
    }

    private static let ptBR = Locale(identifier: "pt_BR")
    private static let formatoCompleto = Date.FormatStyle.dateTime
        .weekday(.wide).day().month(.wide).locale(ptBR)

    private var pontosGrafico: [PontoDia] {
        Self.pontos(intervalo == .semana ? progresso.semana : progresso.mes)
    }
    private var pontosMes: [PontoDia] { Self.pontos(progresso.mes) }

    var body: some View {
        VStack(alignment: .leading, spacing: Espaco.medio) {
            Card { graficoFoco }
            Card { linhaLimites }
        }
    }

    // MARK: - Minutos de foco

    private var graficoFoco: some View {
        let pontos = pontosGrafico
        let total = pontos.reduce(0) { $0 + $1.registro.minutosFoco }
        let maximo = pontos.map(\.registro.minutosFoco).max() ?? 0

        return VStack(alignment: .leading, spacing: Espaco.medio) {
            Text("Minutos de foco").font(.secao)

            Picker("Período do gráfico", selection: $intervalo) {
                ForEach(Intervalo.allCases) { Text($0.titulo).tag($0) }
            }
            .pickerStyle(.segmented)

            Text("\(Self.minutos(total)) nos últimos \(intervalo.rawValue) dias")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Chart(pontos) { ponto in
                BarMark(x: .value("Dia", ponto.data, unit: .day),
                        y: .value("Minutos de foco", ponto.registro.minutosFoco))
                    .foregroundStyle(.marca)
                    .cornerRadius(4)
                    .accessibilityLabel(ponto.data.formatted(Self.formatoCompleto))
                    .accessibilityValue(Self.minutos(ponto.registro.minutosFoco))
            }
            // Escala mínima de 30 min, para um dia de 5 min não parecer uma barra cheia.
            .chartYScale(domain: 0...max(maximo, 30))
            .chartXAxis {
                // 7 dias: um rótulo por dia (seg., ter.…); 30 dias: um por semana (24/11).
                AxisMarks(values: valoresEixo(pontos)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: formatoEixo, centered: intervalo == .semana)
                }
            }
            .chartYAxisLabel("min")
            .frame(minHeight: 200)
            .overlay {
                if total == 0 {
                    Text("Nenhuma sessão de foco neste período ainda.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding()
                }
            }
            .animation(.default, value: intervalo)
        }
    }

    /// Em 30 dias, um rótulo a cada 7, sem um perto do fim (ele sairia cortado na borda).
    private func valoresEixo(_ pontos: [PontoDia]) -> [Date] {
        switch intervalo {
        case .semana:
            pontos.map(\.data)
        case .mes:
            pontos.enumerated()
                .filter { $0.offset % 7 == 0 && $0.offset <= pontos.count - 5 }
                .map(\.element.data)
        }
    }

    private var formatoEixo: Date.FormatStyle {
        switch intervalo {
        case .semana: .dateTime.weekday(.abbreviated).locale(Self.ptBR)
        case .mes: .dateTime.day().month(.twoDigits).locale(Self.ptBR)
        }
    }

    // MARK: - Linha de 30 dias

    private var linhaLimites: some View {
        let pontos = pontosMes
        let dentro = pontos.filter { $0.estado == .dentro }.count
        let excedidos = pontos.filter { $0.estado == .excedido }.count
        let semDados = pontos.count - dentro - excedidos

        return VStack(alignment: .leading, spacing: Espaco.medio) {
            Text("Limites nos últimos 30 dias").font(.secao)

            VStack(spacing: 4) {
                HStack(spacing: 3) {
                    ForEach(pontos) { ponto in
                        QuadradoDia(estado: ponto.estado)
                            .accessibilityElement()
                            .accessibilityLabel(ponto.data.formatted(Self.formatoCompleto))
                            .accessibilityValue(Self.descricao(ponto.estado))
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Um quadrado por dia, do mais antigo até hoje")

                HStack {
                    if let primeiro = pontos.first {
                        Text(primeiro.data.formatted(
                            .dateTime.day().month(.abbreviated).locale(Self.ptBR)))
                    }
                    Spacer()
                    Text("Hoje")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            }

            legenda

            // Resumo em texto: não depende de distinguir as cores.
            Group {
                if semDados == pontos.count {
                    Text("Ainda não há dados. Crie um limite diário na aba Regras para acompanhar seus dias aqui.")
                } else {
                    Text("\(Self.dias(dentro)) dentro dos limites, \(Self.dias(excedidos)) com limite atingido e \(Self.dias(semDados)) sem dados.")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }

    private var legenda: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Espaco.medio) { itensLegenda }
            VStack(alignment: .leading, spacing: 4) { itensLegenda }
        }
    }

    @ViewBuilder
    private var itensLegenda: some View {
        ItemLegenda(estado: .dentro, texto: "Dentro dos limites")
        ItemLegenda(estado: .excedido, texto: "Limite atingido")
        ItemLegenda(estado: .semDados, texto: "Sem dados")
    }

    // MARK: - Auxiliares

    static func pontos(_ registros: [RegistroDia]) -> [PontoDia] {
        registros.compactMap { r in data(da: r.dia).map { PontoDia(data: $0, registro: r) } }
    }

    /// "yyyy-MM-dd" no fuso local, o mesmo formato de `ProgressoStore.chaveDia`.
    static func data(da chave: String, calendario: Calendar = .current) -> Date? {
        let partes = chave.split(separator: "-").compactMap { Int($0) }
        guard partes.count == 3 else { return nil }
        return calendario.date(from: DateComponents(year: partes[0], month: partes[1], day: partes[2]))
    }

    static func minutos(_ n: Int) -> String { n == 1 ? "1 minuto" : "\(n) minutos" }
    static func dias(_ n: Int) -> String { n == 1 ? "1 dia" : "\(n) dias" }

    static func descricao(_ estado: CalculoProgresso.EstadoDia) -> String {
        switch estado {
        case .dentro: "dentro dos limites"
        case .excedido: "limite atingido"
        case .semDados: "sem dados"
        }
    }
}

/// Quadradinho colorido de um dia.
private struct QuadradoDia: View {
    let estado: CalculoProgresso.EstadoDia

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(QuadradoDia.cor(estado))
            .aspectRatio(1, contentMode: .fit)
    }

    static func cor(_ estado: CalculoProgresso.EstadoDia) -> Color {
        switch estado {
        case .dentro: .green
        case .excedido: .red
        case .semDados: Color.secondary.opacity(0.3)
        }
    }
}

private struct ItemLegenda: View {
    let estado: CalculoProgresso.EstadoDia
    let texto: String
    @ScaledMetric(relativeTo: .caption) private var lado: CGFloat = 12

    var body: some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2)
                .fill(QuadradoDia.cor(estado))
                .frame(width: lado, height: lado)
                .accessibilityHidden(true)
            Text(texto).font(.caption)
        }
    }
}

#Preview {
    ScrollView {
        GraficoProgressoView().padding()
    }
    .comServicosDePreview()
}

#Preview("Sem dados") {
    // O ambiente mais próximo da view vence, por isso vem antes de .comServicosDePreview().
    ScrollView {
        GraficoProgressoView().padding()
    }
    .environment(ProgressoService(preview: [:]))
    .comServicosDePreview()
}
