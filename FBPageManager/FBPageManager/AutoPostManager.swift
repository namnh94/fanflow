//
//  AutoPostManager.swift
//  FBPageManager
//
//  Created on 2024.
//

import Foundation
import AppKit

class AutoPostManager: ObservableObject {
    static let shared = AutoPostManager()
    
    @Published var isRunning = false
    @Published var lastRunDate: Date?
    @Published var nextScheduledRun: Date?
    @Published var processedSources: [String] = []
    
    private var timer: Timer?
    private let fileManager = FileManager.default
    
    private init() {}
    
    func startScheduler() {
        guard !isRunning else { return }
        
        isRunning = true
        
        // Check every 5 minutes for new content
        timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            self?.checkAndCreatePosts()
        }
        
        // Also do an initial check
        checkAndCreatePosts()
    }
    
    func stopScheduler() {
        timer?.invalidate()
        timer = nil
        isRunning = false
    }
    
    func checkAndCreatePosts() {
        let settings = loadAutoPostSettings()
        
        guard settings.isEnabled else {
            return
        }
        
        // Check if current time matches scheduled posting times
        let now = Date()
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute, .weekday], from: now)
        
        guard shouldPostNow(components: components, settings: settings) else {
            return
        }
        
        // Process each content source
        for source in settings.contentSources where source.isActive {
            processContentSource(source)
        }
        
        lastRunDate = now
        updateNextScheduledRun(settings: settings)
    }
    
    private func shouldPostNow(components: DateComponents, settings: AutoPostSettings) -> Bool {
        // Check if today is a scheduled day
        guard let weekday = components.weekday,
              settings.daysOfWeek.contains(weekday) else {
            return false
        }
        
        // Check if current time matches any scheduled posting time
        guard let hour = components.hour, let minute = components.minute else {
            return false
        }
        
        for time in settings.postingTimes {
            if time.hour == hour && time.minute == minute {
                return true
            }
        }
        
        return false
    }
    
    private func processContentSource(_ source: ContentSource) {
        switch source.type {
        case .rss:
            processRSSSource(source)
        case .folder:
            processFolderSource(source)
        case .api:
            processAPISource(source)
        }
    }
    
    private func processRSSSource(_ source: ContentSource) {
        guard let url = URL(string: source.url ?? "") else { return }
        
        // Fetch and parse RSS feed
        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let data = data, error == nil else { return }
            
            if let items = self?.parseRSSFeed(data) {
                for item in items {
                    self?.createPostFromContent(item.content, pages: self?.getAllActivePages() ?? [])
                }
            }
        }.resume()
    }
    
    private func processFolderSource(_ source: ContentSource) {
        guard let folderPath = source.folderPath,
              fileManager.fileExists(atPath: folderPath) else {
            return
        }
        
        do {
            let files = try fileManager.contentsOfDirectory(atPath: folderPath)
            let textFiles = files.filter { $0.hasSuffix(".txt") || $0.hasSuffix(".md") }
            
            for file in textFiles {
                let filePath = folderPath + "/" + file
                if let content = try? String(contentsOfFile: filePath, encoding: .utf8) {
                    createPostFromContent(content, pages: getAllActivePages())
                    
                    // Move processed file to archive
                    let archivePath = folderPath + "/_processed"
                    try? fileManager.createDirectory(atPath: archivePath, withIntermediateDirectories: true)
                    try? fileManager.moveItem(atPath: filePath, toPath: archivePath + "/" + file)
                }
            }
        } catch {
            print("Error processing folder: \(error)")
        }
    }
    
    private func processAPISource(_ source: ContentSource) {
        guard let url = URL(string: source.url ?? "") else { return }
        
        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let data = data, error == nil else { return }
            
            if let items = self?.parseAPIResponse(data) {
                for item in items {
                    self?.createPostFromContent(item.content, pages: self?.getAllActivePages() ?? [])
                }
            }
        }.resume()
    }
    
    private func parseRSSFeed(_ data: Data) -> [ContentItem]? {
        // Simple RSS parser - in production, use a proper XML parser
        guard let xml = String(data: data, encoding: .utf8) else { return nil }
        
        var items: [ContentItem] = []
        let lines = xml.components(separatedBy: "<item>")
        
        for line in lines.dropFirst() {
            if let titleStart = line.range(of: "<title>")?.upperBound,
               let titleEnd = line.range(of: "</title>")?.lowerBound {
                let title = String(line[titleStart..<titleEnd]).trimmingCharacters(in: .whitespacesAndNewlines)
                
                if let descStart = line.range(of: "<description>")?.upperBound,
                   let descEnd = line.range(of: "</description>")?.lowerBound {
                    let description = String(line[descStart..<descEnd]).trimmingCharacters(in: .whitespacesAndNewlines)
                    
                    items.append(ContentItem(title: title, content: "\(title)\n\n\(description)"))
                }
            }
        }
        
        return items.isEmpty ? nil : items
    }
    
    private func parseAPIResponse(_ data: Data) -> [ContentItem]? {
        // Parse JSON API response
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let itemsArray = json["items"] as? [[String: Any]] else {
            return nil
        }
        
        var items: [ContentItem] = []
        for itemDict in itemsArray {
            if let content = itemDict["content"] as? String {
                let title = itemDict["title"] as? String ?? ""
                items.append(ContentItem(title: title, content: content))
            }
        }
        
        return items.isEmpty ? nil : items
    }
    
    private func createPostFromContent(_ content: String, pages: [FacebookPage]) {
        // Create posts for all active pages
        for page in pages {
            // Schedule post for immediate publishing or next available slot
            let viewModel = AppViewModel()
            viewModel.createPost(
                content: content,
                pageId: page.pageId,
                scheduledDate: Date(),
                isDraft: false
            )
        }
    }
    
    private func getAllActivePages() -> [FacebookPage] {
        // Load saved pages from UserDefaults
        guard let pagesData = UserDefaults.standard.data(forKey: "saved_pages"),
              let pages = try? JSONDecoder().decode([FacebookPage].self, from: pagesData) else {
            return []
        }
        
        return pages.filter { $0.isActive }
    }
    
    private func loadAutoPostSettings() -> AutoPostSettings {
        guard let settingsData = UserDefaults.standard.data(forKey: "auto_post_settings"),
              let settings = try? JSONDecoder().decode(AutoPostSettings.self, from: settingsData) else {
            return AutoPostSettings()
        }
        
        return settings
    }
    
    private func updateNextScheduledRun(settings: AutoPostSettings) {
        // Calculate next scheduled run time
        let calendar = Calendar.current
        let now = Date()
        
        var nextRun: Date?
        
        for time in settings.postingTimes {
            var components = calendar.dateComponents([.year, .month, .day], from: now)
            components.hour = time.hour
            components.minute = time.minute
            
            if let candidate = calendar.date(from: components), candidate > now {
                if nextRun == nil || candidate < nextRun! {
                    nextRun = candidate
                }
            }
        }
        
        self.nextScheduledRun = nextRun
    }
}

struct ContentItem {
    let title: String
    let content: String
}
