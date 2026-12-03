import SwiftUI
import IPTVCore
import IPTVDomain

/// Universal debounced search across Live Channels, Movies, and Series, respecting parental locks.
public struct UniversalSearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: AppCoordinatorViewModel
    @State private var query = ""

    public init(viewModel: AppCoordinatorViewModel) {
        self.viewModel = viewModel
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchingChannels: [Channel] {
        guard !trimmedQuery.isEmpty else { return [] }
        return viewModel.channels.filter {
            !isCategoryHidden($0.categoryName) && $0.name.localizedCaseInsensitiveContains(trimmedQuery)
        }.prefix(25).map { $0 }
    }

    private var matchingMovies: [Movie] {
        guard !trimmedQuery.isEmpty else { return [] }
        return viewModel.movies.filter {
            !isCategoryHidden($0.categoryName) && $0.name.localizedCaseInsensitiveContains(trimmedQuery)
        }.prefix(25).map { $0 }
    }

    private var matchingSeries: [Series] {
        guard !trimmedQuery.isEmpty else { return [] }
        return viewModel.seriesList.filter {
            !isCategoryHidden($0.categoryName) && $0.name.localizedCaseInsensitiveContains(trimmedQuery)
        }.prefix(25).map { $0 }
    }

    private func isCategoryHidden(_ categoryName: String) -> Bool {
        viewModel.isParentalPinSet && viewModel.lockedCategories.contains(categoryName)
    }

    public var body: some View {
        NavigationStack {
            Group {
                if trimmedQuery.isEmpty {
                    IPTVEmptyStateView(
                        systemImage: "magnifyingglass",
                        title: "Search Catalogue",
                        message: "Search across Live TV channels, Movies, and Series."
                    )
                } else if matchingChannels.isEmpty && matchingMovies.isEmpty && matchingSeries.isEmpty {
                    IPTVEmptyStateView(
                        systemImage: "tray",
                        title: "No Results",
                        message: "Nothing matched \"\(trimmedQuery)\"."
                    )
                } else {
                    List {
                        if !matchingChannels.isEmpty {
                            Section("Live Channels") {
                                ForEach(matchingChannels) { ch in
                                    Button {
                                        dismiss()
                                        viewModel.playChannel(ch)
                                    } label: {
                                        HStack {
                                            Text(ch.name)
                                            Spacer()
                                            Text(ch.categoryName)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }

                        if !matchingMovies.isEmpty {
                            Section("Movies") {
                                ForEach(matchingMovies) { mov in
                                    Button {
                                        dismiss()
                                        viewModel.playMovie(mov)
                                    } label: {
                                        HStack {
                                            Text(mov.name)
                                            Spacer()
                                            Text(mov.categoryName)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }

                        if !matchingSeries.isEmpty {
                            Section("Series") {
                                ForEach(matchingSeries) { ser in
                                    HStack {
                                        Text(ser.name)
                                        Spacer()
                                        Text(ser.categoryName)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Search")
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Channels, movies, series…")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
