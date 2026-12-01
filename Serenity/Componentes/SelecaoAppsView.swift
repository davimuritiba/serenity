import SwiftUI
import FamilyControls

/// Mostra os apps/categorias/sites escolhidos e abre o seletor do sistema.
/// Usado em EditarRegraView e SessaoFocoView. Os tokens são opacos: o nome e o ícone
/// só aparecem via `Label(token)`.
struct SelecaoAppsView: View {
    @Binding var selecao: FamilyActivitySelection
    @State private var mostrarSeletor = false

    private var total: Int {
        selecao.applicationTokens.count + selecao.categoryTokens.count + selecao.webDomainTokens.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Espaco.pequeno) {
            Button {
                mostrarSeletor = true
            } label: {
                HStack {
                    Label(total == 0 ? "Escolher apps" : "\(total) selecionado(s)",
                          systemImage: "square.grid.2x2")
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .accessibilityHint("Abre a lista de apps, categorias e sites")

            ForEach(Array(selecao.categoryTokens), id: \.self) { Label($0) }
            ForEach(Array(selecao.applicationTokens), id: \.self) { Label($0) }
            ForEach(Array(selecao.webDomainTokens), id: \.self) { Label($0) }
        }
        .familyActivityPicker(isPresented: $mostrarSeletor, selection: $selecao)
    }
}

#Preview {
    @Previewable @State var selecao = FamilyActivitySelection()
    List { SelecaoAppsView(selecao: $selecao) }
}
