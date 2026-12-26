import Foundation

public enum HzcuEndpoints: Sendable {
    public static let casHost = "ca.hzcu.edu.cn"
    public static let casScheme = "http"
    public static let portalHost = "iappdd.hzcu.edu.cn"
    public static let portalScheme = "http"
    public static let portalEntryPath = "/caimsmvc/hzcc.html"
    public static let portalBaseURL = "http://iappdd.hzcu.edu.cn/"
    public static let chaoxingHost = "courses.hzcu.edu.cn"
    public static let chaoxingCasService = "https://courses.hzcu.edu.cn/api/cas-login"
    public static let keycloakCasLoginBase = "https://identity.hzcu.edu.cn/auth/realms/zju-xzzj/protocol/cas/login"
    public static let tronclassMobileHost = "mobile.hzcu.edu.cn"
    public static let tronclassMobileTile = "https://mobile.hzcu.edu.cn/?appid=156"
    public static let tronclassOidcClientID = "tronclassH5"
    public static let tronclassMobileCallback = "https://mobile.hzcu.edu.cn/identity-web-login-callback?_h5=true"
    public static let tronclassOidcTokenURL = "https://identity.hzcu.edu.cn/auth/realms/zju-xzzj/protocol/openid-connect/token"
    public static let tronclassMobileIdentityTokenPath = "/login-by-identity-token"
    public static let cjh52Host = "cjh52.hzcu.edu.cn"
    public static let cjh52BaseURL = "https://cjh52.hzcu.edu.cn"
    public static let cjh52GetUserByTokenPath = "/dapi/v2/relationship/relationship_service/get_user_by_token"
    public static let cjh52ClassInfoByUIDPath = "/dapi/v2/school_manager/class_service/get_class_info_by_uid"
    public static let cjh52CurrentAttendancePath = "/dapi/v2/attendance/course_attendance_service/query_student_current_attendance"
    public static let cjh52NoticeReaderPath = "/dapi/v2/courier/notice_service/find_all_for_reader"
    public static let cjh52ExamListPath = "/dapi/v2/school_manager/exam_service/get_user_exam_list"
    public static let cjh52ExamModelCode = "M0017"
    public static let cjh52KqaScorePath = "/dapi/v2/model/query_service/query_one_kqa_score"
    public static let cjh52PhysiquePath = "/dapi/v2/school_manager/physique_service/find_my_physique_scores"
    public static let cjh52CreditProgressPath = "/dapi/v2/studyguide/quality_service/get_my_quality_course_score"
    public static let cjh52ActivityMonthsPath = "/dapi/v2/model/kqa_statistical_service/get_events_by_user_id_and_years_group_by_month"
    public static let cjh52UserInfoPath = "/dapi/v2/school_manager/user_service/get_user_info_by_id"
    public static let cjh52ClazzInfoPath = "/dapi/v2/school_manager/clazz_service/get_clazz_info_plus_by_id"

    public static func portalOpenURL(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") { return raw }
        return portalBaseURL + raw.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
    public static func casLogin(service: String? = nil) -> String {
        var value = "\(casScheme)://\(casHost)/cas/login"
        if let service, !service.isEmpty { value += "?service=\(encodedQueryValue(service))" }
        return value
    }
    public static let tronclassOidcAuthBase = "https://identity.hzcu.edu.cn/auth/realms/zju-xzzj/protocol/openid-connect/auth"

    public static func tronclassMobileAuthURL(state: String) -> String {
        "\(tronclassOidcAuthBase)?client_id=\(encodedQueryValue(tronclassOidcClientID))&redirect_uri=\(encodedQueryValue(tronclassMobileCallback))&response_type=code&scope=openid&state=\(encodedQueryValue(state))"
    }

    private static func encodedQueryValue(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")) ?? ""
    }
}
