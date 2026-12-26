import Foundation

public struct ReplayCatalog: Sendable {
    public struct Payload: Codable, Sendable {
        public let heroes: [HeroMeta]
        public let items: [ItemMeta]
    }

    public let heroesByID: [Int: HeroMeta]
    public let itemsByID: [Int: ItemMeta]

    public static let empty = ReplayCatalog(heroes: [], items: [])

    public init(heroes: [HeroMeta], items: [ItemMeta]) {
        self.heroesByID = Dictionary(uniqueKeysWithValues: heroes.map { ($0.id, $0) })
        self.itemsByID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
    }

    public static func load(from url: URL) -> ReplayCatalog {
        guard let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else {
            return .empty
        }
        return ReplayCatalog(heroes: payload.heroes, items: payload.items)
    }

    public func hero(for id: Int) -> HeroMeta? {
        heroesByID[id]
    }

    public func item(for id: Int) -> ItemMeta? {
        itemsByID[id]
    }
}
