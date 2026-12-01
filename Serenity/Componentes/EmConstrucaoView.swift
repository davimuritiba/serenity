import SwiftUI

/// Marcador temporário das telas ainda não implementadas. Apagar quando todas existirem.
struct EmConstrucaoView: View {
    let tela: String
    let etapa: Int

    var body: some View {
        ContentUnavailableView(tela, systemImage: "hammer",
                               description: Text("Em construção (etapa \(etapa) do plano)."))
    }
}
