import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = SkillViewModel()
    @State private var sidebarSelection: SidebarItem? = .allSkills
    @State private var skillSelection = Set<Skill.ID>()
    @State private var searchText = ""
    @State private var agentFilter: String = "All Agents"
    @State private var sortOption: SortOption = .name
    @State private var showingAddSkill = false
    
    enum SidebarItem: Hashable {
        case allSkills
        case globalSkills
        case builtinSkills
        case duplicates
        case agents
    }
    
    enum SortOption: String, CaseIterable {
        case name = "Name"
        case recentlyAdded = "Recently Added"
    }
    
    var body: some View {
        NavigationSplitView {
            List(selection: $sidebarSelection) {
                Section("Library") {
                    NavigationLink(value: SidebarItem.allSkills) {
                        Label("All Skills", systemImage: "square.grid.2x2")
                    }
                    NavigationLink(value: SidebarItem.globalSkills) {
                        Label("Global Skills", systemImage: "globe")
                    }
                    NavigationLink(value: SidebarItem.builtinSkills) {
                        Label("Builtin Skills", systemImage: "briefcase")
                    }
                }
                
                Section("Analysis") {
                    NavigationLink(value: SidebarItem.duplicates) {
                        Label("Duplicates", systemImage: "doc.on.doc")
                            .badge(viewModel.duplicates.count)
                    }
                    NavigationLink(value: SidebarItem.agents) {
                        Label("Agents", systemImage: "person.2")
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 300)
        } content: {
            Group {
                switch sidebarSelection {
                case .allSkills, .globalSkills, .builtinSkills, .none:
                    SkillListView(
                        skills: filteredSkills,
                        selection: $skillSelection,
                        viewModel: viewModel,
                        agentFilter: agentFilter,
                        sortOption: $sortOption,
                        onAgentFilterChange: { agentFilter = $0 }
                    )
                case .duplicates:
                    DuplicateListView(viewModel: viewModel)
                case .agents:
                    AgentListView(viewModel: viewModel)
                }
            }
            .navigationSplitViewColumnWidth(min: 300, ideal: 350, max: 500)
        } detail: {
            if let selectedID = skillSelection.first,
               let skill = viewModel.skills.first(where: { $0.id == selectedID }) {
                SkillDetailView(skill: skill, viewModel: viewModel, selection: $skillSelection)
            } else {
                ContentUnavailableView("Select a Skill", systemImage: "square.stack.3d.up", description: Text("Choose a skill from the list to view its details."))
            }
        }
        .onChange(of: sidebarSelection) {
            skillSelection.removeAll()
            viewModel.navigationPath = NavigationPath()
        }
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search skills...")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: { viewModel.loadSkills() }) {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .help("Refresh skills list")
            }
            ToolbarItem(placement: .primaryAction) {
                Button(action: { showingAddSkill = true }) {
                    Label("Add Skill", systemImage: "plus")
                }
                .help("Add a new global skill")
            }
        }
        .sheet(isPresented: $showingAddSkill) {
            AddSkillView(viewModel: viewModel)
        }
    }
    
    var filteredSkills: [Skill] {
        var base: [Skill] = []
        switch sidebarSelection {
        case .allSkills, .none: base = viewModel.skills
        case .globalSkills: base = viewModel.skills.filter { !$0.isBuiltin }
        case .builtinSkills: base = viewModel.skills.filter { $0.isBuiltin }
        default: base = viewModel.skills
        }
        
        if agentFilter != "All Agents" {
            base = base.filter { $0.agentName == agentFilter }
        }
        
        if !searchText.isEmpty {
            base = base.filter { $0.name.localizedCaseInsensitiveContains(searchText) || $0.description.localizedCaseInsensitiveContains(searchText) }
        }
        
        switch sortOption {
        case .name:
            return base.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .recentlyAdded:
            return base.sorted { $0.dateAdded > $1.dateAdded }
        }
    }
}

struct SkillListView: View {
    let skills: [Skill]
    @Binding var selection: Set<Skill.ID>
    @ObservedObject var viewModel: SkillViewModel
    let agentFilter: String
    @Binding var sortOption: ContentView.SortOption
    let onAgentFilterChange: (String) -> Void
    
    @State private var skillToDelete: Skill?
    @State private var showingMultiDeleteConfirmation = false
    @State private var showingAgentDeleteConfirmation = false
    
    var selectedSkills: [Skill] {
        skills.filter { selection.contains($0.id) }
    }
    
    var deletableSelectedSkills: [Skill] {
        selectedSkills.filter { !$0.isBuiltin }
    }
    
    var body: some View {
        List(skills, selection: $selection) { skill in
            SkillRowView(skill: skill)
                .contextMenu {
                    if !skill.isBuiltin {
                        Button("Delete Skill", role: .destructive) {
                            skillToDelete = skill
                        }
                    }
                    Button("Show in Finder") {
                        NSWorkspace.shared.selectFile(skill.path, inFileViewerRootedAtPath: "")
                    }
                }
        }
        .navigationTitle("Skills")
        .navigationSubtitle(agentFilter == "All Agents" ? "" : "Filtering by \(agentFilter)")
        .onDeleteCommand {
            if !deletableSelectedSkills.isEmpty {
                showingMultiDeleteConfirmation = true
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Menu {
                    Picker("Sort By", selection: $sortOption) {
                        ForEach(ContentView.SortOption.allCases, id: \.self) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                } label: {
                    Label("Sort", systemImage: "arrow.up.arrow.down")
                }
                
                Menu {
                    Button {
                        onAgentFilterChange("All Agents")
                    } label: {
                        HStack {
                            Text("All Agents")
                            if agentFilter == "All Agents" { Image(systemName: "checkmark") }
                        }
                    }
                    Divider()
                    ForEach(viewModel.availableAgents, id: \.self) { agent in
                        Button {
                            onAgentFilterChange(agent)
                        } label: {
                            HStack {
                                Text(agent)
                                if agentFilter == agent { Image(systemName: "checkmark") }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                        Text(agentFilter)
                    }
                }
                
                if !selection.isEmpty {
                    Button(role: .destructive) {
                        showingMultiDeleteConfirmation = true
                    } label: {
                        Label("Delete Selected", systemImage: "trash")
                    }
                    .disabled(deletableSelectedSkills.isEmpty)
                    .help("Delete selected global skills")
                }
                
                if agentFilter != "All Agents" {
                    Button(role: .destructive) {
                        showingAgentDeleteConfirmation = true
                    } label: {
                        Label("Delete Agent Directory", systemImage: "folder.badge.minus")
                    }
                    .help("Delete all skills and the directory for \(agentFilter)")
                }
            }
        }
        .confirmationDialog(
            "Delete Agent Directory?",
            isPresented: $showingAgentDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Everything for \(agentFilter)", role: .destructive) {
                viewModel.deleteAgentDirectory(agentName: agentFilter)
                onAgentFilterChange("All Agents")
                selection.removeAll()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently delete all skill folders and the base directory for '\(agentFilter)'. This action cannot be undone.")
        }
        .confirmationDialog(
            "Delete Skills?",
            isPresented: $showingMultiDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete \(deletableSelectedSkills.count) Skills", role: .destructive) {
                viewModel.deleteSkills(Set(deletableSelectedSkills))
                selection.removeAll()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to permanently remove the \(deletableSelectedSkills.count) selected global skills?")
        }
        .confirmationDialog(
            "Are you sure you want to delete this skill?",
            isPresented: Binding(
                get: { skillToDelete != nil },
                set: { if !$0 { skillToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let skill = skillToDelete {
                    viewModel.deleteSkill(skill)
                    selection.remove(skill.id)
                }
            }
            Button("Cancel", role: .cancel) {
                skillToDelete = nil
            }
        } message: {
            if let skill = skillToDelete {
                Text("This will permanently remove the skill '\(skill.name)' from \(skill.path).")
            }
        }
    }
}

struct SkillRowView: View {
    let skill: Skill
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(skill.name).font(.headline)
                HStack {
                    Text(skill.agentName)
                        .font(.caption)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(4)
                    Text(skill.isBuiltin ? "Builtin" : "Global")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("•")
                    Text(skill.dateAdded, style: .date)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .padding(.vertical, 4)
    }
}

struct DuplicateListView: View {
    @ObservedObject var viewModel: SkillViewModel
    
    var body: some View {
        List {
            ForEach(Array(viewModel.duplicates.keys).sorted(), id: \.self) { name in
                Section(header: Text(name)) {
                    ForEach(viewModel.duplicates[name] ?? []) { skill in
                        VStack(alignment: .leading) {
                            HStack {
                                Text(skill.agentName).bold()
                                Text("(\(skill.isBuiltin ? "Builtin" : "Global"))").font(.caption)
                                Spacer()
                                Text(skill.dateAdded, style: .date)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Text(skill.path).font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Duplicates")
    }
}

struct SkillDetailView: View {
    let skill: Skill
    @ObservedObject var viewModel: SkillViewModel
    @Binding var selection: Set<Skill.ID>
    @State private var showingDeleteConfirmation = false
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(skill.name).font(.largeTitle).bold()
                        HStack {
                            Text(skill.agentName).font(.headline).foregroundColor(.blue)
                            Text("•")
                            Text(skill.isBuiltin ? "BUILTIN" : "GLOBAL").font(.caption).padding(4).background(Color.secondary.opacity(0.1)).cornerRadius(4)
                        }
                    }
                    Spacer()
                    
                    if !skill.isBuiltin {
                        Button(role: .destructive) {
                            showingDeleteConfirmation = true
                        } label: {
                            Label("Delete Skill", systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                    }
                }
                
                VStack(alignment: .leading) {
                    Text("Source Path").font(.caption).bold()
                    Text(skill.path).font(.caption).foregroundColor(.secondary)
                }
                
                VStack(alignment: .leading) {
                    Text("Added Date").font(.caption).bold()
                    Text(skill.dateAdded, style: .date)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Divider()
                
                Text("Description").font(.headline)
                Text(skill.description)
                    .font(.body)
                    .padding()
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(8)
                
                Divider()
                
                Text("Agent Access").font(.headline)
                ForEach(viewModel.agents) { agent in
                    HStack {
                        Image(systemName: "person.2.fill")
                        Text(agent.name)
                        Spacer()
                        Text("Access Allowed").font(.caption).foregroundColor(.green)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Details")
        .confirmationDialog(
            "Delete Skill?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                viewModel.deleteSkill(skill)
                selection.remove(skill.id)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to delete '\(skill.name)'?")
        }
    }
}

struct AgentListView: View {
    @ObservedObject var viewModel: SkillViewModel
    
    var body: some View {
        List(viewModel.agents) { agent in
            VStack(alignment: .leading) {
                Text(agent.name).font(.headline)
                Text("Has access to all skills (default policy)").font(.subheadline).foregroundColor(.secondary)
            }
            .padding(.vertical, 4)
        }
        .navigationTitle("Agents")
    }
}

struct AddSkillView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var viewModel: SkillViewModel
    @State private var name = ""
    @State private var description = "name: \ndescription: \n"
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Add New Global Skill").font(.title)
            
            Form {
                TextField("Skill Name", text: $name)
                TextEditor(text: $description)
                    .frame(height: 200)
                    .border(Color.secondary.opacity(0.2))
            }
            
            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Button("Add") {
                    viewModel.addSkill(name: name, description: description)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(name.isEmpty)
            }
        }
        .padding()
        .frame(width: 400)
    }
}
