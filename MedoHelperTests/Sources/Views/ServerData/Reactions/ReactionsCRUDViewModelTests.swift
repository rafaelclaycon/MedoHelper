//
//  ReactionsCRUDViewModelTests.swift
//  MedoHelperTests
//
//  Created by Rafael Schmitt on 23/10/24.
//

import XCTest
@testable import MedoHelper

class ReactionsCRUDViewModelTests: XCTestCase {

    private var viewModel: ReactionsCRUDView.ViewModel!

    private var repository: ReactionRepositoryMock!

    @MainActor
    override func setUpWithError() throws {
        repository = ReactionRepositoryMock()
        viewModel = ReactionsCRUDView.ViewModel(reactionRepository: repository)
    }

    override func tearDownWithError() throws {
        viewModel = nil
        repository = nil
        try super.tearDownWithError()
    }

    @MainActor
    func testOnViewAppear_whenNoReactions_shouldMakeSendButtonDisabled() async throws {
        // Given that I've opened the Reactions tab
        await viewModel.onViewAppear()

        // And there are no Reactions in the server yet
        // Then I see that the tab is empty
        XCTAssertTrue(viewModel.reactions.isEmpty)
        
        // And the `Send Data` button is disabled
        XCTAssertTrue(viewModel.isSendDataButtonDisabled)
    }

    @MainActor
    func testSendData_whenDefaultReactionsAreImportedAndSent_shouldHaveDataOnTheServer() async throws {
        // Given that I've opened the Reactions tab
        await viewModel.onViewAppear()

        // When I tap `Import From File`
        await viewModel.onImportAndSendPreExistingReactionsSelected()

        // Then all pre-existing Reactions are sent to the server
        XCTAssertTrue(repository.didCallRemoveAllReactions)
        XCTAssertTrue(repository.didCallSaveReactions)

        // And I see the populated list
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertFalse(viewModel.isSending)
        XCTAssertEqual(viewModel.reactions.count, 23)
    }

    @MainActor
    func testSendData_whenReorderingReactions_shouldSendReactionsInTheNewOrder() async throws {
        // Given that I've opened the Reactions tab
        await viewModel.onViewAppear()
        XCTAssertTrue(repository.didCallAllReactions)

        // And there is already some data in it
        await viewModel.onImportAndSendPreExistingReactionsSelected()
        XCTAssertEqual(viewModel.reactions.first?.title, "deboche") // Position 1 in pre-defined data
        XCTAssertTrue(viewModel.isSendDataButtonDisabled)

        // When I drag the first Reaction three places down
        viewModel.onMoveReaction(from: IndexSet(integer: 0), to: 4)

        // Then I see the new order with positions reassigned
        XCTAssertEqual(viewModel.reactions.first?.title, "clássicos")
        XCTAssertEqual(viewModel.reactions[3].title, "deboche")
        XCTAssertEqual(viewModel.reactions.map(\.position), Array(1...viewModel.reactions.count))

        // And the `Send Data` button becomes enabled
        XCTAssertTrue(viewModel.didChangeReactionOrder)
        XCTAssertFalse(viewModel.isSendDataButtonDisabled)

        // When I tap the `Send Data` button
        await viewModel.onSendDataSelected()

        // Then the Reactions are sent in the new order
        XCTAssertTrue(repository.didCallRemoveAllReactions)
        XCTAssertTrue(repository.didCallSaveReactions)
        XCTAssertEqual(repository.savedReactions.first?.title, "clássicos")
        XCTAssertEqual(repository.savedReactions[3].title, "deboche")
        XCTAssertEqual(repository.savedReactions[3].position, 4)

        // And the `Send Data` button is disabled again
        XCTAssertFalse(viewModel.isSending)
        XCTAssertFalse(viewModel.didChangeReactionOrder)
        XCTAssertTrue(viewModel.isSendDataButtonDisabled)
    }
}
