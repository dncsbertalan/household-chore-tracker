//
//  APIError.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 08..
//

import Foundation

nonisolated enum APIError: LocalizedError {
    case invalidResponse
    case decodingFailed(Error)
    case unauthorized           // 401
    case forbidden              // 403
    case notFound               // 404
    case conflict(String?)      // 409, with the server's explanation when it sends one
    case rateLimited(retryAfter: Int?) // 429
    case serverError(Int)       // 500-599
    case clientError(Int, String?) // 400, 422, etc.
    case noInternet
    case timeout

    static func from(statusCode: Int, data: Data) -> APIError {
        let body = try? JSONDecoder().decode(ErrorResponse.self, from: data)
        let message = body?.message ?? body?.detail

        switch statusCode {
        case 401: return .unauthorized
        case 403: return .forbidden
        case 404: return .notFound
        case 409: return .conflict(message)
        case 429: return .rateLimited(retryAfter: nil)
        case 400, 422: return .clientError(statusCode, message)
        case 500...599: return .serverError(statusCode)
        default: return .clientError(statusCode, message)
        }
    }

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Invalid server response."
        case .decodingFailed: return "Failed to parse server data."
        case .unauthorized: return "Session expired. Please sign in again."
        case .forbidden: return "You do not have permission."
        case .notFound: return "The requested resource was not found."
        case .conflict(let msg): return msg ?? "A conflict occurred. Try again."
        case .rateLimited: return "Too many requests. Please wait."
        case .serverError(let code): return "Server error (\(code)). Try again later."
        case .clientError(_, let msg): return msg ?? "Something went wrong."
        case .noInternet: return "No internet connection."
        case .timeout: return "Request timed out."
        }
    }
}

