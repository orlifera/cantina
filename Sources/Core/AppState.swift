import Foundation

/// What the app remembers. A key that is missing from the file keeps its default.
struct AppState: Codable, Equatable {
    /// The folders the person added. Leftovers are looked for under these and nowhere else.
    var folders: [String] = []
    /// Also list what is in Xcode's DerivedData.
    var derived = false
    /// A leftover starts ticked if its project was not touched for this many days.
    var days = 14

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        folders = try c.decodeIfPresent([String].self, forKey: .folders) ?? []
        derived = try c.decodeIfPresent(Bool.self, forKey: .derived) ?? false
        days = max(1, try c.decodeIfPresent(Int.self, forKey: .days) ?? 14)
    }
}
