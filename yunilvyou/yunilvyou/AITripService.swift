import Foundation

struct AITripTurn: Codable, Equatable {
  let user: String
  let assistant: String
}

enum AITripError: LocalizedError {
  case input, response, unavailable, historyTooLong, http(Int)
  var errorDescription: String? {
    switch self {
    case .input: return "请填写城市，并将补充要求控制在 500 字以内。"
    case .response: return "暂未收到完整行程，请重试。"
    case .unavailable: return "AI 行程服务尚未配置。"
    case .historyTooLong: return "这份行程的对话内容较长，请重新规划后再调整。"
    case .http(let code):
      let hint: String
      switch code {
      case 401, 403: hint = "登录已失效或当前账号不可用，请重新登录。"
      case 404, 409, 503: hint = "AI 行程服务暂未就绪，请稍后再试。"
      case 429: hint = "当前规划请求较多，请稍后再试。"
      case 502: hint = "AI 服务暂未取得有效回复，请稍后重试。"
      case 504: hint = "AI 服务等待上游回复超时，请稍后重试。"
      default: hint = "行程生成未完成，请稍后重试。"
      }
      return hint + "\nHTTP \(code)"
    }
  }
}

struct AITripService {
  static let conciseInstruction = "输出要求：使用简洁中文行程概览，总篇幅尽量控制在800字以内。每天只保留主要景点、路线顺序和一句必要提示；天数较多时可按连续几天分段概括，但需覆盖全部旅行天数。不要逐小时安排，不展开景点介绍、餐厅酒店推荐或长篇攻略。调整行程时也保持简洁，返回更新后的完整概览。"
  private let session: URLSession
  init(session: URLSession? = nil) {
    if let session { self.session = session }
    else {
      let config = URLSessionConfiguration.ephemeral
      config.timeoutIntervalForRequest = 135
      config.timeoutIntervalForResource = 150
      config.httpShouldSetCookies = false
      self.session = URLSession(configuration: config)
    }
  }
  static func prompt(city: String, days: Int, preferences: String) throws -> String {
    let city = city.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !city.isEmpty, city.count <= 100, (1...30).contains(days), preferences.count <= 500 else {
      throw AITripError.input
    }
    return "请为我规划\(city)的\(days)天旅行。偏好：\(preferences.isEmpty ? "暂无，按适中节奏安排" : preferences)。请按天概括主要景点和路线顺序。不要虚构价格、预订状态或服务承诺；不能确认的信息请标明待核实，内容仅供行程参考。"
  }
  static func prompt(selection: AITripSelection, days: Int, preferences: String) throws -> String {
    guard !selection.cities.isEmpty else { throw AITripError.input }
    let base = try prompt(city: selection.cities.joined(separator: "、"), days: days, preferences: preferences)
    guard !selection.spots.isEmpty else { return base }
    return base + "\n我想去的景点：" + selection.spots.map(\.id).joined(separator: "、")
      + "。请尽量安排这些景点；若时间或交通不允许，请说明取舍，不要强行塞满行程。"
  }
  func generate(content: String, history: [AITripTurn], token: String) async throws -> String {
    guard let base = TravelLoginConfiguration.apiBaseURL, base.scheme == "https" else { throw AITripError.unavailable }
    let requestContent = content + "\n" + Self.conciseInstruction
    guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      requestContent.utf16.count <= 10000,
      !token.isEmpty, !token.contains("\r"), !token.contains("\n") else { throw AITripError.input }
    guard history.count <= 10,
      history.allSatisfy({ !$0.user.isEmpty && !$0.assistant.isEmpty && $0.user.utf16.count <= 10000 && $0.assistant.utf16.count <= 10000 }),
      history.reduce(requestContent.utf16.count, { $0 + $1.user.utf16.count + $1.assistant.utf16.count }) <= 100000
    else { throw AITripError.historyTooLong }
    var request = URLRequest(url: base.appendingPathComponent("ai/generate"))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    request.setValue(TravelLoginConfiguration.appKey, forHTTPHeaderField: "X-App-Key")
    request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
    request.httpBody = try JSONEncoder().encode(Payload(configCode: "travel_ai_consultant", content: requestContent, history: history))
    let attempt = UUID().uuidString.lowercased()
    let started = ProcessInfo.processInfo.systemUptime
    func record(_ event: String, extra: [String: Any] = [:]) {
      var fields: [String: Any] = ["event": event, "attempt": attempt,
        "endpoint": request.url?.absoluteString ?? "", "app_key": TravelLoginConfiguration.appKey,
        "config_code": "travel_ai_consultant", "elapsed_ms": Int((ProcessInfo.processInfo.systemUptime - started) * 1000)]
      fields.merge(extra) { _, new in new }
      if let bytes = try? JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys]),
        let text = String(data: bytes, encoding: .utf8) { print("[AITrip] " + text) }
    }
    record("request", extra: ["history_pairs": history.count, "input_utf16": content.utf16.count])
    do {
      let (data, response) = try await session.data(for: request)
      try Task.checkCancellation()
      guard let http = response as? HTTPURLResponse else { throw AITripError.response }
      var metadata: [String: Any] = ["http_status": http.statusCode, "response_bytes": data.count]
      let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
      let detail = body?["error"] as? [String: Any]
      if let code = detail?["code"] as? String ?? body?["code"] as? String,
        code.range(of: #"^[A-Z_]{2,64}$"#, options: .regularExpression) != nil { metadata["error_code"] = code }
      let refs = [body?["requestId"] as? String, detail?["requestId"] as? String, http.value(forHTTPHeaderField: "X-Request-Id")]
      if let ref = refs.compactMap({ $0 }).compactMap(UUID.init(uuidString:)).first { metadata["request_id"] = ref.uuidString.lowercased() }
      record("response", extra: metadata)
      guard http.statusCode == 200 else { throw AITripError.http(http.statusCode) }
      let answer = try Self.decodeReply(data)
      record("success", extra: ["answer_utf16": answer.utf16.count])
      return answer
    } catch {
      var metadata: [String: Any] = [:]
      if let issue = error as? AITripError {
        switch issue {
        case .http(let status): metadata = ["failure_kind": "http", "http_status": status]
        case .response: metadata["failure_kind"] = "invalid_response"
        default: metadata["failure_kind"] = "validation"
        }
      } else if let issue = error as? URLError { metadata = ["failure_kind": "network", "url_error_code": issue.errorCode] }
      else { metadata["failure_kind"] = Task.isCancelled ? "cancelled" : "unexpected" }
      record("failure", extra: metadata)
      throw error
    }
  }
  static func decodeReply(_ data: Data) throws -> String {
    guard data.count <= 2_000_000,
      let answer = try? JSONDecoder().decode(Envelope.self, from: data).data.content,
      !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AITripError.response }
    return answer
  }
  private struct Payload: Encodable { let configCode: String; let content: String; let history: [AITripTurn] }
  private struct Envelope: Decodable { let data: Reply }
  private struct Reply: Decodable { let content: String }
}
