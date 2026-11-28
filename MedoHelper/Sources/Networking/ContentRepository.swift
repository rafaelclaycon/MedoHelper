//
//  ContentRepository.swift
//  MedoHelper
//
//  Created by Rafael Schmitt on 25/10/24.
//

import Foundation

protocol ContentRepositoryProtocol {

    func create(content: MedoContent) async throws -> CreateContentResponse?

    func update(content: MedoContent) async throws

    func delete(contentId: String, contentType: ContentType) async throws

    /// Sends the MP3 to the server, which saves it as `<contentId>.mp3` in `Public/sounds` or
    /// `Public/songs` and replaces any file already there.
    func uploadFile(at fileURL: URL, contentType: ContentType, contentId: String) async throws
}

final class ContentRepository: ContentRepositoryProtocol {

    private let apiClient: APIClient

    init(
        apiClient: APIClient = APIClient()
    ) {
        self.apiClient = apiClient
    }

    func create(content: MedoContent) async throws -> CreateContentResponse? {
        let endpoint = content.contentType == .sound ? "create-sound" : "create-song"
        let url = URL(string: serverPath + "v3/\(endpoint)")!
        return try await apiClient.post(data: content, to: url, password: Secrets.assetOperationPassword)
    }

    func update(content: MedoContent) async throws {
        let url = URL(string: serverPath + "v3/update-content")!
        let _ = try await apiClient.put(in: url, data: content, password: Secrets.assetOperationPassword)
    }

    func delete(contentId: String, contentType: ContentType) async throws {
        let endpoint = contentType == .sound ? "sound" : "song"
        let url = URL(string: serverPath + "v3/\(endpoint)/\(contentId)")!
        let _ = try await apiClient.delete(in: url, data: nil as String?, password: Secrets.assetOperationPassword)
    }

    func uploadFile(at fileURL: URL, contentType: ContentType, contentId: String) async throws {
        let type = contentType == .sound ? "sound" : "song"
        let url = URL(string: serverPath + "v4/content-file/\(type)/\(contentId)")!
        var request = URLRequest(url: url, password: Secrets.assetOperationPassword)
        request.httpMethod = "POST"
        request.setValue("audio/mpeg", forHTTPHeaderField: "Content-Type")

        // Files picked with `fileImporter` can only be read inside this.
        let isAccessing = fileURL.startAccessingSecurityScopedResource()
        defer {
            if isAccessing {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }

        let (data, response) = try await URLSession.shared.upload(for: request, fromFile: fileURL)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIClientError.badResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            // Vapor explains its refusals in `reason`. nginx answers a file over its size
            // limit with an HTML page instead.
            let reason = (try? JSONDecoder().decode(ServerErrorBody.self, from: data))?.reason
            throw ContentFileUploadError.refused(statusCode: httpResponse.statusCode, reason: reason)
        }
    }
}

private struct ServerErrorBody: Decodable {
    let reason: String
}

enum ContentFileUploadError: Error {

    case refused(statusCode: Int, reason: String?)
}

extension ContentFileUploadError: LocalizedError {

    var errorDescription: String? {
        switch self {
        case .refused(let statusCode, let reason):
            if let reason {
                return "O servidor recusou o arquivo (\(statusCode)): \(reason)"
            }
            if statusCode == 413 {
                return "O servidor recusou o arquivo por ser grande demais (413). Confira o client_max_body_size do nginx."
            }
            return "O servidor recusou o arquivo (\(statusCode))."
        }
    }
}
