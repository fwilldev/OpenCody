import Foundation

struct ModelSearchQuery {
    private let terms: [String]

    init(_ text: String) {
        terms = text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    var isEmpty: Bool { terms.isEmpty }

    func matches(providerName: String, providerID: String, modelName: String, modelID: String) -> Bool {
        let fields = [providerName, providerID, modelName, modelID]
        return terms.allSatisfy { term in
            fields.contains { $0.localizedCaseInsensitiveContains(term) }
        }
    }
}
