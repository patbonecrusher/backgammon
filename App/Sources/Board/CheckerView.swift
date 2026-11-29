import SwiftUI

/// A checker seen from above, or edge on once it is in the bear-off tray.
struct CheckerView: View {
    /// Face colours, centre to rim.
    let colors: [Color]
    let size: CGSize
    var ringed = false
    var ringColor = Color.white

    var body: some View {
        let flat = size.height < size.width * 0.6
        ZStack {
            if flat {
                RoundedRectangle(cornerRadius: size.height * 0.35)
                    .fill(LinearGradient(colors: [colors[0], colors[1]], startPoint: .top, endPoint: .bottom))
                    .overlay { RoundedRectangle(cornerRadius: size.height * 0.35).strokeBorder(.black.opacity(0.35), lineWidth: 0.5) }
            } else {
                Circle()
                    .fill(RadialGradient(colors: colors, center: UnitPoint(x: 0.38, y: 0.32), startRadius: 0, endRadius: size.width * 0.75))
                Circle()
                    .strokeBorder(.black.opacity(0.3), lineWidth: 0.75)
                // A turned groove, as on a wooden checker.
                Circle()
                    .strokeBorder(LinearGradient(colors: [.black.opacity(0.28), .white.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: size.width * 0.045)
                    .padding(size.width * 0.17)
                Circle()
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom), lineWidth: 1)
                    .padding(1)
                if ringed {
                    Circle().strokeBorder(ringColor, lineWidth: 2).shadow(color: ringColor, radius: 3)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .shadow(color: .black.opacity(0.45), radius: flat ? 0.5 : 2, y: flat ? 0.5 : 1.5)
    }
}
