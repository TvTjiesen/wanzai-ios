import Foundation

public final class PortalApi: Sendable {
    private let client: HzcuClient

    public init(client: HzcuClient) { self.client = client }

    public func fetchCatalog() async throws -> HzcuResponse { try await form(HzcuEndpoints.portalAppGroupPath) }
    public func fetchFrequentApps() async throws -> HzcuResponse { try await form(HzcuEndpoints.portalFrequentAppsPath) }
    public func searchApps(keyword: String, pageIndex: Int = 1, pageSize: Int = 20) async throws -> HzcuResponse {
        try await json(HzcuEndpoints.portalAppSearchPath, ["appName": .string(keyword), "devicetype": .int(1), "pageindex": .int(Int64(pageIndex)), "pagesize": .int(Int64(pageSize))])
    }
    public func fetchUnreadCount() async throws -> HzcuResponse { try await form(HzcuEndpoints.portalUnreadCountPath) }
    public func fetchTodoCounts() async throws -> HzcuResponse { try await form(HzcuEndpoints.portalTodoCountPath) }
    public func fetchNewsGroups() async throws -> HzcuResponse { try await form(HzcuEndpoints.portalNewsGroupPath) }
    public func fetchNewsList(cataID: Int, page: Int, pageSize: Int = 8) async throws -> HzcuResponse {
        try await json(HzcuEndpoints.portalNewsListPath, ["start": .int(Int64((page - 1) * pageSize + 1)), "end": .int(Int64(page * pageSize)), "cataid": .int(Int64(cataID))])
    }
    public func fetchBroadcasts() async throws -> HzcuResponse {
        try await json(HzcuEndpoints.portalBroadcastListPath, ["pageindex": .int(1), "pagesize": .int(1000)])
    }
    public func fetchBroadcastDetail(id: String) async throws -> HzcuResponse {
        guard let path = HzcuEndpoints.portalBroadcastDetailPath(id: id) else { throw HzcuError.parse(message: "公告地址无效") }
        return try await json(path, [:])
    }
    public func fetchMessageGroups(pageIndex: Int = 1, pageSize: Int = 20) async throws -> HzcuResponse {
        try await form(HzcuEndpoints.portalMessageGroupPath, fields: ["pageindex": String(pageIndex), "pagesize": String(pageSize)])
    }
    public func fetchMessages(group: String, page: Int, pageSize: Int = 10) async throws -> HzcuResponse {
        try await json(HzcuEndpoints.portalMessageListPath, ["messagegroup": .string(group), "page": .int(Int64(page)), "rows": .int(Int64(pageSize))])
    }
    public func markMessageRead(id: String) async throws -> Bool {
        guard let path = HzcuEndpoints.portalMessageReadPath(id: id) else { return false }
        _ = try await form(path); return true
    }
    public func markAllMessagesRead(group: String) async throws -> Bool {
        guard let path = HzcuEndpoints.portalMessageReadAllPath(group: group) else { return false }
        _ = try await form(path); return true
    }
    public func fetchTemporaryCode() async throws -> String? { try await form(HzcuEndpoints.portalTemporaryCodePath).data?.stringValue }

    private func form(_ path: String, fields: [String: String] = [:]) async throws -> HzcuResponse {
        try await client.portalPost(path: path, fields: fields)
    }
    private func json(_ path: String, _ object: [String: JSONValue]) async throws -> HzcuResponse {
        try await client.portalPost(path: path, jsonBody: .object(object))
    }
}
