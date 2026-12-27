import XCTest
@testable import WanzaiCore

final class PortalParsersTests: XCTestCase {
    private func response(data: JSONValue? = nil, raw: [String: JSONValue] = [:]) -> HzcuResponse {
        HzcuResponse(code: 200, success: true, message: "", data: data, raw: raw)
    }

    func testParseCatalogKeepsEmptyGroupsSkipsInvalidAppsAndMapsSymbols() {
        let group = JSONValue.object([
            "id": .int(1), "groupname": .string("演示"),
            "appinfolist": .array([
                .object(["id": .int(1), "app_name": .string("课表"), "app_url": .string("/a")]),
                .object(["id": .int(2), "app_name": .string("教务"), "app_url": .string("/b")]),
                .object(["id": .int(3), "app_name": .string("其他"), "app_url": .string("/c")]),
                .object(["id": .int(4), "app_name": .string("缺地址")]),
                .object(["id": .int(5), "app_url": .string("/e")])
            ])
        ])
        let empty = JSONValue.object(["id": .int(2), "groupname": .string("空组")])
        let groups = PortalParsers.parseCatalog(response(data: .array([group, empty])))
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(groups[1].apps, [])
        XCTAssertEqual(groups[0].apps.map(\.symbolName), ["calendar", "graduationcap", "globe"])
    }

    func testSearchAndMessageRowsUseTopLevelRowsWhenDataIsNil() {
        let rows: [JSONValue] = [
            .object(["id": .int(7), "app_name": .string("演示应用"), "app_url": .string("/demo")]),
            .object(["id": .string("101"), "title": .string("演示消息"), "message": .string("内容"), "isread": .bool(false)])
        ]
        let value = response(raw: ["rows": .array(rows)])
        XCTAssertEqual(PortalParsers.parseSearchRows(value).first?.id, 7)
        let message = PortalParsers.parseMessageRows(value)
        XCTAssertEqual(message.first?.id, "101")
        XCTAssertEqual(message.first?.isUnread, true)
    }

    func testUnreadCountReadsSupportedShapesAndIsNilWhenAbsent() {
        XCTAssertNil(PortalParsers.parseUnreadCount(response()))
        XCTAssertEqual(PortalParsers.parseUnreadCount(response(data: .int(3))), 3)
        XCTAssertEqual(PortalParsers.parseUnreadCount(response(data: .object(["noread": .int(4)]))), 4)
        XCTAssertEqual(PortalParsers.parseUnreadCount(response(raw: ["count": .int(5)])), 5)
    }

    func testTodoCountsNewsColorAndPagingHelpers() {
        let counts = PortalParsers.parseTodoCounts(response(data: .object([
            "countmyprehandle": .int(1), "countmyrequestbill": .int(2), "countmyhandled": .int(3)
        ])))
        XCTAssertEqual(counts.pending, 1); XCTAssertEqual(counts.applied, 2); XCTAssertEqual(counts.finished, 3)
        let news = PortalParsers.parseNewsList(response(data: .array([
            .object(["id": .string("n"), "title": .string("标题"), "linktitle": .string("首选"), "blink": .string("备用")])
        ])))
        XCTAssertEqual(news.first?.summary, "首选")
        XCTAssertEqual(PortalParsers.parseHexColor("112233"), 0xFF112233)
        XCTAssertNil(PortalParsers.parseHexColor("bad"))
        XCTAssertTrue(PortalParsers.hasMoreByReturnedCount(returned: 10, pageSize: 10))
        XCTAssertFalse(PortalParsers.hasMoreByReturnedCount(returned: 9, pageSize: 10))
    }
}
