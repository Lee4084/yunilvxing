import SwiftUI

struct AITripDestinations: View {
  @Binding var selection: AITripSelection
  @Binding var tab: Int
  @State private var citySearch = ""
  @State private var spotSearch = ""
  @Environment(\.sizeCategory) private var sizeCategory
  private var columns: [GridItem] {
    Array(repeating: GridItem(.flexible(), spacing: 8), count: sizeCategory.isAccessibilityCategory ? 1 : 2)
  }
  var body: some View {
    Panel("01 · 把想去的地方选出来") {
      Picker("选择内容", selection: $tab) {
        Text("选目的地").tag(0)
        Text("选景点").tag(1)
      }.pickerStyle(.segmented)
      if tab == 0 { cities } else { attractions }
    }.id("ai.destinations.top")
    if !selection.cities.isEmpty {
      Panel("已选 \(selection.cities.count) 个目的地 · \(selection.spots.count) 个景点") {
        Text("目的地按你的选择顺序展示，AI 会结合交通与天数安排参考路线。")
          .font(.travel(.footnote)).foregroundStyle(Ink.muted)
        ForEach(selection.cities, id: \.self) { city in
          HStack {
            VStack(alignment: .leading, spacing: 5) {
              Text(city).font(.travel(.headline))
              let names = selection.spots.filter { $0.city == city }.map(\.name)
              Text(names.isEmpty ? "尚未指定景点，按城市规划" : names.joined(separator: "、"))
                .font(.travel(.footnote)).foregroundStyle(Ink.muted)
            }
            Spacer(minLength: 6)
            Button { selection.toggleCity(city) } label: {
              Image(systemName: "xmark.circle").frame(minWidth: 44, minHeight: 44)
            }.accessibilityLabel("移除\(city)及其已选景点")
          }
        }
      }
    }
  }
  private var cities: some View {
    VStack(alignment: .leading, spacing: 14) {
      LabeledInput(label: "搜索城市或目的地", text: $citySearch, limit: 100)
      Text("可多选，最多 10 个目的地。选好后可切换到「选景点」。")
        .font(.travel(.footnote)).foregroundStyle(Ink.muted)
      let matches = AITripCatalog.matchingCities(citySearch)
      if matches.isEmpty { empty("没有找到这个目的地，试试其他关键词。") }
      cityGroup("全国旅游城市", names: AITripCatalog.domesticCities.filter { matches.contains($0) })
      cityGroup("境外目的地", names: AITripCatalog.overseasDestinations.filter { matches.contains($0) })
      if !selection.cities.isEmpty {
        MainButton("继续选择想去的景点") { tab = 1 }
      }
    }
  }
  @ViewBuilder private func cityGroup(_ title: String, names: [String]) -> some View {
    if !names.isEmpty {
      Text(title).font(.travel(.headline))
      LazyVGrid(columns: columns, spacing: 8) {
        ForEach(names, id: \.self) { city in
          Choice(title: city, selected: selection.cities.contains(city)) { selection.toggleCity(city) }
            .disabled(selection.cities.count >= 10 && !selection.cities.contains(city))
            .accessibilityIdentifier("ai.city." + city)
        }
      }
    }
  }
  private var attractions: some View {
    VStack(alignment: .leading, spacing: 14) {
      if selection.cities.isEmpty {
        empty("先选择想去的城市，再挑选心仪的景点。")
        MainButton("去选目的地") { tab = 0 }
      } else {
        LabeledInput(label: "搜索已选城市的景点", text: $spotSearch, limit: 100)
        Text("景点可选填，最多 30 个；再次点击可取消。未选景点也可以按城市规划。")
          .font(.travel(.footnote)).foregroundStyle(Ink.muted)
        let matches = AITripCatalog.matchingSpots(cities: selection.cities, query: spotSearch)
        if !spotSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && matches.isEmpty {
          empty("没有匹配的景点，换个关键词试试。已选内容仍然保留。")
        }
        ForEach(selection.cities, id: \.self) { city in
          let citySpots = matches.filter { $0.city == city }
          if !citySpots.isEmpty {
            Label(city, systemImage: "mappin.and.ellipse").font(.travel(.headline))
            ForEach(citySpots) { spot in
              Choice(title: spot.name, selected: selection.spots.contains(spot)) { selection.toggleSpot(spot) }
                .disabled(selection.spots.count >= 30 && !selection.spots.contains(spot))
                .accessibilityIdentifier("ai.spot." + spot.id)
            }
          } else if spotSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text("\(city) · 暂无景点目录，可直接按城市规划。")
              .font(.travel(.subheadline)).foregroundStyle(Ink.muted)
          }
        }
      }
    }
  }
  private func empty(_ text: String) -> some View {
    Text(text).font(.travel(.subheadline)).foregroundStyle(Ink.muted)
      .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
  }
}
