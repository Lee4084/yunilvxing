import SwiftUI

struct AITripSubmission: View {
  let document: AITripDocument
  let submitted: (UUID) -> Void
  @EnvironmentObject private var account: TravelAccount
  @EnvironmentObject private var library: Library
  @Environment(\.dismiss) private var dismiss
  @State private var contact = ContactPreferences()
  @State private var agreed = false
  @State private var sending = false
  @State private var payload: String?
  @State private var status = ""
  @State private var retryAfter = Date.distantPast
  var body: some View {
    TravelSheetNavigation {
      TravelPage {
        Panel("提交这份 AI 行程") {
          Text(document.name).font(.travel(.title2))
          Text("\(document.days) 天 · \(document.selection.spots.count) 个意向景点")
          Text("将提交当前生成的完整行程，与旅行心愿书分别记录。提交代表咨询需求，具体安排及费用还需沟通。")
            .font(.travel(.subheadline)).foregroundStyle(Ink.muted)
        }
        ContactPreferencePanel(preferences: $contact).disabled(sending || payload != nil)
        Panel("确认联系方式") {
          if let phone = account.session?.login.appUser.maskedPhone {
            Label("联系号码 " + phone, systemImage:"checkmark.circle")
          }
          Text("我们会通过登录手机号，按你选择的方式与你联系。")
          AgreementLinks(documents:[.privacy])
          Toggle("同意提交这份行程与联系方式", isOn:$agreed).disabled(sending || payload != nil)
        }
        if !status.isEmpty { Text(status).font(.travel(.subheadline)).accessibilityIdentifier("ai.submit.status") }
        TimelineView(.periodic(from:.now,by:1)) { tick in
          let wait = max(0,Int(ceil(retryAfter.timeIntervalSince(tick.date))))
          MainButton(sending ? "正在提交…" : wait > 0 ? "\(wait) 秒后可重试" : payload == nil ? "确认提交这份行程" : "重试同一份行程") { submit() }
            .disabled(sending || !agreed || wait > 0 || account.session == nil)
        }
      }.navigationTitle("行程提交确认")
        .toolbar { Button("关闭") { dismiss() }.disabled(sending) }
    }.interactiveDismissDisabled(sending)
      .background(BlankAreaKeyboardDismissal())
  }
  private func submit() {
    guard !sending, agreed, retryAfter <= Date(), account.session != nil else { return }
    if payload == nil {
      var lines: [String] = []
      if !contact.channel.isEmpty { lines.append("联系渠道：" + contact.channel) }
      let time = contact.time == "自定义时间" ? contact.customTime : contact.time
      if !time.isEmpty { lines.append("联系时间：" + time) }
      if contact.surprise { lines.append("这是一次惊喜，请只联系我。") }
      payload = document.submissionText(contact:lines.joined(separator:"\n"))
    }
    guard let payload else { return }
    sending = true
    status = "正在提交，请稍候…"
    Task { @MainActor in
      defer { sending = false }
      do {
        let result = try await account.submit(draftID:document.id,text:payload)
        library.record(WishReceipt(id:result.submissionId,name:document.name,submittedAt:result.submittedAt))
        dismiss()
        submitted(result.submissionId)
      } catch let issue as WishServiceError {
        if case let .rateLimited(seconds?, _) = issue { retryAfter = Date().addingTimeInterval(TimeInterval(seconds)) }
        status = issue.localizedDescription
      } catch {
        status = "尚未确认是否收到这份行程，请保留页面并重试，将核对同一份提交。"
      }
    }
  }
}
