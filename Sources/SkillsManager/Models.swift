import Foundation

struct Skill: Identifiable, Hashable {
    var id: String { path }
    let name: String
    let description: String
    let path: String
    let isBuiltin: Bool
    let agentName: String
    let source: String
    let dateAdded: Date
    
    init(name: String, description: String, path: String, isBuiltin: Bool, agentName: String = "Unknown", source: String = "Unknown", dateAdded: Date = Date()) {
        self.name = name
        self.description = description
        self.path = path
        self.isBuiltin = isBuiltin
        self.agentName = agentName
        self.source = source
        self.dateAdded = dateAdded
    }
}

struct Agent: Identifiable, Hashable {
    let id: UUID
    let name: String
    let accessibleSkills: Set<String>
    
    init(id: UUID = UUID(), name: String, accessibleSkills: Set<String>) {
        self.id = id
        self.name = name
        self.accessibleSkills = accessibleSkills
    }
}
