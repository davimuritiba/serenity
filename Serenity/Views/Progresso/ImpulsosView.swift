import SwiftUI
import FamilyControls

/// Cartão "Seus impulsos" da aba Progresso: o que a pausa com intenção revelou na semana.
/// Tudo calculado no aparelho; nada disso vai ao Firebase.
struct ImpulsosView: View {
    @Environment(ProgressoService.self) private var progresso

    private var resumo: ResumoImpulsos<AlvoBloqueio> {
        ResumoImpulsos(progresso.impulsosSemana.map {
            .init(alvo: $0.alvo, motivo: $0.motivo, liberou: $0.liberou, data: $0.data)
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Espaco.medio) {
            Text("Seus impulsos").font(.secao)

            let r = resumo
            if r.total == 0 {
                Card {
                    Label("Quando você tocar em “Preciso mesmo usar” na tela de bloqueio, o Serenity mostra aqui o que mais te puxa para o celular.",
                          systemImage: "wind")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Espaco.medio) { metricas(r) }
                    VStack(spacing: Espaco.medio) { metricas(r) }
                }
                Card { padroes(r) }
            }

            Label("Os motivos ficam só neste iPhone.", systemImage: "lock")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func metricas(_ r: ResumoImpulsos<AlvoBloqueio>) -> some View {
        CardMetrica(titulo: r.resistidos == 1 ? "impulso vencido" : "impulsos vencidos",
                    valor: "\(r.resistidos) de \(r.total)",
                    simbolo: "leaf")
        CardMetrica(titulo: "voltou ao que importa",
                    valor: "\(r.percentualResistidos)%",
                    simbolo: "arrow.uturn.backward")
    }

    private func padroes(_ r: ResumoImpulsos<AlvoBloqueio>) -> some View {
        VStack(alignment: .leading, spacing: Espaco.medio) {
            if let motivo = r.motivoMaisComum {
                linha(simbolo: motivo.simbolo) {
                    Text("Motivo mais comum: **\(motivo.titulo.lowercased())** (\(r.percentualDoMotivo)%)")
                }
            }
            if let periodo = r.periodoMaisComum {
                linha(simbolo: "clock") {
                    Text("Os impulsos aparecem mais **\(periodo.expressao)**")
                }
            }
            if let alvo = r.alvoMaisComum, r.vezesDoAlvo > 1 {
                linha(simbolo: "hand.point.up.left") {
                    HStack(spacing: 6) {
                        Text("Quem mais chama:")
                        nomeDoAlvo(alvo).font(.body.weight(.semibold))
                        Text("(\(r.vezesDoAlvo)×)")
                    }
                }
            }
        }
        .font(.subheadline)
    }

    private func linha<Conteudo: View>(simbolo: String,
                                       @ViewBuilder _ conteudo: () -> Conteudo) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Espaco.pequeno) {
            Image(systemName: simbolo)
                .foregroundStyle(.marca)
                .frame(width: 22)
                .accessibilityHidden(true)
            conteudo()
        }
        .accessibilityElement(children: .combine)
    }

    /// O nome só existe dentro do `Label(token)` (tokens são opacos).
    @ViewBuilder
    private func nomeDoAlvo(_ alvo: AlvoBloqueio) -> some View {
        if let app = alvo.app {
            Label(app).labelStyle(.titleOnly)
        } else if let site = alvo.site {
            Label(site).labelStyle(.titleOnly)
        } else if let categoria = alvo.categoria {
            Label(categoria).labelStyle(.titleOnly)
        } else {
            Text("um app bloqueado")
        }
    }
}

#Preview("Com impulsos") {
    let agora = Date.now
    let exemplos: [RegistroImpulso] = (0..<9).map { i in
        RegistroImpulso(data: agora.addingTimeInterval(-Double(i) * 5 * 3600),
                        alvo: AlvoBloqueio(),
                        motivo: [.tedio, .tedio, .habito, .tedio, .mensagem][i % 5],
                        liberou: i % 3 == 0)
    }
    return ScrollView { ImpulsosView().padding() }
        .fundoSerenity()
        .environment(ProgressoService(preview: [:], impulsos: exemplos))
}

#Preview("Vazio") {
    ScrollView { ImpulsosView().padding() }
        .fundoSerenity()
        .comServicosDePreview()
}
