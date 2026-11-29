import SwiftUI

extension GeometryProxy {
    /// On a folding iPhone held half open, the two flat areas either side of the crease, in this view's coordinates.
    /// Nil on other devices, and when the phone is fully open or shut.
    ///
    /// Reaching across a bent crease is awkward, so each screen puts its main content on one half and its controls
    /// on the other. `main` is the upper half when the crease runs across, the right-hand half when it runs up and down.
    func foldHalves() -> (main: CGRect, side: CGRect)? {
        guard let fold = creaseFrame() else { return nil }
        let halves: (main: CGRect, side: CGRect)
        if fold.width >= fold.height {
            halves = (CGRect(x: 0, y: 0, width: size.width, height: fold.minY),
                      CGRect(x: 0, y: fold.maxY, width: size.width, height: size.height - fold.maxY))
        } else {
            halves = (CGRect(x: fold.maxX, y: 0, width: size.width - fold.maxX, height: size.height),
                      CGRect(x: 0, y: 0, width: fold.minX, height: size.height))
        }
        // Only when both halves are big enough to be useful.
        let smallest = min(halves.main.width, halves.main.height, halves.side.width, halves.side.height)
        return smallest >= 200 ? halves : nil
    }

    /// Where the bent crease is. `-demoFold across` or `-demoFold down` pretends there is one through the middle,
    /// to check layouts on simulators whose hinge cannot be bent from a script.
    private func creaseFrame() -> CGRect? {
        switch UserDefaults.standard.string(forKey: "demoFold") {
        case "across": return CGRect(x: 0, y: size.height / 2 - 12, width: size.width, height: 24)
        case "down": return CGRect(x: size.width / 2 - 12, y: 0, width: 24, height: size.height)
        default: break
        }
        guard #available(iOS 27.1, *) else { return nil }
        return reservedRegions(kind: .division).first(where: \.isActive)?.frame
    }
}
