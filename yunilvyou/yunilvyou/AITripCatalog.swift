import Foundation

struct AITripSpot: Codable, Hashable, Identifiable {
  let city: String
  let name: String
  var id: String { city + "·" + name }
}

// Destination names and attractions follow the existing SuiXinLvYou catalog.
enum AITripCatalog {
    static let domesticCities = ["北京", "上海", "广州", "深圳", "成都", "重庆", "西安", "杭州", "苏州", "南京", "武汉", "长沙", "厦门", "福州", "泉州", "珠海", "青岛", "大连", "烟台", "威海", "三亚", "海口", "桂林", "北海", "昆明", "大理", "丽江", "香格里拉", "贵阳", "安顺", "遵义", "六盘水", "黄山", "合肥", "景德镇", "上饶", "洛阳", "开封", "郑州", "济南"]
    static let overseasDestinations = ["美国", "西班牙", "加拿大", "澳大利亚", "泰国", "新加坡", "马来西亚", "非洲"]
    static let cities = domesticCities + overseasDestinations
    static let spotGroups: [(city: String, names: [String])] = [
        ("北京", ["故宫", "八达岭长城", "颐和园", "南锣鼓巷", "天坛公园", "圆明园", "景山公园", "北海公园", "恭王府"]),
        ("上海", ["外滩", "豫园", "东方明珠", "上海迪士尼", "上海博物馆", "朱家角古镇", "上海科技馆", "静安寺", "武康路"]),
        ("杭州", ["西湖", "灵隐寺", "西溪湿地", "雷峰塔", "九溪烟树", "杭州宋城", "法喜寺", "龙井村", "钱塘江"]),
        ("成都", ["锦里", "宽窄巷子", "武侯祠", "大熊猫繁育基地", "都江堰", "青城山", "成都博物馆", "春熙路", "人民公园"]),
        ("西安", ["兵马俑", "大雁塔", "西安城墙", "钟鼓楼", "陕西历史博物馆", "大唐不夜城", "华清宫", "碑林博物馆", "回民街"]),
        ("昆明", ["翠湖", "滇池", "石林", "西山风景区", "云南民族村", "昆明世博园", "金殿风景区", "云南野生动物园", "云南省博物馆"]),
        ("重庆", ["洪崖洞", "解放碑", "磁器口古镇", "长江索道", "武隆天生三桥", "仙女山", "大足石刻", "重庆动物园", "鹅岭二厂"]),
        ("广州", ["广州塔", "沙面", "陈家祠", "白云山", "越秀公园", "永庆坊", "广东省博物馆", "长隆野生动物世界", "长隆欢乐世界"]),
        ("苏州", ["拙政园", "苏州博物馆", "狮子林", "留园", "虎丘", "寒山寺", "平江路", "山塘街", "同里古镇"]),
        ("桂林", ["象鼻山", "漓江", "芦笛岩", "七星公园", "靖江王府", "两江四湖", "龙脊梯田", "阳朔西街", "遇龙河"]),
        ("南京", ["中山陵", "明孝陵", "夫子庙", "秦淮河", "南京博物院", "总统府", "玄武湖", "鸡鸣寺", "牛首山"]),
        ("武汉", ["黄鹤楼", "东湖", "湖北省博物馆", "武汉长江大桥", "昙华林", "江汉路", "汉口江滩", "古德寺", "武汉大学"]),
        ("长沙", ["橘子洲", "岳麓山", "岳麓书院", "湖南博物院", "太平老街", "天心阁", "杜甫江阁", "梅溪湖", "谢子龙影像艺术馆"]),
        ("大理", ["大理古城", "洱海", "崇圣寺三塔", "苍山", "喜洲古镇", "双廊古镇", "蝴蝶泉", "南诏风情岛", "沙溪古镇"]),
        ("厦门", ["鼓浪屿", "南普陀寺", "厦门园林植物园", "环岛路", "曾厝垵", "中山路", "沙坡尾", "集美学村", "胡里山炮台"]),
        ("珠海", ["珠海渔女", "日月贝", "情侣路", "景山公园", "圆明新园", "长隆海洋王国", "外伶仃岛", "东澳岛", "淇澳岛"])
    ]
  static let spots = spotGroups.flatMap { group in group.names.map { AITripSpot(city: group.city, name: $0) } }
  static func matchingCities(_ search: String) -> [String] {
    let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
    return cities.filter { query.isEmpty || $0.localizedStandardContains(query) }
  }
  static func matchingSpots(cities: [String], query: String) -> [AITripSpot] {
    let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return spots.filter { cities.contains($0.city) && (query.isEmpty || $0.city.localizedStandardContains(query) || $0.name.localizedStandardContains(query)) }
  }
}

struct AITripSelection: Equatable {
  private(set) var cities: [String] = []
  private(set) var spots: [AITripSpot] = []
  mutating func toggleCity(_ city: String) {
    guard AITripCatalog.cities.contains(city) else { return }
    if cities.contains(city) {
      cities.removeAll { $0 == city }
      spots.removeAll { $0.city == city }
    } else if cities.count < 10 { cities.append(city) }
  }
  mutating func toggleSpot(_ spot: AITripSpot) {
    guard cities.contains(spot.city), AITripCatalog.spots.contains(spot) else { return }
    if spots.contains(spot) { spots.removeAll { $0 == spot } }
    else if spots.count < 30 { spots.append(spot) }
  }
}
