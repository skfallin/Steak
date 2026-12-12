import SwiftUI

extension Font {
    static func steak(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        .system(style, design: .serif, weight: weight)
    }
}
