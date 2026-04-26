//
//  Models.swift
//  FBPageManager
//
//  Created on 2024.
//

import Foundation

enum PostStatus: String, Codable {
    case draft = "Draft"
    case scheduled = "Scheduled"
    case published = "Published"
    case failed = "Failed"
}

struct FacebookPage: Identifiable, Codable, Equatable {
    var id: String { pageId }
    let name: String
    let pageId: String
    var accessToken: String
    var isActive: Bool = true
}

struct Post: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    let content: String
    let pageId: String
    var imageUrl: String?
    var scheduledDate: Date
    var status: PostStatus = .draft
    var publishedDate: Date?
    var errorMessage: String?
}

struct AutoPostSettings: Codable {
    var isEnabled: Bool = false
    var postingTimes: [DateComponents] = []
    var daysOfWeek: Set<Int> = [] // 0 = Sunday, 6 = Saturday
    var contentSources: [ContentSource] = []
}

struct ContentSource: Codable {
    enum SourceType: String, Codable {
        case rss
        case folder
        case api
    }
    
    let type: SourceType
    let url: String? // For RSS or API
    let folderPath: String? // For local folder
    var isActive: Bool = true
}

class AppViewModel: ObservableObject {
    @Published var pages: [FacebookPage] = []
    @Published var posts: [Post] = []
    @Published var autoPostSettings: AutoPostSettings = AutoPostSettings()
    
    private let pagesKey = "saved_pages"
    private let postsKey = "saved_posts"
    private let settingsKey = "auto_post_settings"
    
    init() {
        loadData()
        startAutoPostScheduler()
    }
    
    func addPage(name: String, pageId: String, accessToken: String) {
        let newPage = FacebookPage(name: name, pageId: pageId, accessToken: accessToken)
        pages.append(newPage)
        saveData()
    }
    
    func removePage(_ page: FacebookPage) {
        pages.removeAll { $0.id == page.id }
        posts.removeAll { $0.pageId == page.id }
        saveData()
    }
    
    func updatePage(_ page: FacebookPage) {
        if let index = pages.firstIndex(where: { $0.id == page.id }) {
            pages[index] = page
            saveData()
        }
    }
    
    func createPost(content: String, pageId: String, scheduledDate: Date, isDraft: Bool = false) {
        let post = Post(
            content: content,
            pageId: pageId,
            scheduledDate: scheduledDate,
            status: isDraft ? .draft : .scheduled
        )
        posts.append(post)
        saveData()
    }
    
    func updatePost(_ post: Post) {
        if let index = posts.firstIndex(where: { $0.id == post.id }) {
            posts[index] = post
            saveData()
        }
    }
    
    func deletePost(_ post: Post) {
        posts.removeAll { $0.id == post.id }
        saveData()
    }
    
    func publishPost(_ post: Post) async {
        guard let page = pages.first(where: { $0.pageId == post.pageId }) else {
            return
        }
        
        do {
            try await FacebookAPI.shared.createPost(
                pageId: page.pageId,
                accessToken: page.accessToken,
                message: post.content,
                scheduledTime: post.scheduledDate
            )
            
            if let index = posts.firstIndex(where: { $0.id == post.id }) {
                posts[index].status = .published
                posts[index].publishedDate = Date()
            }
        } catch {
            if let index = posts.firstIndex(where: { $0.id == post.id }) {
                posts[index].status = .failed
                posts[index].errorMessage = error.localizedDescription
            }
        }
        
        saveData()
    }
    
    func updateAutoPostSettings(_ settings: AutoPostSettings) {
        autoPostSettings = settings
        saveData()
    }
    
    private func saveData() {
        if let pagesData = try? JSONEncoder().encode(pages) {
            UserDefaults.standard.set(pagesData, forKey: pagesKey)
        }
        
        if let postsData = try? JSONEncoder().encode(posts) {
            UserDefaults.standard.set(postsData, forKey: postsKey)
        }
        
        if let settingsData = try? JSONEncoder().encode(autoPostSettings) {
            UserDefaults.standard.set(settingsData, forKey: settingsKey)
        }
    }
    
    private func loadData() {
        if let pagesData = UserDefaults.standard.data(forKey: pagesKey),
           let decodedPages = try? JSONDecoder().decode([FacebookPage].self, from: pagesData) {
            pages = decodedPages
        }
        
        if let postsData = UserDefaults.standard.data(forKey: postsKey),
           let decodedPosts = try? JSONDecoder().decode([Post].self, from: postsData) {
            posts = decodedPosts
        }
        
        if let settingsData = UserDefaults.standard.data(forKey: settingsKey),
           let decodedSettings = try? JSONDecoder().decode(AutoPostSettings.self, from: settingsData) {
            autoPostSettings = decodedSettings
        }
    }
    
    private func startAutoPostScheduler() {
        // Check every minute for posts that need to be published
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.checkScheduledPosts()
        }
    }
    
    private func checkScheduledPosts() {
        let now = Date()
        let postsToPublish = posts.filter { 
            $0.status == .scheduled && $0.scheduledDate <= now 
        }
        
        for post in postsToPublish {
            Task {
                await publishPost(post)
            }
        }
    }
}
