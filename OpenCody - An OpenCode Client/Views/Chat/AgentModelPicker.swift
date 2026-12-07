//
//  AgentModelPicker.swift
//  OpenCody - An OpenCode Client
//

import SwiftUI

struct AgentModelPicker: View {
    let viewModel: ChatViewModel
    let connectionManager: ConnectionManager

    /// Upper bound on rendered search results before asking the user to narrow the query.
    private static let maxSearchResults = 50

    @State private var showSheet = false
    @State private var agents: [Agent] = []
    @State private var providers: [Provider] = []
    @State private var connectedProviderIDs: [String] = []
    @State private var expandedProviderID: String? = nil
    @State private var modelSearchText = ""
    /// True while the agent / provider lists are being fetched.
    @State private var isLoadingLists = true

    private var agentLabel: String {
        viewModel.selectedAgentID ?? "Default Agent"
    }

    private var modelLabel: String {
        if let pid = viewModel.selectedProviderID, let mid = viewModel.selectedModelID {
            return "\(pid) / \(mid)"
        }
        return "Default Model"
    }

    var body: some View {
        Button {
            showSheet = true
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: "cpu")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.electricPurple)

                // Until the session's selection has been resolved from history / server
                // defaults, saying "Default Agent · Default Model" would be a guess.
                if viewModel.isResolvingAgentModel {
                    ProgressView()
                        .scaleEffect(0.6)
                        .tint(Theme.Colors.cyberBlue)
                        .frame(width: 12, height: 12)

                    Text("Loading agent & model…")
                        .font(.caption)
                        .foregroundStyle(Theme.Colors.silver)
                        .lineLimit(1)

                    Spacer()
                } else {
                    Text(agentLabel)
                        .font(.caption.bold())
                        .foregroundStyle(Theme.Colors.cloud)
                        .lineLimit(1)

                    Text("·")
                        .foregroundStyle(Theme.Colors.silver)
                        .font(.caption)

                    Text(modelLabel)
                        .font(.caption)
                        .foregroundStyle(Theme.Colors.silver)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer()
                }

                Image(systemName: "chevron.down")
                    .font(.caption2)
                    .foregroundStyle(Theme.Colors.silver)
            }
            .animation(.easeInOut(duration: 0.2), value: viewModel.isResolvingAgentModel)
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Theme.Colors.graphite)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Theme.Colors.hairline, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showSheet, onDismiss: { modelSearchText = "" }) {
            pickerSheet
                .presentationBackground(Theme.Colors.carbon)
                .presentationDetents([.medium, .large])
                .task {
                    await loadAgentsAndProviders()
                }
        }
        .task {
            await loadAgentsAndProviders()
        }
    }

    // MARK: - Picker Sheet

    @ViewBuilder
    private var pickerSheet: some View {
        let query = ModelSearchQuery(modelSearchText)
        let connectedProviders = providers.filter { connectedProviderIDs.contains($0.id) }

        NavigationStack {
            List {
                agentSection(query: query)

                Section("Provider & Model") {
                    if isLoadingLists && connectedProviders.isEmpty {
                        loadingRow
                    } else if connectedProviders.isEmpty {
                        modelStatusRow("No connected providers")
                    } else if query.isEmpty {
                        ForEach(connectedProviders) { provider in
                            providerDisclosure(provider)
                        }
                    } else {
                        let hits = connectedProviders.flatMap { provider -> [ModelSearchHit] in
                            sortedModels(for: provider).compactMap { model in
                                query.matches(
                                    providerName: provider.name,
                                    providerID: provider.id,
                                    modelName: model.name,
                                    modelID: model.id
                                ) ? ModelSearchHit(provider: provider, model: model) : nil
                            }
                        }
                        if hits.isEmpty {
                            modelStatusRow("No matching models")
                        } else {
                            // Provider-name queries can match a whole catalog
                            // (e.g. every OpenRouter model), so cap the list and
                            // point the user at a narrower query.
                            let visibleHits = Array(hits.prefix(Self.maxSearchResults))
                            ForEach(visibleHits) { hit in
                                modelRow(hit.model, provider: hit.provider, showProvider: true)
                            }
                            if hits.count > visibleHits.count {
                                truncationRow(shown: visibleHits.count, total: hits.count)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.Colors.carbon)
            .searchable(text: $modelSearchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search models and providers")
            .navigationTitle("Agent & Model")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Done") { showSheet = false }
                        .foregroundStyle(Theme.Colors.cyberBlue)
                }
            }
        }
    }

    private func agentSection(query: ModelSearchQuery) -> some View {
        let visible = visibleAgents(query: query)

        Section("Agent") {
            if query.isEmpty {
                // Default option
                Button {
                    viewModel.selectedAgentID = nil
                } label: {
                    HStack {
                        Text("Default Agent")
                            .foregroundStyle(Theme.Colors.cloud)
                        Spacer()
                        if viewModel.selectedAgentID == nil {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Theme.Colors.cyberBlue)
                                .font(.subheadline.bold())
                        }
                    }
                }
                .listRowBackground(Theme.Colors.graphite)
            }

            if isLoadingLists && agents.isEmpty {
                loadingRow
            } else if visible.isEmpty && !query.isEmpty {
                modelStatusRow("No matching agents")
            }

            ForEach(visible, id: \.name) { agent in
                Button {
                    viewModel.selectedAgentID = agent.name
                } label: {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(agent.name)
                                .foregroundStyle(Theme.Colors.cloud)
                            if let desc = agent.description, !desc.isEmpty {
                                Text(desc)
                                    .font(.caption)
                                    .foregroundStyle(Theme.Colors.silver)
                                    .lineLimit(2)
                            }
                        }
                        Spacer()
                        if viewModel.selectedAgentID == agent.name {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Theme.Colors.cyberBlue)
                                .font(.subheadline.bold())
                        }
                    }
                }
                .listRowBackground(Theme.Colors.graphite)
            }
        }
    }

    /// Non-hidden agents, filtered by the active search query (name + description).
    private func visibleAgents(query: ModelSearchQuery) -> [Agent] {
        agents.filter { agent in
            !(agent.hidden ?? false)
                && (query.isEmpty || query.matches([agent.name, agent.description ?? ""]))
        }
    }

    private struct ModelSearchHit: Identifiable {
        let provider: Provider
        let model: Model

        /// Model IDs are only unique within a provider, so combine both for identity.
        var id: String { "\(provider.id)/\(model.id)" }
    }

    private func sortedModels(for provider: Provider) -> [Model] {
        provider.models.values.sorted {
            $0.name == $1.name ? $0.id < $1.id : $0.name < $1.name
        }
    }

    private func providerDisclosure(_ provider: Provider) -> some View {
        DisclosureGroup(
            isExpanded: Binding(
                get: { expandedProviderID == provider.id },
                set: { expandedProviderID = $0 ? provider.id : nil }
            )
        ) {
            ForEach(sortedModels(for: provider)) { model in
                modelRow(model, provider: provider)
            }
        } label: {
            HStack {
                Text(provider.name)
                    .foregroundStyle(Theme.Colors.cloud)
                Spacer()
                if viewModel.selectedProviderID == provider.id {
                    Image(systemName: "checkmark.circle")
                        .foregroundStyle(Theme.Colors.cyberBlue)
                }
            }
        }
        .listRowBackground(Theme.Colors.graphite)
    }

    private func modelRow(_ model: Model, provider: Provider, showProvider: Bool = false) -> some View {
        Button {
            viewModel.selectedProviderID = provider.id
            viewModel.selectedModelID = model.id
            showSheet = false
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.name)
                        .font(.subheadline)
                        .foregroundStyle(Theme.Colors.cloud)
                    if showProvider {
                        Text(provider.name)
                            .font(.caption)
                            .foregroundStyle(Theme.Colors.silver)
                    }
                    Text(model.id)
                        .font(.caption2)
                        .foregroundStyle(Theme.Colors.silver)
                }
                Spacer()
                if viewModel.selectedProviderID == provider.id && viewModel.selectedModelID == model.id {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Theme.Colors.cyberBlue)
                        .font(.subheadline.bold())
                }
            }
        }
        .listRowBackground(Theme.Colors.slate)
    }

    private func modelStatusRow(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.subheadline)
            .foregroundStyle(Theme.Colors.silver)
            .listRowBackground(Theme.Colors.graphite)
    }

    private func truncationRow(shown: Int, total: Int) -> some View {
        Text("Showing \(shown) of \(total) results — keep typing to refine")
            .font(.subheadline)
            .foregroundStyle(Theme.Colors.silver)
            .listRowBackground(Theme.Colors.graphite)
    }

    /// Spinner row used while the agent / provider lists are in flight.
    private var loadingRow: some View {
        HStack(spacing: Theme.Spacing.sm) {
            ProgressView()
                .scaleEffect(0.8)
                .tint(Theme.Colors.cyberBlue)
            Text("Loading…")
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.silver)
            Spacer()
        }
        .listRowBackground(Theme.Colors.graphite)
    }

    // MARK: - Data Loading

    private func loadAgentsAndProviders() async {
        guard let client = connectionManager.activeAPIClient else {
            isLoadingLists = false
            return
        }

        isLoadingLists = true
        defer { isLoadingLists = false }

        async let agentFetch = AgentAPI(client: client).list(directory: viewModel.session.directory)
        async let providerFetch = ProviderAPI(client: client).list(directory: viewModel.session.directory)

        agents = (try? await agentFetch) ?? []
        let response = (try? await providerFetch) ?? ProviderAPI.ProviderListResponse(all: [], default: [:], connected: [])
        providers = response.all
        connectedProviderIDs = response.connected
    }
}
