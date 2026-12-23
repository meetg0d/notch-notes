import Foundation

nonisolated struct Note: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var text: String
    var color: NoteColor

    init(id: UUID = UUID(), text: String = "", color: NoteColor = .yellow) {
        self.id = id
        self.text = text
        self.color = color
    }

    var isBlank: Bool { text.allSatisfy(\.isWhitespace) }
}

/// Only four, and every note starts yellow, so a color can come to mean something.
nonisolated enum NoteColor: String, CaseIterable, Codable, Sendable {
    case yellow, pink, blue, green

    /// An unknown color falls back to yellow, so one bad value can't make the whole file unreadable.
    init(from decoder: any Decoder) throws {
        let name = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: name) ?? .yellow
    }
}
