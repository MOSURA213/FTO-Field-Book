import AppIntents
import WidgetKit

struct CompoundEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Compound"
    static var defaultQuery = CompoundQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }

    init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    init(_ c: Compound) {
        self.id = c.id.uuidString
        self.name = c.name
    }
}

struct CompoundQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [CompoundEntity] {
        TrackerFile.load().compounds
            .filter { identifiers.contains($0.id.uuidString) }
            .map(CompoundEntity.init)
    }

    func suggestedEntities() async throws -> [CompoundEntity] {
        TrackerFile.load().activeCompounds.map(CompoundEntity.init)
    }
}

/// Logs the compound's default dose right now. Used by the widget button, Siri and Shortcuts.
struct LogDoseIntent: AppIntent {
    static var title: LocalizedStringResource = "Log dose"
    static var description = IntentDescription("Logs the default dose of a compound at the current time.")

    @Parameter(title: "Compound")
    var compound: CompoundEntity

    init() {}

    init(compoundID: String, name: String) {
        self.compound = CompoundEntity(id: compoundID, name: name)
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        var data = TrackerFile.load()
        guard let uuid = UUID(uuidString: compound.id), let c = data.compound(uuid) else {
            return .result(dialog: "That compound isn't in Pinlog anymore.")
        }
        data.log(compoundID: uuid)
        TrackerFile.save(data)
        return .result(dialog: "Logged \(formatAmount(c.defaultDose, c.unit)) of \(c.name).")
    }
}
