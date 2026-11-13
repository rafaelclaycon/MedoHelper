//
//  URLRequest+Password.swift
//  MedoHelper
//

import Foundation

extension URLRequest {

    /// A request that sends an admin route's password in the `Authorization` header.
    /// The password never goes in the URL, so it stays out of the server's access logs.
    init(url: URL, password: String?) {
        self.init(url: url)
        if let password {
            setValue("Bearer \(password)", forHTTPHeaderField: "Authorization")
        }
    }
}
