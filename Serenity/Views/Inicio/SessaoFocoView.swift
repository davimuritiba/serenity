import SwiftUI
import FamilyControls

/// Sheet de foco: escolhe duração e apps; durante a sessão mostra o anel de progresso.
struct SessaoFocoView: View {
    @Environment(ScreenTimeService.self) private var screenTime
    @Environment(ProgressoService.self) private var progresso
    @Environment(\.dismiss) private var dismiss

    /// Última duração escolhida (minutos).
    @AppStorage("focoMinutos") private var minutos = 25
    @State private var personalizada = false
    @State private var selecao = FamilyActivitySelection()
    @State private var erro: String?
    @State private var confirmarEncerrar = false
    /// Minutos da sessão que acabou de terminar (mostra a tela de conclusão).
    @State private var concluidaMinutos: Int?
    @State private var inicios = 0
    @State private var conclusoes = 0

    static let duracoes = [15, 25, 45, 60]
    static let faixaPersonalizada = RegraBloqueio.minimoMinutosAtividade...240

    var body: some View {
        NavigationStack {
            Group {
                if let concluidaMinutos {
                    ConclusaoFocoView(minutos: concluidaMinutos) { dismiss() }
                } else if let foco = screenTime.focoAtivo, let fim = foco.fimDoFoco {
                    emAndamento(foco, fim: fim)
                } else {
                    configuracao
                }
            }
            .fundoSerenity()
            .navigationTitle("Sessão de foco")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") { dismiss() }
                }
            }
        }
        .task(id: screenTime.focoAtivo?.fimDoFoco) { await aguardarFim() }
        .sensoryFeedback(.success, trigger: inicios)
        .sensoryFeedback(.success, trigger: conclusoes)
        .alert("Não foi possível iniciar", isPresented: mostrandoErro) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(erro ?? "")
        }
        .onAppear {
            personalizada = !Self.duracoes.contains(minutos)
            minutos = min(max(minutos, Self.faixaPersonalizada.lowerBound), Self.faixaPersonalizada.upperBound)
        }
    }

    // MARK: Antes de começar

    private var configuracao: some View {
        Form {
            if !screenTime.autorizado {
                Section {
                    AvisoAutorizacaoView()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: Espaco.pequeno)],
                          spacing: Espaco.pequeno) {
                    ForEach(Self.duracoes, id: \.self) { valor in
                        ChipDuracao(texto: "\(valor) min", rotulo: "\(valor) minutos",
                                    selecionado: !personalizada && minutos == valor) {
                            personalizada = false
                            minutos = valor
                        }
                    }
                    ChipDuracao(texto: "Outra", rotulo: "Duração personalizada",
                                selecionado: personalizada) {
                        personalizada = true
                    }
                }
                .padding(.vertical, 4)

                if personalizada {
                    Stepper(value: $minutos, in: Self.faixaPersonalizada, step: 5) {
                        Text("\(minutos) minutos").monospacedDigit()
                    }
                    .frame(minHeight: 44)
                }
            } header: {
                Text("Duração")
            } footer: {
                Text("Se começar agora, termina às \(Date.now.addingTimeInterval(TimeInterval(minutos * 60)), format: .dateTime.hour().minute()).")
            }
            .secaoSerenity()

            Section {
                SelecaoAppsView(selecao: $selecao)
            } header: {
                Text("Apps para bloquear")
            } footer: {
                if quantidadeSelecionada == 0 {
                    Text("Escolha pelo menos um app, categoria ou site.")
                }
            }
            .secaoSerenity()
        }
        .safeAreaInset(edge: .bottom) {
            BotaoPrincipal("Iniciar", desabilitado: !screenTime.autorizado || quantidadeSelecionada == 0) {
                iniciar()
            }
            .padding(Espaco.medio)
            .background(.bar)
        }
    }

    // MARK: Durante a sessão

    private func emAndamento(_ foco: RegraBloqueio, fim: Date) -> some View {
        ScrollView {
            VStack(spacing: Espaco.grande) {
                AnelFocoView(fim: fim, duracaoMinutos: foco.duracaoFocoMinutos)
                    .padding(.top, Espaco.grande)

                VStack(spacing: Espaco.pequeno) {
                    Text("Respire. Os apps escolhidos estão bloqueados até o fim da sessão.")
                        .multilineTextAlignment(.center)
                    Text("Termina às \(fim, format: .dateTime.hour().minute())")
                        .foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)

                Button(role: .destructive) {
                    confirmarEncerrar = true
                } label: {
                    Text("Encerrar")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: 14))
                .controlSize(.large)
                .confirmationDialog("Encerrar a sessão de foco?", isPresented: $confirmarEncerrar,
                                    titleVisibility: .visible) {
                    Button("Encerrar sessão", role: .destructive) { encerrar(foco) }
                    Button("Continuar focando", role: .cancel) {}
                } message: {
                    Text("Os apps serão liberados e a sessão vai contar como interrompida.")
                }
            }
            .padding(Espaco.medio)
        }
    }

    // MARK: Ações

    private var quantidadeSelecionada: Int {
        selecao.applicationTokens.count + selecao.categoryTokens.count + selecao.webDomainTokens.count
    }

    private var mostrandoErro: Binding<Bool> {
        Binding(get: { erro != nil }, set: { if !$0 { erro = nil } })
    }

    private func iniciar() {
        do {
            try screenTime.iniciarFoco(selecao: selecao, minutos: minutos)
            inicios += 1
        } catch {
            erro = error.localizedDescription
        }
    }

    private func encerrar(_ foco: RegraBloqueio) {
        screenTime.interromperFoco(foco)
        progresso.recarregar()
        dismiss()
    }

    /// Quando o tempo acaba: mostra a conclusão, vibra e relê os dados.
    /// Encerrar antes muda `focoAtivo` e cancela esta espera.
    private func aguardarFim() async {
        guard let foco = screenTime.focoAtivo, let fim = foco.fimDoFoco else { return }
        let espera = fim.timeIntervalSinceNow
        if espera > 0 {
            do { try await Task.sleep(for: .seconds(espera)) } catch { return }
        }
        concluidaMinutos = foco.duracaoFocoMinutos
        conclusoes += 1
        screenTime.recarregar()
        progresso.recarregar()
    }
}

// MARK: - Peças

/// Opção de duração; usa estilo `.plain` para funcionar dentro de uma linha de Form.
private struct ChipDuracao: View {
    let texto: String
    let rotulo: String
    let selecionado: Bool
    let acao: () -> Void

    var body: some View {
        Button(action: acao) {
            Text(texto)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(selecionado ? Color.textoNaMarca : Color.primary)
                .background(selecionado ? Color.marca : Color.secondary.opacity(0.12),
                            in: .rect(cornerRadius: 12))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(rotulo)
        .accessibilityAddTraits(selecionado ? .isSelected : [])
    }
}

/// Anel de progresso com o tempo restante no centro (atualiza a cada segundo).
struct AnelFocoView: View {
    let fim: Date
    let duracaoMinutos: Int

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { contexto in
            let restante = max(0, fim.timeIntervalSince(contexto.date))
            let total = TimeInterval(max(1, duracaoMinutos) * 60)
            let fracao = min(1, max(0, 1 - restante / total))
            ZStack {
                Circle()
                    .stroke(Color.marca.opacity(0.15), lineWidth: 18)
                Circle()
                    .trim(from: 0, to: fracao)
                    .stroke(Color.marca, style: StrokeStyle(lineWidth: 18, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: fracao)
                VStack(spacing: 4) {
                    Text(TempoFoco.relogio(restante))
                        .font(.relogio)
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text("restantes")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(Espaco.grande)
            }
            .frame(maxWidth: 280)
            .aspectRatio(1, contentMode: .fit)
            .padding(9)   // metade da linha, para o traço não ser cortado
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Tempo restante")
            .accessibilityValue(TempoFoco.falado(restante))
        }
    }
}

/// Mensagem calma ao final da sessão.
private struct ConclusaoFocoView: View {
    let minutos: Int
    let fechar: () -> Void

    var body: some View {
        VStack(spacing: Espaco.grande) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.marca)
                .accessibilityHidden(true)
            Text("Sessão concluída")
                .font(.titulo)
            Text("Você completou \(minutos) minutos de foco. Bom trabalho!")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            BotaoPrincipal("Fechar", acao: fechar)
        }
        .padding(Espaco.medio)
    }
}

/// Formatação do tempo restante.
enum TempoFoco {
    /// "24:59" ou "1:04:59".
    static func relogio(_ segundos: TimeInterval) -> String {
        let s = Int(segundos.rounded(.up))
        let h = s / 3600, m = (s % 3600) / 60, seg = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, seg) : String(format: "%02d:%02d", m, seg)
    }

    /// Para o VoiceOver, em minutos (ler os segundos a cada atualização cansa).
    static func falado(_ segundos: TimeInterval) -> String {
        let minutos = Int((segundos / 60).rounded(.up))
        if minutos <= 1 { return segundos <= 0 ? "Concluída" : "Menos de 1 minuto" }
        let h = minutos / 60, m = minutos % 60
        switch (h, m) {
        case (0, _): return "\(m) minutos"
        case (_, 0): return h == 1 ? "1 hora" : "\(h) horas"
        default: return (h == 1 ? "1 hora" : "\(h) horas") + " e \(m) minuto" + (m == 1 ? "" : "s")
        }
    }
}

#Preview("Escolher duração") {
    SessaoFocoView().comServicosDePreview()
}

#Preview("Anel de progresso") {
    AnelFocoView(fim: .now.addingTimeInterval(18 * 60 + 30), duracaoMinutos: 25)
        .padding()
        .comServicosDePreview()
}

#Preview("Concluída") {
    ConclusaoFocoView(minutos: 25) {}
        .comServicosDePreview()
}
