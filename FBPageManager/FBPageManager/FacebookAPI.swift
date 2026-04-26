//
//  FacebookAPI.swift
//  FBPageManager
//
//  Created on 2024.
//

import Foundation

class FacebookAPI {
    static let shared = FacebookAPI()
    
    private let baseURL = "https://graph.facebook.com/v18.0"
    
    private init() {}
    
    /// Create a post on a Facebook Page
    /// - Parameters:
    ///   - pageId: The ID of the Facebook Page
    ///   - accessToken: Page access token with publish_pages permission
    ///   - message: The content of the post
    ///   - imageUrl: Optional URL to an image to include in the post
    ///   - scheduledTime: Optional time to schedule the post (Unix timestamp)
    func createPost(
        pageId: String,
        accessToken: String,
        message: String,
        imageUrl: String? = nil,
        scheduledTime: Date? = nil
    ) async throws -> PostResponse {
        
        var params: [String: Any] = [
            "message": message,
            "access_token": accessToken
        ]
        
        if let imageUrl = imageUrl {
            params["link"] = imageUrl
        }
        
        if let scheduledTime = scheduledTime {
            let timestamp = Int(scheduledTime.timeIntervalSince1970)
            params["published"] = false
            params["scheduled_publish_time"] = timestamp
        }
        
        let url = "\(baseURL)/\(pageId)/feed"
        return try await makeRequest(url: url, method: "POST", parameters: params)
    }
    
    /// Get posts from a Facebook Page
    func getPagePosts(pageId: String, accessToken: String, limit: Int = 25) async throws -> PostsResponse {
        let url = "\(baseURL)/\(pageId)/posts"
        let params: [String: Any] = [
            "access_token": accessToken,
            "limit": limit
        ]
        return try await makeRequest(url: url, method: "GET", parameters: params)
    }
    
    /// Upload a photo to a Facebook Page
    func uploadPhoto(
        pageId: String,
        accessToken: String,
        photoData: Data,
        caption: String? = nil
    ) async throws -> PhotoResponse {
        
        let url = "\(baseURL)/\(pageId)/photos"
        
        // For photo uploads, we need to use multipart form data
        return try await uploadMultipart(
            url: url,
            accessToken: accessToken,
            photoData: photoData,
            caption: caption
        )
    }
    
    /// Delete a post
    func deletePost(postId: String, accessToken: String) async throws -> Bool {
        let url = "\(baseURL)/\(postId)"
        let params: [String: Any] = ["access_token": accessToken]
        let response = try await makeRequest(url: url, method: "DELETE", parameters: params)
        return response.success ?? false
    }
    
    // MARK: - Private Methods
    
    private func makeRequest<T: Decodable>(url: String, method: String, parameters: [String: Any]) async throws -> T {
        var components = URLComponents(string: url)!
        
        if method == "GET" || method == "DELETE" {
            components.queryItems = parameters.map { URLQueryItem(name: $0.key, value: "\($0.value)") }
        }
        
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        
        if method == "POST" {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: parameters)
        }
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw try JSONDecoder().decode(APIError.self, from: data)
        }
        
        return try JSONDecoder().decode(T.self, from: data)
    }
    
    private func uploadMultipart<T: Decodable>(
        url: String,
        accessToken: String,
        photoData: Data,
        caption: String?
    ) async throws -> T {
        
        let boundary = UUID().uuidString
        var request = URLRequest(url: URL(string: url)!)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        
        var body = Data()
        
        // Add access token
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"access_token\"\r\n\r\n".data(using: .utf8)!)
        body.append("\(accessToken)\r\n".data(using: .utf8)!)
        
        // Add caption if provided
        if let caption = caption {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"caption\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(caption)\r\n".data(using: .utf8)!)
        }
        
        // Add photo
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"source\"; filename=\"photo.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(photoData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        
        request.httpBody = body
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw try JSONDecoder().decode(APIError.self, from: data)
        }
        
        return try JSONDecoder().decode(T.self, from: data)
    }
}

// MARK: - Response Models

struct PostResponse: Codable {
    let id: String?
    let success: Bool?
}

struct PostsResponse: Codable {
    let data: [PostData]?
    let paging: PagingInfo?
}

struct PostData: Codable {
    let id: String
    let message: String?
    let createdTime: String?
    
    enum CodingKeys: String, CodingKey {
        case id
        case message
        case createdTime = "created_time"
    }
}

struct PagingInfo: Codable {
    let previous: String?
    let next: String?
}

struct PhotoResponse: Codable {
    let id: String?
    let postId: String?
    
    enum CodingKeys: String, CodingKey {
        case id
        case postId = "post_id"
    }
}

// MARK: - Error Handling

enum APIError: Error, Codable, LocalizedError {
    case invalidResponse
    case authenticationFailed
    case permissionDenied
    case rateLimited
    case unknown(ErrorResponse)
    
    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from server"
        case .authenticationFailed:
            return "Authentication failed. Please check your access token."
        case .permissionDenied:
            return "Permission denied. Ensure your app has the required permissions."
        case .rateLimited:
            return "Rate limit exceeded. Please try again later."
        case .unknown(let error):
            return error.message ?? "An unknown error occurred"
        }
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let errorResponse = try? container.decode(ErrorResponse.self)
        
        if let error = errorResponse {
            switch error.code {
            case 190:
                self = .authenticationFailed
            case 200:
                self = .permissionDenied
            case 4, 17:
                self = .rateLimited
            default:
                self = .unknown(error)
            }
        } else {
            self = .invalidResponse
        }
    }
}

struct ErrorResponse: Codable {
    let code: Int
    let message: String?
    let type: String?
}
