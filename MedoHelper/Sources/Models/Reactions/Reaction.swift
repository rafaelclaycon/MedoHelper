//
//  Reaction.swift
//  MedoHelper
//
//  Created by Rafael Schmitt on 01/05/24.
//

import Foundation

/// Helper in the sense that it is not the same model as on the app. It has fields that help this app display data.
struct HelperReaction: Codable, Identifiable, Equatable {

    var id: String
    var title: String
    var position: Int
    var image: String
    var lastUpdate: String
    var attributionText: String
    var attributionURL: String
    var sounds: [ServerReactionSound]?

    init(
        id: String,
        title: String,
        position: Int,
        image: String,
        lastUpdate: String,
        attributionText: String,
        attributionURL: String,
        sounds: [ServerReactionSound]? = nil
    ) {
        self.id = id
        self.title = title
        self.position = position
        self.image = image
        self.lastUpdate = lastUpdate
        self.attributionText = attributionText
        self.attributionURL = attributionURL
        self.sounds = sounds
    }

    init(
        position: Int,
        title: String
    ) {
        self.id = UUID().uuidString
        self.title = title
        self.position = position
        self.image = ""
        self.lastUpdate = ""
        self.attributionText = ""
        self.attributionURL = ""
        self.sounds = nil
    }

    init(
        serverReaction: ServerReaction
    ) {
        self.id = serverReaction.id
        self.title = serverReaction.title
        self.position = serverReaction.position
        self.image = serverReaction.image
        self.lastUpdate = serverReaction.lastUpdate
        self.attributionText = serverReaction.attributionText ?? ""
        self.attributionURL = serverReaction.attributionURL ?? ""
        self.sounds = nil
    }
}

extension HelperReaction {

    private enum CodingKeys: String, CodingKey {
        case id, title, position, image, lastUpdate, attributionText, attributionURL, sounds
    }

    /// Attribution fields are optional in the payload because `reactions_data.json` predates them.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.title = try container.decode(String.self, forKey: .title)
        self.position = try container.decode(Int.self, forKey: .position)
        self.image = try container.decode(String.self, forKey: .image)
        self.lastUpdate = try container.decode(String.self, forKey: .lastUpdate)
        self.attributionText = try container.decodeIfPresent(String.self, forKey: .attributionText) ?? ""
        self.attributionURL = try container.decodeIfPresent(String.self, forKey: .attributionURL) ?? ""
        self.sounds = try container.decodeIfPresent([ServerReactionSound].self, forKey: .sounds)
    }
}

struct ServerReaction: Codable, Identifiable {

    let id: String
    let title: String
    let position: Int
    let image: String
    let lastUpdate: String
    let attributionText: String?
    let attributionURL: String?

    init(
        id: String,
        title: String,
        position: Int,
        image: String,
        lastUpdate: String,
        attributionText: String?,
        attributionURL: String?
    ) {
        self.id = id
        self.title = title
        self.position = position
        self.image = image
        self.lastUpdate = lastUpdate
        self.attributionText = attributionText
        self.attributionURL = attributionURL
    }

    init(
        position: Int,
        title: String
    ) {
        self.id = UUID().uuidString
        self.title = title
        self.position = position
        self.image = ""
        self.lastUpdate = ""
        self.attributionText = nil
        self.attributionURL = nil
    }

    init(
        helperReaction: HelperReaction
    ) {
        self.id = helperReaction.id
        self.title = helperReaction.title
        self.position = helperReaction.position
        self.image = helperReaction.image
        self.lastUpdate = helperReaction.lastUpdate
        self.attributionText = helperReaction.attributionText
        self.attributionURL = helperReaction.attributionURL
    }
}

struct ReactionsCRUDModel: Codable, Identifiable, Equatable {

    let reactions: [HelperReaction]
    let sounds: [Sound]

    var id: String {
        let reactionIDs = reactions.map { $0.id }.joined(separator: "-")
        let soundIDs = sounds.map { $0.id }.joined(separator: "-")
        return "\(reactionIDs)_\(soundIDs)"
    }
}
