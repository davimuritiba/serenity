import SwiftUI

/// Aba Regras: bloqueios agendados e limites diários.
struct RegrasView: View {
    @Environment(ScreenTimeService.self) private var screenTime

    /// Regra aberta no editor (nova ou existente).
    private struct Edicao: Identifiable {
        let regra: RegraBloqueio
        let ehNova: Bool
        var id: UUID { regra.id }
    }

    @State private var edicao: Edicao?
    @State private var regraParaExcluir: RegraBloqueio?
    @State private var erro: String?

    private var agendados: [RegraBloqueio] { screenTime.regrasEditaveis.filter { $0.tipo == .agendamento } }
    private var limites: [RegraBloqueio] { screenTime.regrasEditaveis.filter { $0.tipo == .limiteDiario } }

    var body: some View {
        NavigationStack {
            Group {
                // O estado vazio fica fora da List: dentro de uma linha, o Menu com estilo de
                // botão perdia o texto e virava uma pílula alta e estreita.
                if screenTime.regrasEditaveis.isEmpty { estadoVazio } else { lista }
            }
            .navigationTitle("Regras")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    menuNovaRegra {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Nova regra")
                }
            }
            .sheet(item: $edicao) { edicao in
                NavigationStack {
                    EditarRegraView(regra: edicao.regra, ehNova: edicao.ehNova)
                }
            }
            .confirmationDialog("Excluir esta regra?",
                                isPresented: mostrandoExclusao,
                                titleVisibility: .visible,
                                presenting: regraParaExcluir) { regra in
                Button("Excluir “\(regra.nome)”", role: .destructive) {
                    screenTime.excluir(regra)
                }
                Button("Cancelar", role: .cancel) {}
            } message: { _ in
                Text("Os apps desta regra deixam de ser bloqueados por ela. Isso não pode ser desfeito.")
            }
            .alert("Não foi possível alterar a regra",
                   isPresented: mostrandoErro,
                   presenting: erro) { _ in
                Button("OK", role: .cancel) {}
            } message: { mensagem in
                Text(mensagem)
            }
        }
    }

    // MARK: Partes

    private var lista: some View {
        List {
            if !screenTime.autorizado {
                Section {
                    AvisoAutorizacaoView()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }

            if !agendados.isEmpty {
                Section("Bloqueios agendados") {
                    ForEach(agendados) { linha($0) }
                }
                .secaoSerenity()
            }

            if !limites.isEmpty {
                Section("Limites diários") {
                    ForEach(limites) { linha($0) }
                }
                .secaoSerenity()
            }
        }
        .fundoSerenity()
    }

    private var estadoVazio: some View {
        ScrollView {
            VStack(spacing: Espaco.grande) {
                if !screenTime.autorizado { AvisoAutorizacaoView() }

                ContentUnavailableView {
                    Label("Nenhuma regra ainda", systemImage: "lock.shield")
                } description: {
                    Text("Crie um bloqueio em horários fixos ou um limite de tempo por dia para os apps que mais distraem você.")
                } actions: {
                    menuNovaRegra {
                        Label("Criar regra", systemImage: "plus")
                            .labelStyle(.titleAndIcon)
                            .font(.headline)
                            .foregroundStyle(.textoNaMarca)
                            .padding(.horizontal, Espaco.pequeno)
                    }
                    .menuStyle(.button)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .fixedSize()
                }
            }
            .padding(Espaco.medio)
            .padding(.top, Espaco.grande)
        }
        .fundoSerenity()
    }

    private func linha(_ regra: RegraBloqueio) -> some View {
        ItemListaRegra(
            regra: regra,
            bloqueandoAgora: screenTime.bloqueandoAgora.contains { $0.id == regra.id },
            ativa: Binding(
                get: { regra.ativa },
                set: { nova in
                    do { try screenTime.alternar(regra, ativa: nova) }
                    catch { erro = error.localizedDescription }
                }),
            aoEditar: { edicao = Edicao(regra: regra, ehNova: false) }
        )
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            // Sem role .destructive: a linha só some depois da confirmação.
            Button {
                regraParaExcluir = regra
            } label: {
                Label("Excluir", systemImage: "trash")
            }
            .tint(.red)
        }
    }

    private func menuNovaRegra<Rotulo: View>(@ViewBuilder rotulo: () -> Rotulo) -> some View {
        Menu {
            Button {
                edicao = Edicao(regra: RegraBloqueio(nome: "", tipo: .agendamento), ehNova: true)
            } label: {
                Label("Bloqueio agendado", systemImage: "calendar.badge.clock")
            }
            Button {
                edicao = Edicao(regra: RegraBloqueio(nome: "", tipo: .limiteDiario), ehNova: true)
            } label: {
                Label("Limite diário", systemImage: "hourglass")
            }
        } label: {
            rotulo()
        }
    }

    private var mostrandoExclusao: Binding<Bool> {
        Binding(get: { regraParaExcluir != nil }, set: { if !$0 { regraParaExcluir = nil } })
    }

    private var mostrandoErro: Binding<Bool> {
        Binding(get: { erro != nil }, set: { if !$0 { erro = nil } })
    }
}

/// Uma linha da lista: toque no texto para editar; o Toggle liga e desliga a regra.
/// (Toggle fora de NavigationLink para o toque no Toggle não abrir o editor.)
struct ItemListaRegra: View {
    let regra: RegraBloqueio
    var bloqueandoAgora = false
    @Binding var ativa: Bool
    let aoEditar: () -> Void

    var body: some View {
        HStack(spacing: Espaco.medio) {
            Button(action: aoEditar) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(regra.nome)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(FormatoRegra.resumo(regra))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(FormatoRegra.itens(regra.quantidadeSelecionada))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if bloqueandoAgora && regra.ativa {
                        Label("Bloqueando agora", systemImage: "lock.fill")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.marca)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Toque duas vezes para editar")

            Toggle(isOn: $ativa) {
                Text("Ativar \(regra.nome)")
            }
            .labelsHidden()
        }
        .padding(.vertical, 4)
    }
}

#Preview("Lista") {
    RegrasView().comServicosDePreview()
}

#Preview("Vazia") {
    RegrasView().comServicosDePreview(regras: [])
}

#Preview("Vazia, escuro") {
    RegrasView().comServicosDePreview(regras: [])
        .preferredColorScheme(.dark)
}

#Preview("Linhas") {
    @Previewable @State var noite = true
    @Previewable @State var limite = false
    List {
        Section("Bloqueios agendados") {
            ItemListaRegra(regra: .exemploNoite, bloqueandoAgora: true, ativa: $noite) {}
        }
        Section("Limites diários") {
            ItemListaRegra(regra: .exemploLimite, ativa: $limite) {}
        }
    }
    .tint(.marca)
}
