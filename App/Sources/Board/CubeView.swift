import SwiftUI

/// The doubling cube. It shows 64 until the first double, as a real one does.
struct CubeView: View {
    let value: Int
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.18)
            .fill(LinearGradient(colors: [Color(hex: 0xFFFBEF), Color(hex: 0xD9CFB8)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { RoundedRectangle(cornerRadius: size * 0.18).strokeBorder(.black.opacity(0.3), lineWidth: 0.75) }
            .overlay {
                Text(value == 1 ? "64" : "\(value)")
                    .font(.system(size: size * 0.52, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(Color(hex: 0x8A1F1B))
            }
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.45), radius: 2, y: 1.5)
            .accessibilityHidden(true)
    }
}
