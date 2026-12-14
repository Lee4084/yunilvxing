import Foundation

struct AITripPicture {
  let city: String
  let keywords: [String]
  let image: String
}

struct AITripSection: Identifiable {
  let id: Int
  let text: String
  let picture: AITripPicture?
}

struct AITripDocument: Identifiable {
  let id = UUID()
  let selection: AITripSelection
  let days: Int
  let preferences: String
  let answer: String
  let adjustments: [String]
  var name: String { selection.cities.joined(separator: "、") + " · AI 行程" }

  func sections(pictures: [AITripPicture]) -> [AITripSection] {
    var illustrated = Set<String>()
    var usedImages = Set<String>()
    return answer.components(separatedBy: "\n\n").enumerated().compactMap { index, text in
      guard !text.isEmpty else { return nil }
      let matches = pictures.filter { picture in
        selection.cities.contains(picture.city) && !illustrated.contains(picture.city)
          && !usedImages.contains(picture.image)
          && picture.keywords.contains(where: { text.contains($0) })
      }
      let picture = matches.first(where: { $0.keywords.contains(where: { text.contains($0) }) }) ?? matches.first
      if let picture { illustrated.insert(picture.city); usedImages.insert(picture.image) }
      return AITripSection(id:index, text:text, picture:picture)
    }
  }

  func submissionText(contact: String) -> String {
    var lines = ["AI 行程咨询（独立提交）", "目的地：" + selection.cities.joined(separator: "、"), "旅行天数：\(days) 天"]
    if !selection.spots.isEmpty { lines.append("想去的景点：" + selection.spots.map(\.id).joined(separator: "、")) }
    if !preferences.isEmpty { lines.append("旅行偏好：" + preferences) }
    if !adjustments.isEmpty { lines.append("后续调整要求：\n" + adjustments.joined(separator: "\n")) }
    lines.append("AI 生成的参考行程（景点开放、交通与费用待核实）：\n" + answer)
    lines.append(contact)
    return lines.joined(separator: "\n\n")
  }
}

// Only individually reviewed, single-scene photos are admitted here.
// A route title is not evidence that its cover depicts every stop on the route.
enum VerifiedTripPictures {
  static let all: [AITripPicture] = [
    AITripPicture(city: "北京", keywords: ["天坛公园", "天坛", "祈年殿"], image: "photo-012-cover"),
    AITripPicture(city: "北京", keywords: ["慕田峪长城", "慕田峪"], image: "photo-391-cover"),
    AITripPicture(city: "北京", keywords: ["北京环球影城", "环球影城"], image: "photo-167-cover"),
    AITripPicture(city: "上海", keywords: ["上海迪士尼", "迪士尼乐园", "上海迪士尼乐园"], image: "photo-001-cover"),
    AITripPicture(city: "上海", keywords: ["上海自然博物馆"], image: "photo-166-cover"),
    AITripPicture(city: "广州", keywords: ["广州塔"], image: "photo-185-cover"),
    AITripPicture(city: "成都", keywords: ["九寨沟"], image: "photo-027-cover"),
    AITripPicture(city: "重庆", keywords: ["龙水峡地缝"], image: "photo-273-cover"),
    AITripPicture(city: "杭州", keywords: ["乌镇"], image: "photo-040-cover"),
    AITripPicture(city: "厦门", keywords: ["鼓浪屿"], image: "photo-058-cover")
  ]
}
