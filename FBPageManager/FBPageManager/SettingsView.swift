//
//  SettingsView.swift
//  FBPageManager
//
//  Created on 2024.
//

import SwiftUI

struct SettingsView: View {
    @StateObject private var viewModel = AppViewModel()
    @StateObject private var autoPostManager = AutoPostManager.shared
    
    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gear")
                }
            
            AutoPostSettingsView()
                .tabItem {
                    Label("Auto Post", systemImage: "clock.arrow.circlepath")
                }
            
            ContentSourcesView()
                .tabItem {
                    Label("Content Sources", systemImage: "folder.badge.plus")
                }
        }
        .frame(width: 600, height: 500)
    }
}

struct GeneralSettingsView: View {
    @AppStorage("default_posting_time") private var defaultPostingTime = Date()
    @AppStorage("notifications_enabled") private var notificationsEnabled = true
    
    var body: some View {
        Form {
            Section("Posting") {
                DatePicker("Default Posting Time", selection: $defaultPostingTime, displayedComponents: .hourAndMinute)
            }
            
            Section("Notifications") {
                Toggle("Enable Notifications", isOn: $notificationsEnabled)
                Text("Get notified when posts are published or fail")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            
            Section("Data") {
                Button("Export Data") {
                    exportData()
                }
                
                Button("Import Data") {
                    importData()
                }
                
                Button("Clear All Data", role: .destructive) {
                    clearAllData()
                }
            }
        }
        .padding()
    }
    
    private func exportData() {
        // Implementation for exporting data
        print("Export data")
    }
    
    private func importData() {
        // Implementation for importing data
        print("Import data")
    }
    
    private func clearAllData() {
        UserDefaults.standard.removeObject(forKey: "saved_pages")
        UserDefaults.standard.removeObject(forKey: "saved_posts")
        UserDefaults.standard.removeObject(forKey: "auto_post_settings")
    }
}

struct AutoPostSettingsView: View {
    @ObservedObject var autoPostManager = AutoPostManager.shared
    @State private var isEnabled = false
    @State private var selectedDays: Set<Int> = []
    @State private var postingTimes: [DateComponents] = []
    @State private var showingAddTimeSheet = false
    
    let daysOfWeek = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    
    var body: some View {
        Form {
            Section("Schedule") {
                Toggle("Enable Auto Posting", isOn: $isEnabled)
                    .onChange(of: isEnabled) { newValue in
                        if newValue {
                            autoPostManager.startScheduler()
                        } else {
                            autoPostManager.stopScheduler()
                        }
                    }
                
                if isEnabled {
                    VStack(alignment: .leading) {
                        Text("Days of Week")
                            .font(.headline)
                        
                        HStack(spacing: 8) {
                            ForEach(Array(daysOfWeek.enumerated()), id: \.offset) { index, day in
                                Button(day) {
                                    if selectedDays.contains(index + 1) {
                                        selectedDays.remove(index + 1)
                                    } else {
                                        selectedDays.insert(index + 1)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .foregroundColor(selectedDays.contains(index + 1) ? .white : .primary)
                                .background(selectedDays.contains(index + 1) ? Color.blue : Color.gray.opacity(0.2))
                                .cornerRadius(4)
                            }
                        }
                    }
                    
                    VStack(alignment: .leading) {
                        Text("Posting Times")
                            .font(.headline)
                        
                        if postingTimes.isEmpty {
                            Text("No times scheduled")
                                .foregroundColor(.gray)
                        } else {
                            ForEach(postingTimes.indices, id: \.self) { index in
                                HStack {
                                    if let hour = postingTimes[index].hour,
                                       let minute = postingTimes[index].minute {
                                        Text(String(format: "%02d:%02d", hour, minute))
                                    }
                                    
                                    Spacer()
                                    
                                    Button("Remove", role: .destructive) {
                                        postingTimes.remove(at: index)
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                        
                        Button("Add Time") {
                            showingAddTimeSheet = true
                        }
                        .buttonStyle(.bordered)
                    }
                    
                    if let nextRun = autoPostManager.nextScheduledRun {
                        HStack {
                            Image(systemName: "clock")
                                .foregroundColor(.blue)
                            Text("Next scheduled: \(formatDate(nextRun))")
                                .font(.caption)
                        }
                    }
                }
            }
        }
        .padding()
        .sheet(isPresented: $showingAddTimeSheet) {
            AddTimeSheet(times: $postingTimes)
        }
    }
    
    func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct AddTimeSheet: View {
    @Binding var times: [DateComponents]
    @Environment(\.dismiss) var dismiss
    @State private var selectedTime = Date()
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Add Posting Time")
                .font(.title2)
            
            DatePicker("Time", selection: $selectedTime, displayedComponents: .hourAndMinute)
            
            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                
                Button("Add") {
                    let components = Calendar.current.dateComponents([.hour, .minute], from: selectedTime)
                    times.append(components)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
    }
}

struct ContentSourcesView: View {
    @State private var sources: [ContentSource] = []
    @State private var showingAddSourceSheet = false
    
    var body: some View {
        VStack {
            List(sources) { source in
                HStack {
                    VStack(alignment: .leading) {
                        Text(sourceTypeDisplayName(source.type))
                            .font(.headline)
                        Text(source.url ?? source.folderPath ?? "")
                            .font(.caption)
                            .foregroundColor(.gray)
                            .lineLimit(1)
                    }
                    
                    Spacer()
                    
                    Toggle("", isOn: Binding(
                        get: { source.isActive },
                        set: { _ in toggleSourceActive(source) }
                    ))
                }
            }
            
            HStack {
                Spacer()
                Button("Add Source") {
                    showingAddSourceSheet = true
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .sheet(isPresented: $showingAddSourceSheet) {
            AddContentSourceSheet(sources: $sources)
        }
    }
    
    func sourceTypeDisplayName(_ type: ContentSource.SourceType) -> String {
        switch type {
        case .rss: return "RSS Feed"
        case .folder: return "Local Folder"
        case .api: return "API Endpoint"
        }
    }
    
    func toggleSourceActive(_ source: ContentSource) {
        if let index = sources.firstIndex(where: { $0 == source }) {
            sources[index].isActive.toggle()
        }
    }
}

struct AddContentSourceSheet: View {
    @Binding var sources: [ContentSource]
    @Environment(\.dismiss) var dismiss
    @State private var selectedType: ContentSource.SourceType = .rss
    @State private var url = ""
    @State private var folderPath = ""
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Add Content Source")
                .font(.title2)
            
            Picker("Type", selection: $selectedType) {
                Text("RSS Feed").tag(ContentSource.SourceType.rss)
                Text("Local Folder").tag(ContentSource.SourceType.folder)
                Text("API Endpoint").tag(ContentSource.SourceType.api)
            }
            .pickerStyle(.segmented)
            
            Form {
                if selectedType == .folder {
                    TextField("Folder Path", text: $folderPath)
                    Button("Browse...") {
                        selectFolder()
                    }
                } else {
                    TextField("URL", text: $url)
                }
            }
            
            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                
                Button("Add") {
                    let source = ContentSource(
                        type: selectedType,
                        url: selectedType == .folder ? nil : url,
                        folderPath: selectedType == .folder ? folderPath : nil
                    )
                    sources.append(source)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled((selectedType == .folder && folderPath.isEmpty) || 
                         (selectedType != .folder && url.isEmpty))
            }
        }
        .padding()
    }
    
    func selectFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        
        if panel.runModal() == .OK, let url = panel.url {
            folderPath = url.path
        }
    }
}

#Preview {
    SettingsView()
}
