import SwiftUI

struct AITripEntry: View {
  let open: () -> Void
  var body: some View {
    Panel("让一座城，成为旅程的开始") {
      Text("挑选城市与心仪景点，让 AI 帮你串起一段旅程。").font(.travel(.subheadline)).foregroundStyle(Ink.muted)
      MainButton("AI 设计我的行程", action: open)
    }
  }
}

struct AITripPage: View {
  let submitted: (UUID) -> Void
  @EnvironmentObject private var account: TravelAccount
  @State private var selection = AITripSelection()
  @State private var destinationTab = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var days = 3
  @State private var preferences = ""
  @State private var adjustment = ""
  @State private var turns: [AITripTurn] = []
  @State private var document: AITripDocument?
  @State private var submission: AITripDocument?
  @State private var busy = false
  @State private var message: String?
  @State private var job: Task<Void, Never>?
  var body: some View {
    ScrollViewReader { reader in
    TravelPage {
      Cover(image: "hills", eyebrow: "A CITY, YOUR JOURNEY", title: "下一站，\n想去哪里？", subtitle: "从一座城市，慢慢勾勒你的旅行。", height: 190, album: .design)
      AITripDestinations(selection: $selection, tab: $destinationTab).disabled(busy)
      Panel("02 · 安排你的旅行节奏") {
        Stepper("旅行天数：\(days) 天", value: $days, in: 1...30)
          .frame(minHeight: 48).accessibilityIdentifier("ai.days")
        LabeledInput(label: "旅行偏好（选填，如慢节奏、亲子、美食）", text: $preferences, limit: 500)
        Text("生成简洁概览，保留主要景点与路线；天数较多时按阶段概括。")
          .font(.travel(.footnote)).foregroundStyle(Ink.muted)
        Text("点击生成后，目的地、景点、天数及偏好将发送至 AI 行程服务。请勿填写手机号等个人信息。")
          .font(.travel(.footnote)).foregroundStyle(Ink.muted)
        MainButton(turns.isEmpty ? "生成参考行程" : "重新规划") { generate(adjusting: false) }
          .disabled(busy || selection.cities.isEmpty)
      }.disabled(busy)
      if busy {
        Panel("正在勾勒你的旅程") {
          ProgressView("AI 正在整理路线，请稍候…")
          Button("停止等待") { stop() }.frame(minHeight: 44)
        }.accessibilityElement(children: .contain)
      }
      if let message {
        Panel("这次规划尚未完成") { Text(message).foregroundStyle(Ink.accent) }
      }
      if let document {
        Panel("你的城市旅行 · AI 参考") {
          Text("内容由 AI 生成，景点开放、交通与费用请以实际信息为准。本页内容退出后不保存。")
            .font(.travel(.footnote)).foregroundStyle(Ink.muted)
          ForEach(document.sections(pictures: pictures)) { section in
            Text(section.text).font(.travel(.body)).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            if let picture = section.picture {
              coverImage(picture.image).resizable().scaledToFill()
                .frame(height: 190).frame(maxWidth: .infinity).clipped()
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .accessibilityLabel((picture.keywords.first ?? picture.city) + "实景参考照片")
              Text((picture.keywords.first ?? picture.city) + " · 实景参考照片").font(.travel(.caption)).foregroundStyle(Ink.muted)
            }
          }
        }
        MainButton("提交这份行程给我们") { submission = document }.disabled(busy)
        Panel("再贴近你的心愿一点") {
          LabeledInput(label: "调整要求（如减少步行、增加自由时间）", text: $adjustment, limit: 500)
          MainButton("按我的想法调整") { generate(adjusting: true) }
            .disabled(busy || adjustment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }.disabled(busy)
      }
    }.navigationTitle("AI 城市行程")
      .background(BlankAreaKeyboardDismissal())
      .sheet(item: $submission) { document in
        AITripSubmission(document: document, submitted: submitted)
      }
      .onChange(of: destinationTab) { _ in
        Task { @MainActor in
          await Task.yield()
          UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
          if reduceMotion { reader.scrollTo("ai.destinations.top", anchor: .top) }
          else { withAnimation(.easeInOut(duration: 0.25)) { reader.scrollTo("ai.destinations.top", anchor: .top) } }
        }
      }
      .onDisappear { job?.cancel() }
    }
  }
  private var pictures: [AITripPicture] {
    VerifiedTripPictures.all.filter { picture in
      guard let path = CityPlans.directory?.appendingPathComponent(picture.image + ".jpg").path else { return false }
      return FileManager.default.fileExists(atPath: path)
    }
  }
  private func stop() {
    job?.cancel()
    job = nil
    busy = false
    message = "已停止等待，你可以重新生成。"
  }
  private func generate(adjusting: Bool) {
    guard !busy else { return }
    let content: String
    do { content = adjusting ? adjustment : try AITripService.prompt(selection: selection, days: days, preferences: preferences) }
    catch { message = error.localizedDescription; return }
    let history = adjusting ? Array(turns.suffix(4)) : []
    let context = adjusting ? document?.selection ?? selection : selection
    let planDays = adjusting ? document?.days ?? days : days
    let planPreferences = adjusting ? document?.preferences ?? preferences : preferences
    let changes = adjusting ? (document?.adjustments ?? []) + [content] : []
    busy = true
    message = nil
    job = Task { @MainActor in
      do {
        let answer = try await account.planTrip(content: content, history: history)
        try Task.checkCancellation()
        turns = history + [AITripTurn(user: content, assistant: answer)]
        document = AITripDocument(selection:context,days:planDays,preferences:planPreferences,answer:answer,adjustments:changes)
        adjustment = ""
        busy = false
      } catch {
        guard !Task.isCancelled else { return }
        busy = false
        if let error = error as? URLError {
          message = error.code == .timedOut ? "等待行程超时，请重试。" : "暂时无法连接，请检查网络后重试。"
        } else { message = error.localizedDescription }
      }
    }
  }
}
