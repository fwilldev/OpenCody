import Foundation

struct ModelSearchQuery {
    private let terms: [String]

    init(_ text: String) {
        terms = text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    var isEmpty: Bool { terms.isEmpty }

    /// True when every term appears (case-insensitively) in at least one field.
    /// Fields are caller-defined — model rows pass provider/model names and IDs,
    /// agent rows pass name/description.
    func matches(_ fields: [String]) -> Bool {
        terms.allSatisfy { term in
            fields.contains { $0.localizedCaseInsensitiveContains(term) }
        }
    }

    func matches(providerName: String, providerID: String, modelName: String, modelID: String) -> Bool {
        matches([providerName, providerID, modelName, modelID])
    }
}
