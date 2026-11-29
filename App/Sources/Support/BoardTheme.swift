import SwiftUI

/// The colours of a board and its checkers.
struct BoardTheme: Identifiable, Equatable {
    let id: String
    let name: String
    /// The screen behind the board, top to bottom.
    let backdrop: [Color]
    /// The wooden frame, light to dark.
    let frame: [Color]
    let felt: [Color]
    let pointA: Color, pointB: Color
    /// Checker faces, centre to rim.
    let light: [Color], dark: [Color]
    let accent: Color

    static let all: [BoardTheme] = [
        BoardTheme(id: "classic", name: "Classic",
                   backdrop: [Color(hex: 0x1D2A24), Color(hex: 0x0E1512)],
                   frame: [Color(hex: 0x7A4A2B), Color(hex: 0x41230F)],
                   felt: [Color(hex: 0x226B50), Color(hex: 0x164A37)],
                   pointA: Color(hex: 0xE9D8B0), pointB: Color(hex: 0x9C2F2A),
                   light: [Color(hex: 0xFFF8E6), Color(hex: 0xD8C59C)], dark: [Color(hex: 0x4A4A50), Color(hex: 0x121214)],
                   accent: Color(hex: 0xE2B45C)),
        BoardTheme(id: "midnight", name: "Midnight",
                   backdrop: [Color(hex: 0x141A2B), Color(hex: 0x080A12)],
                   frame: [Color(hex: 0x2A3350), Color(hex: 0x12172A)],
                   felt: [Color(hex: 0x2B3A5E), Color(hex: 0x1C2743)],
                   pointA: Color(hex: 0xD6B36A), pointB: Color(hex: 0x7C8FBD),
                   light: [Color(hex: 0xFFFFFF), Color(hex: 0xC4CCE0)], dark: [Color(hex: 0xE0A93F), Color(hex: 0x8A5A12)],
                   accent: Color(hex: 0xE8C16E)),
        BoardTheme(id: "tuscany", name: "Tuscany",
                   backdrop: [Color(hex: 0x3A2A20), Color(hex: 0x1A120D)],
                   frame: [Color(hex: 0xC89B62), Color(hex: 0x8A5F30)],
                   felt: [Color(hex: 0xF3E7CB), Color(hex: 0xE2D2AC)],
                   pointA: Color(hex: 0xB9553C), pointB: Color(hex: 0x3F625B),
                   light: [Color(hex: 0xFFFDF5), Color(hex: 0xD9CDB4)], dark: [Color(hex: 0x6A3A2C), Color(hex: 0x2E1610)],
                   accent: Color(hex: 0xF0B36A)),
        BoardTheme(id: "slate", name: "Slate",
                   backdrop: [Color(hex: 0x26282C), Color(hex: 0x101113)],
                   frame: [Color(hex: 0x4A4D54), Color(hex: 0x232529)],
                   felt: [Color(hex: 0x35383E), Color(hex: 0x282A2F)],
                   pointA: Color(hex: 0xC9CCD2), pointB: Color(hex: 0xE2703A),
                   light: [Color(hex: 0xFFFFFF), Color(hex: 0xC8CBD1)], dark: [Color(hex: 0x58B7C9), Color(hex: 0x1F6878)],
                   accent: Color(hex: 0xF08A4B)),
    ]
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
