import Foundation
import Combine
import SwiftUI

class SkillViewModel: ObservableObject {
    @Published var skills: [Skill] = []
    @Published var agents: [Agent] = [
        Agent(name: "codebase_investigator", accessibleSkills: []),
        Agent(name: "cli_help", accessibleSkills: []),
        Agent(name: "generalist", accessibleSkills: [])
    ]
    @Published var navigationPath = NavigationPath()
    
    let globalSkillsPath = NSString(string: "~/.agents/skills").expandingTildeInPath
    
    struct SkillLocation {
        let path: String
        let agentName: String
        let isBuiltin: Bool
        let isRecursive: Bool
    }
    
    init() {
        loadSkills()
    }
    
    func loadSkills() {
        var loadedSkills: [Skill] = []
        let fm = FileManager.default
        
        let locations: [SkillLocation] = [
            SkillLocation(path: globalSkillsPath, agentName: "Global", isBuiltin: false, isRecursive: false),
            SkillLocation(path: NSString(string: "~/.gemini/skills").expandingTildeInPath, agentName: "Gemini", isBuiltin: true, isRecursive: false),
            SkillLocation(path: NSString(string: "~/.gemini/antigravity/skills").expandingTildeInPath, agentName: "Antigravity", isBuiltin: true, isRecursive: false),
            SkillLocation(path: NSString(string: "~/.cursor/skills").expandingTildeInPath, agentName: "Cursor", isBuiltin: true, isRecursive: true),
            SkillLocation(path: NSString(string: "~/.cursor/skills-cursor").expandingTildeInPath, agentName: "Cursor Builtin", isBuiltin: true, isRecursive: true),
            SkillLocation(path: NSString(string: "~/.claude/skills").expandingTildeInPath, agentName: "Claude", isBuiltin: true, isRecursive: true),
            SkillLocation(path: NSString(string: "~/.codex/skills").expandingTildeInPath, agentName: "Codex", isBuiltin: true, isRecursive: true),
            SkillLocation(path: NSString(string: "~/.copilot/skills").expandingTildeInPath, agentName: "Copilot", isBuiltin: true, isRecursive: true),
            SkillLocation(path: NSString(string: "~/.kimi-code/skills").expandingTildeInPath, agentName: "Kimi", isBuiltin: true, isRecursive: true),
            SkillLocation(path: NSString(string: "~/.pi/agent/skills").expandingTildeInPath, agentName: "Pi", isBuiltin: true, isRecursive: true),
            SkillLocation(path: NSString(string: "~/.junie/skills").expandingTildeInPath, agentName: "Junie", isBuiltin: true, isRecursive: true),
            SkillLocation(path: NSString(string: "~/.grok/skills").expandingTildeInPath, agentName: "Grok", isBuiltin: true, isRecursive: true),
            SkillLocation(path: NSString(string: "~/.kiro/skills").expandingTildeInPath, agentName: "Kiro", isBuiltin: true, isRecursive: true),
            SkillLocation(path: NSString(string: "~/.config/opencode/skills").expandingTildeInPath, agentName: "OpenCode", isBuiltin: true, isRecursive: true)
        ]
        
        for location in locations {
            loadedSkills.append(contentsOf: scanDirectory(location.path, agentName: location.agentName, isBuiltin: location.isBuiltin, recursive: location.isRecursive))
        }
        
        // Scan Plugins for various agents
        let pluginRoots = [
            NSString(string: "~/.gemini/config/plugins").expandingTildeInPath,
            NSString(string: "~/.cursor/plugins").expandingTildeInPath,
            NSString(string: "~/.claude/plugins").expandingTildeInPath,
            NSString(string: "~/.codex/plugins").expandingTildeInPath
        ]
        
        for root in pluginRoots {
            if let plugins = try? fm.contentsOfDirectory(atPath: root) {
                for plugin in plugins {
                    let pluginPath = (root as NSString).appendingPathComponent(plugin)
                    let skillsDir = (pluginPath as NSString).appendingPathComponent("skills")
                    
                    // Check if plugin itself is a skill
                    if fm.fileExists(atPath: (pluginPath as NSString).appendingPathComponent("SKILL.md")) {
                        loadedSkills.append(contentsOf: scanDirectory(pluginPath, agentName: "Plugin: \(plugin)", isBuiltin: true, shallow: true))
                    }
                    
                    // Check skills subdirectory
                    if fm.fileExists(atPath: skillsDir) {
                        loadedSkills.append(contentsOf: scanDirectory(skillsDir, agentName: "Plugin: \(plugin)", isBuiltin: true, recursive: true))
                    }
                }
            }
        }
        
        DispatchQueue.main.async {
            self.skills = loadedSkills
            self.updateAgentMappings()
        }
    }
    
    private func scanDirectory(_ path: String, agentName: String, isBuiltin: Bool, shallow: Bool = false, recursive: Bool = false) -> [Skill] {
        var results: [Skill] = []
        let fm = FileManager.default
        
        if shallow {
            let skillMdPath = (path as NSString).appendingPathComponent("SKILL.md")
            if fm.fileExists(atPath: skillMdPath) {
                let name = (path as NSString).lastPathComponent
                let content = (try? String(contentsOfFile: skillMdPath)) ?? ""
                let attributes = try? fm.attributesOfItem(atPath: path)
                let date = attributes?[.creationDate] as? Date ?? Date()
                results.append(Skill(name: name, description: content, path: path, isBuiltin: isBuiltin, agentName: agentName, source: path, dateAdded: date))
            }
            return results
        }
        
        if let items = try? fm.contentsOfDirectory(atPath: path) {
            for item in items {
                let itemPath = (path as NSString).appendingPathComponent(item)
                
                // Skip hidden directories except those we explicitly want
                if item.hasPrefix(".") && item != ".system" { continue }
                
                let skillMdPath = (itemPath as NSString).appendingPathComponent("SKILL.md")
                if fm.fileExists(atPath: skillMdPath) {
                    let content = (try? String(contentsOfFile: skillMdPath)) ?? ""
                    let attributes = try? fm.attributesOfItem(atPath: itemPath)
                    let date = attributes?[.creationDate] as? Date ?? Date()
                    results.append(Skill(name: item, description: content, path: itemPath, isBuiltin: isBuiltin, agentName: agentName, source: path, dateAdded: date))
                } else if recursive {
                    var isDir: ObjCBool = false
                    if fm.fileExists(atPath: itemPath, isDirectory: &isDir), isDir.boolValue {
                        results.append(contentsOf: scanDirectory(itemPath, agentName: agentName, isBuiltin: isBuiltin, recursive: true))
                    }
                }
            }
        }
        return results
    }
    
    private func updateAgentMappings() {
        // Placeholder for future agent-skill mapping logic
    }
    
    func deleteSkill(_ skill: Skill) {
        guard !skill.isBuiltin else { return }
        do {
            try FileManager.default.removeItem(atPath: skill.path)
            print("Successfully deleted skill at: \(skill.path)")
            loadSkills()
        } catch {
            print("Failed to delete skill at \(skill.path): \(error)")
        }
    }
    
    func deleteSkills(_ skillsToDelete: Set<Skill>) {
        for skill in skillsToDelete {
            if !skill.isBuiltin {
                do {
                    try FileManager.default.removeItem(atPath: skill.path)
                    print("Successfully deleted skill at: \(skill.path)")
                } catch {
                    print("Failed to delete skill at \(skill.path): \(error)")
                }
            }
        }
        loadSkills()
    }
    
    func deleteAgentDirectory(agentName: String) {
        // Find all unique source paths for this agent
        let sources = Set(skills.filter { $0.agentName == agentName }.map { $0.source })
        for source in sources {
            do {
                try FileManager.default.removeItem(atPath: source)
                print("Successfully deleted agent directory: \(source)")
            } catch {
                print("Failed to delete agent directory \(source): \(error)")
            }
        }
        loadSkills()
    }
    
    func addSkill(name: String, description: String) {
        let path = (globalSkillsPath as NSString).appendingPathComponent(name)
        let skillMdPath = (path as NSString).appendingPathComponent("SKILL.md")
        
        do {
            try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
            try description.write(toFile: skillMdPath, atomically: true, encoding: .utf8)
            loadSkills()
        } catch {
            print("Error creating skill: \(error)")
        }
    }
    
    var duplicates: [String: [Skill]] {
        Dictionary(grouping: skills, by: { $0.name }).filter { $0.value.count > 1 }
    }
    
    var availableAgents: [String] {
        Array(Set(skills.map { $0.agentName })).filter { $0 != "Global" }.sorted()
    }
}
