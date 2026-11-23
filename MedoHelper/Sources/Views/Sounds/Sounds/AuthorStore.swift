//
//  AuthorStore.swift
//  MedoHelper
//
//  Created by Rafael Schmitt on 22/11/26.
//

import Foundation
import Observation

/// The server's authors, shared by the Autores tab and the Sons e Músicas edit sheet.
/// `MainView` owns it and puts it in the environment. Sons e Músicas refreshes it when
/// the tab appears, and the Autores tab refreshes it after every change it makes, so the
/// sheets show new authors without fetching them themselves.
@MainActor
@Observable
final class AuthorStore {

    private(set) var authors: [Author] = []

    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var needsAnotherFetch = false

    /// Fetches the authors again. A call made while a fetch is running queues one more
    /// fetch after it, so a change made during that fetch isn't missed. On failure the
    /// last list is kept.
    func refresh() {
        guard loadTask == nil else {
            needsAnotherFetch = true
            return
        }
        loadTask = Task {
            repeat {
                needsAnotherFetch = false
                await fetch()
            } while needsAnotherFetch
            loadTask = nil
        }
    }

    private func fetch() async {
        let url = URL(string: serverPath + "v3/all-authors")!
        do {
            var fetched: [Author] = try await APIClient().getArray(from: url)
            fetched.sort(by: { $0.name.preparedForComparison() < $1.name.preparedForComparison() })
            authors = fetched
        } catch {
            print(error.localizedDescription)
        }
    }
}
