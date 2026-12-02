import SwiftUI
import FamilyControls

/// Pausa com intenção: abre quando a pessoa toca em "Preciso mesmo usar" na tela de bloqueio.
/// Respira (10 s) → diz o motivo → decide: voltar ao que importa ou liberar por 15 min.
struct PausaView: View {
    let pedido: PedidoPausa
    let aoTerminar: () -> Void

    @Environment(ScreenTimeService.self) private var screenTime
    @Environment(ProgressoService.self) private var progresso

    private enum Etapa: Equatable {
        case respirar, motivo, decidir, resistiu, liberado(ate: Date)
    }

    @State private var etapa = Etapa.respirar
    @State private var motivo: MotivoImpulso?
    @State private var erro: String?

    var body: some View {
        NavigationStack {
            Group {
                switch etapa {
                case .respirar:
                    RespiracaoView { avancar(.motivo) }
                case .motivo:
                    escolhaDeMotivo
                case .decidir:
                    decisao
                case .resistiu:
                    resultado(simbolo: "leaf",
                              titulo: "Impulso vencido",
                              texto: "Você escolheu o que importa. Cada vez fica um pouco mais fácil.",
                              botao: "Fechar")
                case .liberado(let ate):
                    resultado(simbolo: "lock.open",
                              titulo: "Liberado até \(ate.formatted(date: .omitted, time: .shortened))",
                              texto: "Abra o app pela tela inicial e use com intenção. Daqui a \(PausaStore.minutosLiberacao) minutos o bloqueio volta sozinho.",
                              botao: "Entendi")
                }
            }
            .padding(Espaco.medio)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.fundo.ignoresSafeArea())
            .toolbar {
                if etapa == .respirar || etapa == .motivo || etapa == .decidir {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Agora não", action: encerrar)
                    }
                }
            }
            .alert("Não foi possível liberar", isPresented: Binding(
                get: { erro != nil }, set: { if !$0 { erro = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(erro ?? "")
            }
        }
        .sensoryFeedback(.success, trigger: etapa == .resistiu)
    }

    // MARK: Etapas

    private var escolhaDeMotivo: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espaco.grande) {
                cabecalhoAlvo
                Text("O que te trouxe até aqui?")
                    .font(.titulo2)
                Text("Sem certo ou errado. Só perceber já ajuda.")
                    .font(.destaque)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Espaco.pequeno)],
                          spacing: Espaco.pequeno) {
                    ForEach(MotivoImpulso.allCases) { opcao in
                        Button {
                            motivo = opcao
                            avancar(.decidir)
                        } label: {
                            VStack(alignment: .leading, spacing: Espaco.pequeno) {
                                Image(systemName: opcao.simbolo)
                                    .font(.title2)
                                    .foregroundStyle(.marca)
                                Text(opcao.titulo)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                            }
                            .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
                            .padding(Espaco.medio)
                            .background(.superficie, in: .rect(cornerRadius: Raio.card))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.top, Espaco.medio)
        }
    }

    private var decisao: some View {
        VStack(alignment: .leading, spacing: Espaco.grande) {
            cabecalhoAlvo
            if let motivo {
                Label(motivo.titulo, systemImage: motivo.simbolo)
                    .font(.headline)
                    .foregroundStyle(.marca)
            }
            Text("Vale a pena agora?")
                .font(.titulo2)
            Text(resumoDeHoje)
                .font(.destaque)
                .foregroundStyle(.secondary)

            Spacer()

            BotaoPrincipal("Voltar ao que importa") { decidir(liberar: false) }

            if let fim = screenTime.fimDoFocoQueBloqueia(pedido.alvo) {
                Label("Você está em foco até \(fim.formatted(date: .omitted, time: .shortened)). Esse app não pode ser liberado antes.",
                      systemImage: "timer")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Button {
                    decidir(liberar: true)
                } label: {
                    Text("Liberar por \(PausaStore.minutosLiberacao) minutos")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: Raio.botao))
                .controlSize(.large)
            }
        }
    }

    private func resultado(simbolo: String, titulo: String, texto: String, botao: String) -> some View {
        VStack(spacing: Espaco.grande) {
            Spacer()
            Image(systemName: simbolo)
                .font(.system(size: 56))
                .foregroundStyle(.marca)
                .accessibilityHidden(true)
            Text(titulo)
                .font(.titulo)
                .multilineTextAlignment(.center)
            Text(texto)
                .font(.destaque)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            BotaoPrincipal(botao, acao: aoTerminar)
        }
    }

    /// "Você quer abrir [ícone + nome]". O nome só existe dentro do `Label(token)`.
    @ViewBuilder private var cabecalhoAlvo: some View {
        HStack(spacing: Espaco.pequeno) {
            Text("Você quer abrir").foregroundStyle(.secondary)
            Group {
                if let app = pedido.alvo.app {
                    Label(app)
                } else if let site = pedido.alvo.site {
                    Label(site)
                } else if let categoria = pedido.alvo.categoria {
                    Label(categoria)
                } else {
                    Text("um app bloqueado")
                }
            }
            .font(.headline)
            .lineLimit(1)
        }
        .font(.subheadline)
    }

    private var resumoDeHoje: String {
        let hoje = progresso.hoje
        switch (hoje.impulsosResistidos, hoje.pausasLiberadas) {
        case (0, 0): return "Esta é a sua primeira pausa hoje."
        case (let r, let l):
            let vencidos = r == 1 ? "1 impulso vencido" : "\(r) impulsos vencidos"
            let liberados = l == 1 ? "1 liberação" : "\(l) liberações"
            return "Hoje: \(vencidos) e \(liberados)."
        }
    }

    // MARK: Ações

    private func avancar(_ proxima: Etapa) {
        withAnimation(.easeInOut) { etapa = proxima }
    }

    private func decidir(liberar: Bool) {
        let motivo = motivo ?? .outro
        if liberar {
            do {
                let liberacao = try screenTime.liberarTemporariamente(pedido.alvo)
                registrar(motivo, liberou: true)
                avancar(.liberado(ate: liberacao.ate))
            } catch {
                erro = error.localizedDescription
            }
        } else {
            registrar(motivo, liberou: false)
            avancar(.resistiu)
        }
    }

    private func registrar(_ motivo: MotivoImpulso, liberou: Bool) {
        PausaStore.limparPedido()
        PausaStore.registrarImpulso(RegistroImpulso(data: .now, alvo: pedido.alvo,
                                                    motivo: motivo, liberou: liberou))
        ProgressoStore.atualizar {
            if liberou { $0.pausasLiberadas += 1 } else { $0.impulsosResistidos += 1 }
        }
        progresso.recarregar()
    }

    /// "Agora não": fecha sem decidir. O pedido some; o app continua bloqueado.
    private func encerrar() {
        PausaStore.limparPedido()
        aoTerminar()
    }
}

/// Uma respiração guiada de 10 s: inspira 4, segura 2, solta 4.
struct RespiracaoView: View {
    let aoTerminar: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var fase = Fase.preparar
    @State private var escala: CGFloat = 0.55

    private enum Fase: String {
        case preparar = "Prepare-se"
        case inspirar = "Inspire"
        case segurar = "Segure"
        case soltar = "Expire"
    }

    var body: some View {
        VStack(spacing: Espaco.grande) {
            Spacer()
            Text("Antes de decidir, respire")
                .font(.titulo2)
                .multilineTextAlignment(.center)

            ZStack {
                Circle()
                    .fill(Color.marca.opacity(0.15))
                Circle()
                    .fill(Color.marca.opacity(0.35))
                    .scaleEffect(reduzirMovimento ? 0.8 : escala)
                Text(fase.rawValue)
                    .font(.titulo3)
                    .contentTransition(.opacity)
            }
            .frame(width: 240, height: 240)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(fase.rawValue)

            Text("10 segundos só para você.")
                .font(.destaque)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .sensoryFeedback(.impact(weight: .light), trigger: fase)
        .task { await respirar() }
    }

    private func respirar() async {
        let passos: [(Fase, CGFloat, Double)] = [
            (.inspirar, 1.0, 4),
            (.segurar, 1.0, 2),
            (.soltar, 0.55, 4)
        ]
        try? await Task.sleep(for: .milliseconds(600))
        for (proxima, alvo, segundos) in passos {
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.3)) { fase = proxima }
            withAnimation(.easeInOut(duration: segundos)) { escala = alvo }
            try? await Task.sleep(for: .seconds(segundos))
        }
        guard !Task.isCancelled else { return }
        aoTerminar()
    }
}

#Preview("Pausa") {
    PausaView(pedido: PedidoPausa(alvo: AlvoBloqueio(), criadoEm: .now)) {}
        .comServicosDePreview()
}

#Preview("Pausa, escuro") {
    PausaView(pedido: PedidoPausa(alvo: AlvoBloqueio(), criadoEm: .now)) {}
        .comServicosDePreview()
        .preferredColorScheme(.dark)
}
