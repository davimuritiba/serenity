import SwiftUI

/// Aba Início: saudação, sequência, "Focar agora", sessão ativa e bloqueios agendados em vigor.
struct InicioView: View {
    @Environment(AuthService.self) private var auth
    @Environment(ScreenTimeService.self) private var screenTime
    @Environment(ProgressoService.self) private var progresso
    @State private var mostrarFoco = false
    @State private var conclusoes = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Espaco.grande) {
                    saudacao

                    if !screenTime.autorizado { AvisoAutorizacaoView() }

                    if let foco = screenTime.focoAtivo, let fim = foco.fimDoFoco {
                        CardFocoAtivo(foco: foco, fim: fim) { mostrarFoco = true }
                    } else {
                        BotaoPrincipal("Focar agora") { mostrarFoco = true }
                            .accessibilityHint("Escolha a duração e os apps para bloquear")
                    }

                    metricas
                    bloqueiosAgora
                }
                .padding(Espaco.medio)
            }
            .fundoSerenity()
            .navigationTitle("Início")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable { recarregar() }
            .task { progresso.recarregar() }
            .task(id: screenTime.focoAtivo?.fimDoFoco) { await acompanharFimDoFoco() }
            .sheet(isPresented: $mostrarFoco) { SessaoFocoView() }
            // A sessão aberta já vibra ao concluir; aqui só quando ela está fechada.
            .sensoryFeedback(.success, trigger: conclusoes)
        }
    }

    // MARK: Partes

    private var saudacao: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(nome.isEmpty ? "Olá!" : "Olá, \(nome)")
                .font(.tituloGrande)
                .fixedSize(horizontal: false, vertical: true)
            Text("Que tal um momento só seu, longe das distrações?")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var metricas: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: Espaco.medio) { cardSequencia; cardFocoHoje }
            VStack(spacing: Espaco.medio) { cardSequencia; cardFocoHoje }
        }
    }

    private var cardSequencia: some View {
        let dias = progresso.sequencia
        return CardMetrica(titulo: dias == 1 ? "dia seguido" : "dias seguidos",
                           valor: "\(dias)", simbolo: "flame", cor: .sequencia)
    }

    private var cardFocoHoje: some View {
        CardMetrica(titulo: "min de foco hoje", valor: "\(progresso.hoje.minutosFoco)", simbolo: "timer")
    }

    /// `bloqueandoAgora` depende do relógio: relê a cada minuto.
    private var bloqueiosAgora: some View {
        TimelineView(.everyMinute) { _ in
            let regras = screenTime.bloqueandoAgora
            VStack(alignment: .leading, spacing: Espaco.pequeno) {
                Text("Bloqueando agora")
                    .font(.titulo3)
                    .accessibilityAddTraits(.isHeader)
                if regras.isEmpty {
                    Card {
                        Label("Nenhum bloqueio agendado neste momento.", systemImage: "moon.zzz")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(regras) { regra in
                        Card {
                            HStack(spacing: Espaco.medio) {
                                Image(systemName: "lock.fill")
                                    .foregroundStyle(.marca)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(regra.nome).font(.headline)
                                    Text("Até \(Self.hora(regra.fimHora, regra.fimMinuto))")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    // MARK: Lógica

    private var nome: String { auth.perfil?.nomeUsuario ?? "" }

    private func recarregar() {
        screenTime.recarregar()
        progresso.recarregar()
    }

    /// Ao fim do foco a extensão Monitor fecha a sessão e soma o progresso. Relê logo no fim,
    /// de novo alguns segundos depois (a extensão pode atrasar) e após 1 min, quando o
    /// `ScreenTimeService` fecha sozinho um foco que a extensão não fechou.
    private func acompanharFimDoFoco() async {
        guard let fim = screenTime.focoAtivo?.fimDoFoco else { return }
        let espera = fim.timeIntervalSinceNow
        if espera > 0 {
            do { try await Task.sleep(for: .seconds(espera)) } catch { return }
        }
        if !mostrarFoco { conclusoes += 1 }
        recarregar()
        // Esta tarefa é cancelada quando `focoAtivo` muda; as releituras seguintes não podem ser.
        // Guarda os serviços antes, para não ler o @Environment fora da view.
        let screenTime = screenTime, progresso = progresso
        Task {
            for espera in [5, 56] {
                try? await Task.sleep(for: .seconds(espera))
                screenTime.recarregar()
                progresso.recarregar()
            }
        }
    }

    static func hora(_ h: Int, _ m: Int) -> String {
        String(format: "%02d:%02d", h, m)
    }
}

/// Card da sessão de foco em andamento, com contagem regressiva.
private struct CardFocoAtivo: View {
    let foco: RegraBloqueio
    let fim: Date
    let abrir: () -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Espaco.medio) {
                Label("Sessão de foco em andamento", systemImage: "leaf.fill")
                    .font(.headline)
                    .foregroundStyle(.marca)

                TimelineView(.periodic(from: .now, by: 1)) { contexto in
                    let restante = max(0, fim.timeIntervalSince(contexto.date))
                    let total = TimeInterval(max(1, foco.duracaoFocoMinutos) * 60)
                    VStack(alignment: .leading, spacing: Espaco.pequeno) {
                        Text(TempoFoco.relogio(restante))
                            .font(.relogio)
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                        ProgressView(value: min(1, max(0, 1 - restante / total)))
                            .tint(.marca)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Tempo restante")
                    .accessibilityValue(TempoFoco.falado(restante))
                }

                Text("Termina às \(fim, format: .dateTime.hour().minute()) · \(foco.quantidadeSelecionada) item(ns) bloqueado(s)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button(action: abrir) {
                    Text("Ver sessão")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: 14))
            }
        }
    }
}

#Preview("Início") {
    InicioView().comServicosDePreview()
}

#Preview("Card de foco ativo") {
    var foco = RegraBloqueio(nome: "Sessão de foco", tipo: .foco)
    foco.duracaoFocoMinutos = 25
    let fim = Date.now.addingTimeInterval(18 * 60)
    foco.fimDoFoco = fim
    return CardFocoAtivo(foco: foco, fim: fim) {}
        .padding()
        .comServicosDePreview()
}
