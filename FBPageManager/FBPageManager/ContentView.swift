//
//  ContentView.swift
//  FBPageManager
//
//  Created on 2024.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = AppViewModel()
    @State private var showingAddPageSheet = false
    @State private var showingNewPostSheet = false
    @State private var selectedPage: FacebookPage?
    
    var body: some View {
        NavigationView {
            // Sidebar - Page List
            List(viewModel.pages, selection: $selectedPage) { page in
                VStack(alignment: .leading) {
                    Text(page.name)
                        .font(.headline)
                    Text(page.pageId)
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }
            .frame(minWidth: 250)
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button(action: { showingAddPageSheet = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            
            // Main Content Area
            if let page = selectedPage {
                PageDetailView(page: page, posts: viewModel.posts.filter { $0.pageId == page.pageId })
            } else {
                Text("Select a page or add a new one")
                    .foregroundColor(.gray)
            }
        }
        .sheet(isPresented: $showingAddPageSheet) {
            AddPageSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $showingNewPostSheet) {
            NewPostSheet(viewModel: viewModel, page: selectedPage)
        }
    }
}

struct PageDetailView: View {
    let page: FacebookPage
    let posts: [Post]
    @State private var showingNewPostSheet = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading) {
                    Text(page.name)
                        .font(.title)
                    Text(page.pageId)
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
                
                Spacer()
                
                Button("New Post") {
                    showingNewPostSheet = true
                }
                .buttonStyle(.borderedProminent)
            }
            
            Divider()
            
            Text("Scheduled Posts")
                .font(.headline)
            
            if posts.isEmpty {
                Text("No posts scheduled")
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                List(posts) { post in
                    PostRowView(post: post)
                }
            }
        }
        .padding()
        .sheet(isPresented: $showingNewPostSheet) {
            NewPostSheet(viewModel: AppViewModel(), page: page)
        }
    }
}

struct PostRowView: View {
    let post: Post
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(post.content)
                .lineLimit(3)
            HStack {
                Text("Scheduled: \(formatDate(post.scheduledDate))")
                    .font(.caption)
                    .foregroundColor(.blue)
                Spacer()
                StatusBadge(status: post.status)
            }
        }
        .padding(.vertical, 4)
    }
    
    func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct StatusBadge: View {
    let status: PostStatus
    
    var body: some View {
        Text(status.rawValue)
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(colorForStatus)
            .foregroundColor(.white)
            .cornerRadius(4)
    }
    
    var colorForStatus: Color {
        switch status {
        case .scheduled:
            return .orange
        case .published:
            return .green
        case .failed:
            return .red
        case .draft:
            return .gray
        }
    }
}

struct AddPageSheet: View {
    @ObservedObject var viewModel: AppViewModel
    @Environment(\.dismiss) var dismiss
    @State private var pageName = ""
    @State private var pageId = ""
    @State private var accessToken = ""
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Add New Facebook Page")
                .font(.title2)
            
            Form {
                TextField("Page Name", text: $pageName)
                TextField("Page ID", text: $pageId)
                SecureField("Access Token", text: $accessToken)
            }
            .frame(width: 400)
            
            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                
                Button("Add Page") {
                    viewModel.addPage(name: pageName, pageId: pageId, accessToken: accessToken)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(pageName.isEmpty || pageId.isEmpty || accessToken.isEmpty)
            }
        }
        .padding()
    }
}

struct NewPostSheet: View {
    @ObservedObject var viewModel: AppViewModel
    @Environment(\.dismiss) var dismiss
    let page: FacebookPage?
    @State private var content = ""
    @State private var scheduledDate = Date()
    @State private var isDraft = false
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Create New Post")
                .font(.title2)
            
            if let page = page {
                Text("Posting to: \(page.name)")
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            
            Form {
                TextEditor(text: $content)
                    .frame(height: 150)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
                
                DatePicker("Schedule For", selection: $scheduledDate, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                
                Toggle("Save as Draft", isOn: $isDraft)
            }
            .frame(width: 450)
            
            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                
                Button("Schedule Post") {
                    if let page = page {
                        viewModel.createPost(content: content, pageId: page.pageId, scheduledDate: scheduledDate, isDraft: isDraft)
                    }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(content.isEmpty || page == nil)
            }
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
