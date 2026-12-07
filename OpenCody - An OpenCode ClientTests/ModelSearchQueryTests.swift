import XCTest
@testable import OpenCody___An_OpenCode_Client

final class ModelSearchQueryTests: XCTestCase {
    func testBlankQueryLeavesBrowsingUnfiltered() {
        XCTAssertTrue(ModelSearchQuery(" \n\t ").isEmpty)
    }

    func testFindsModelAcrossProvidersWithoutCaseSensitivity() {
        let query = ModelSearchQuery("dEePSeEk")
        XCTAssertTrue(query.matches(
            providerName: "OpenRouter", providerID: "openrouter",
            modelName: "DeepSeek R1", modelID: "deepseek/deepseek-r1"
        ))
        XCTAssertTrue(query.matches(
            providerName: "Local Models", providerID: "local",
            modelName: "Reasoner", modelID: "deepseek-r1-distill"
        ))
    }

    func testCanNarrowByProviderIDAndModelName() {
        let query = ModelSearchQuery("  router-prod   R1  ")
        XCTAssertTrue(query.matches(
            providerName: "Router", providerID: "router-prod",
            modelName: "DeepSeek R1", modelID: "reasoner"
        ))
        XCTAssertFalse(query.matches(
            providerName: "Router", providerID: "router-prod",
            modelName: "DeepSeek V3", modelID: "chat"
        ))
        XCTAssertFalse(query.matches(
            providerName: "Router", providerID: "router-staging",
            modelName: "DeepSeek R1", modelID: "reasoner"
        ))
    }

    func testFindsProviderByDisplayName() {
        XCTAssertTrue(ModelSearchQuery("local models").matches(
            providerName: "Local Models", providerID: "custom",
            modelName: "Reasoner", modelID: "r1"
        ))
    }
}
