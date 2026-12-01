import SwiftUI

/// Cria ou edita um bloqueio agendado ou um limite diário.
/// Quem apresenta deve envolver numa NavigationStack (usa a barra para Cancelar/Salvar).
struct EditarRegraView: View {
    @Environment(ScreenTimeService.self) private var screenTime
    @Environment(\.dismiss) private var dismiss

    private let original: RegraBloqueio
    private let ehNova: Bool
    @State private var regra: RegraBloqueio
    @State private var erroAoSalvar: String?
    @State private var confirmarExclusao = false

    init(regra: RegraBloqueio, ehNova: Bool) {
        original = regra
        self.ehNova = ehNova
        _regra = State(initialValue: regra)
    }

    private var titulo: String {
        switch (ehNova, regra.tipo) {
        case (true, .limiteDiario): "Novo limite diário"
        case (true, _): "Novo bloqueio"
        case (false, .limiteDiario): "Editar limite"
        case (false, _): "Editar bloqueio"
        }
    }

    var body: some View {
        Form {
            if !screenTime.autorizado {
                Section {
                    AvisoAutorizacaoView()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }

            Section("Nome") {
                TextField("Nome da regra", text: $regra.nome,
                          prompt: Text(regra.tipo == .limiteDiario ? "Ex.: Redes sociais" : "Ex.: Noite sem redes"))
                    .textInputAutocapitalization(.sentences)
                    .submitLabel(.done)
            }
            .secaoSerenity()

            Section {
                SelecaoAppsView(selecao: $regra.selecao)
            } header: {
                Text("Apps, categorias e sites")
            } footer: {
                if regra.tipo == .limiteDiario {
                    Text("O tempo é somado entre todos os itens escolhidos.")
                }
            }
            .secaoSerenity()

            switch regra.tipo {
            case .agendamento: secoesAgendamento
            case .limiteDiario: secaoLimite
            case .foco: EmptyView()
            }

            if !ehNova {
                Section {
                    Toggle("Regra ativa", isOn: $regra.ativa)
                }
                .secaoSerenity()
            }

            if let erro = regra.erroDeValidacao {
                Section {
                    Label {
                        Text(erro)
                    } icon: {
                        Image(systemName: "exclamationmark.circle")
                            .foregroundStyle(.orange)
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Para salvar: \(erro)")
                }
                .secaoSerenity()
            }

            if !ehNova {
                Section {
                    Button(role: .destructive) {
                        confirmarExclusao = true
                    } label: {
                        Label("Excluir regra", systemImage: "trash")
                            .frame(minHeight: 44)
                    }
                }
                .secaoSerenity()
            }
        }
        .fundoSerenity()
        .navigationTitle(titulo)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancelar") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Salvar", action: salvar)
                    .disabled(regra.erroDeValidacao != nil)
            }
        }
        // Evita perder alterações com um gesto sem querer; "Cancelar" continua disponível.
        .interactiveDismissDisabled(regra != original)
        .alert("Não foi possível salvar",
               isPresented: mostrandoErro,
               presenting: erroAoSalvar) { _ in
            Button("OK", role: .cancel) {}
        } message: { mensagem in
            Text(mensagem)
        }
        .confirmationDialog("Excluir esta regra?",
                            isPresented: $confirmarExclusao,
                            titleVisibility: .visible) {
            Button("Excluir “\(original.nome)”", role: .destructive) {
                screenTime.excluir(original)
                dismiss()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Os apps desta regra deixam de ser bloqueados por ela. Isso não pode ser desfeito.")
        }
    }

    // MARK: Agendamento

    @ViewBuilder private var secoesAgendamento: some View {
        Section("Dias da semana") {
            ChipsDiasSemana(dias: $regra.diasDaSemana)
        }
        .secaoSerenity()

        Section {
            DatePicker("Início", selection: horario(\.inicioHora, \.inicioMinuto),
                       displayedComponents: .hourAndMinute)
                .frame(minHeight: 44)
            DatePicker("Fim", selection: horario(\.fimHora, \.fimMinuto),
                       displayedComponents: .hourAndMinute)
                .frame(minHeight: 44)
        } header: {
            Text("Horário")
        } footer: {
            if regra.viraAMeiaNoite {
                Label("Termina no dia seguinte, às \(FormatoRegra.hora(regra.fimHora, regra.fimMinuto)). Depois da meia-noite, vale o dia em que o bloqueio começou.",
                      systemImage: "moon.stars")
            }
        }
        .secaoSerenity()
    }

    /// Liga um DatePicker (só hora) a dois campos inteiros da regra.
    private func horario(_ hora: WritableKeyPath<RegraBloqueio, Int>,
                         _ minuto: WritableKeyPath<RegraBloqueio, Int>) -> Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: regra[keyPath: hora],
                                      minute: regra[keyPath: minuto],
                                      second: 0, of: .now) ?? .now
            },
            set: { nova in
                let c = Calendar.current.dateComponents([.hour, .minute], from: nova)
                regra[keyPath: hora] = c.hour ?? 0
                regra[keyPath: minuto] = c.minute ?? 0
            })
    }

    // MARK: Limite diário

    private var secaoLimite: some View {
        Section {
            Stepper(value: $regra.limiteMinutos,
                    in: RegraBloqueio.limiteMinimo...RegraBloqueio.limiteMaximo,
                    step: 5) {
                HStack {
                    Text("Limite por dia")
                    Spacer()
                    Text(FormatoRegra.minutos(regra.limiteMinutos))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 44)
            .accessibilityValue(FormatoRegra.minutos(regra.limiteMinutos))
        } header: {
            Text("Limite diário")
        } footer: {
            Text(regra.limiteMinutos > 5
                 ? "Ao chegar ao limite, os itens ficam bloqueados até a meia-noite. Você recebe um aviso 5 minutos antes."
                 : "Ao chegar ao limite, os itens ficam bloqueados até a meia-noite.")
        }
        .secaoSerenity()
    }

    // MARK: Ações

    private var mostrandoErro: Binding<Bool> {
        Binding(get: { erroAoSalvar != nil }, set: { if !$0 { erroAoSalvar = nil } })
    }

    private func salvar() {
        var final = regra
        final.nome = final.nome.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try screenTime.salvar(final)
            dismiss()
        } catch {
            erroAoSalvar = error.localizedDescription
        }
    }
}

/// Chips D S T Q Q S S (1 = domingo … 7 = sábado). O VoiceOver lê o nome completo do dia.
struct ChipsDiasSemana: View {
    @Binding var dias: Set<Int>

    var body: some View {
        HStack(spacing: 6) {
            ForEach(FormatoRegra.dias) { dia in
                let marcado = dias.contains(dia.numero)
                Button {
                    if marcado { dias.remove(dia.numero) } else { dias.insert(dia.numero) }
                } label: {
                    Text(dia.letra)
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(marcado ? Color.textoNaMarca : Color.primary)
                        .background(marcado ? Color.marca : Color.secondary.opacity(0.15),
                                    in: .rect(cornerRadius: 10))
                        .contentShape(.rect)
                }
                // Sem isso o Form trata a linha inteira como um botão só.
                .buttonStyle(.plain)
                .accessibilityLabel(dia.nome)
                .accessibilityAddTraits(marcado ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
        .sensoryFeedback(.selection, trigger: dias)
        .animation(.easeInOut(duration: 0.15), value: dias)
    }
}

#Preview("Novo bloqueio") {
    NavigationStack {
        EditarRegraView(regra: .exemploNoite, ehNova: true)
    }
    .comServicosDePreview()
}

#Preview("Editar limite") {
    NavigationStack {
        EditarRegraView(regra: .exemploLimite, ehNova: false)
    }
    .comServicosDePreview()
}

#Preview("Chips") {
    @Previewable @State var dias: Set<Int> = [2, 3, 4, 5, 6]
    Form { ChipsDiasSemana(dias: $dias) }
        .tint(.marca)
}
