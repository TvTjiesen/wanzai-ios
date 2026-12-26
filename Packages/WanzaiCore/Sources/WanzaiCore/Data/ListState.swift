import Foundation

public struct ListMeta: Sendable, Equatable {
    public var updatedAtMillis: Int64
    public var stale: Bool
    public var hasMore: Bool
    public var refreshing: Bool
    public var loadingMore: Bool
    public var lastRefreshError: String?

    public init(
        updatedAtMillis: Int64 = 0,
        stale: Bool = false,
        hasMore: Bool = false,
        refreshing: Bool = false,
        loadingMore: Bool = false,
        lastRefreshError: String? = nil
    ) {
        self.updatedAtMillis = updatedAtMillis
        self.stale = stale
        self.hasMore = hasMore
        self.refreshing = refreshing
        self.loadingMore = loadingMore
        self.lastRefreshError = lastRefreshError
    }
}

public enum CountValue: Sendable, Equatable {
    case known(Int)
    case unknown
}

public enum ListState<Item: Sendable>: Sendable {
    case firstLoad
    case empty(ListMeta)
    case content([Item], ListMeta)
    case failed(String, ListMeta)
    case sessionExpired

    public var meta: ListMeta? {
        switch self {
        case .firstLoad, .sessionExpired:
            return nil
        case let .empty(meta), let .content(_, meta), let .failed(_, meta):
            return meta
        }
    }

    public var items: [Item] {
        switch self {
        case let .content(items, _):
            return items
        case .firstLoad, .empty, .failed, .sessionExpired:
            return []
        }
    }
}

/// Retains any cached empty/content state when a refresh fails, marking it stale.
/// If there is no cached result, produces a failed state with the supplied metadata.
public func retainCachedOnFailure<Item: Sendable>(
    previous: ListState<Item>,
    error: String,
    nowMillis: Int64
) -> ListState<Item> {
    var meta = previous.meta ?? ListMeta()
    meta.updatedAtMillis = meta.updatedAtMillis == 0 ? nowMillis : meta.updatedAtMillis
    meta.stale = true
    meta.refreshing = false
    meta.loadingMore = false
    meta.lastRefreshError = error

    switch previous {
    case let .content(items, _):
        return .content(items, meta)
    case .empty:
        return .empty(meta)
    case .firstLoad, .failed, .sessionExpired:
        return .failed(error, meta)
    }
}
