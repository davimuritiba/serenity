import SwiftUI
import UIKit

// Identidade visual "Crepúsculo": lilás calmo, fundo índigo à noite, pêssego para a sequência.
// As cores ficam em Recursos/Assets, cada uma com variante clara e escura.
// Funcionam como `Color.marca` e como `.marca` em `foregroundStyle`, `tint`, `background` etc.
extension ShapeStyle where Self == Color {
    /// Lilás #5B4BC4 (claro) / #A99BFF (escuro). Botões, ícones, anel de foco.
    static var marca: Color { Color("Marca") }
    /// Texto e ícones sobre a cor da marca: branco no claro, índigo escuro no escuro.
    static var textoNaMarca: Color { Color("TextoNaMarca") }
    /// Fundo das telas: #F3F2F8 / #11111D.
    static var fundo: Color { Color("Fundo") }
    /// Cartões, campos e linhas de lista: #FFFFFF / #1B1A2D.
    static var superficie: Color { Color("Superficie") }
    /// Pêssego da sequência de dias (ícone de chama): #D46F4D / #FFB08C.
    static var sequencia: Color { Color("Sequencia") }
}

/// Espaçamentos padrão, para as telas ficarem consistentes.
enum Espaco {
    static let pequeno: CGFloat = 8
    static let medio: CGFloat = 16
    static let grande: CGFloat = 24
}

/// Raios de canto. A direção Crepúsculo usa cantos bem arredondados.
enum Raio {
    static let card: CGFloat = 24
    static let botao: CGFloat = 18
    static let campo: CGFloat = 14
}

/// Tipografia: New York (a serifada do iOS) em títulos e números, SF Pro no resto.
/// Tudo do sistema: nada a embutir, e o Dynamic Type continua funcionando.
extension Font {
    static let tituloGrande = Font.system(.largeTitle, design: .serif, weight: .semibold)
    static let titulo = Font.system(.title, design: .serif, weight: .semibold)
    static let titulo2 = Font.system(.title2, design: .serif, weight: .semibold)
    static let titulo3 = Font.system(.title3, design: .serif, weight: .semibold)
    /// Título de seção dentro de uma tela ("Últimos 7 dias", "Minutos de foco").
    static let secao = Font.system(.headline, design: .serif, weight: .semibold)
    /// Frase de abertura em tom de leitura.
    static let destaque = Font.system(.title3, design: .serif)
    /// Números dos cartões de métrica. Use com `.monospacedDigit()`.
    static let numero = Font.system(.title, design: .serif, weight: .semibold)
    /// Cronômetro da sessão de foco. Use com `.monospacedDigit()`.
    static let relogio = Font.system(.largeTitle, design: .serif, weight: .semibold)
}

enum Tipografia {
    /// Títulos da barra de navegação em New York. Chame uma vez, ao abrir o app.
    @MainActor static func configurarBarraDeNavegacao() {
        func serifada(_ estilo: UIFont.TextStyle, _ peso: UIFont.Weight) -> UIFont {
            let base = UIFont.preferredFont(forTextStyle: estilo)
            let comPeso = base.fontDescriptor.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: peso]])
            let descritor = comPeso.withDesign(.serif) ?? comPeso
            return UIFont(descriptor: descritor, size: base.pointSize)
        }
        let barra = UINavigationBar.appearance()
        barra.largeTitleTextAttributes = [.font: serifada(.largeTitle, .semibold)]
        barra.titleTextAttributes = [.font: serifada(.headline, .semibold)]
    }
}

extension View {
    /// Fundo da marca atrás de ScrollView, List e Form (esconde o fundo padrão do sistema).
    func fundoSerenity() -> some View {
        scrollContentBackground(.hidden)
            .background(Color.fundo.ignoresSafeArea())
    }

    /// Linhas de List/Form na cor de superfície da marca. Aplique em cada `Section`.
    func secaoSerenity() -> some View {
        listRowBackground(Color.superficie)
    }
}
