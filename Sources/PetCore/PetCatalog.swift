import Foundation

/// One cube pet from Kenney's Cube Pets 3.0 pack.
public struct PetInfo: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let englishName: String
    /// Pinyin and alternate names, used by the picker's search field.
    public let keywords: String

    public init(id: String, name: String, englishName: String, keywords: String = "") {
        self.id = id
        self.name = name
        self.englishName = englishName
        self.keywords = keywords
    }

    public var modelFileName: String { "animal-\(id).obj" }
    public var previewFileName: String { "animal-\(id).png" }

    public var searchText: String {
        "\(name) \(englishName) \(id) \(keywords)".lowercased()
    }

    /// Primary display name in the given UI language.
    public func displayName(language: AppLanguage = L10n.language) -> String {
        language == .zhHans ? name : englishName
    }

    /// Secondary name shown under the primary one (and kept searchable in both).
    public func alternateName(language: AppLanguage = L10n.language) -> String {
        language == .zhHans ? englishName : name
    }
}

public enum PetCatalog {
    public static let defaultPetID = "cat"

    /// Curated order: favourites first, then the rest of the pack alphabetically.
    public static let all: [PetInfo] = [
        PetInfo(id: "cat", name: "猫咪", englishName: "Cat", keywords: "mao mi"),
        PetInfo(id: "dog", name: "小狗", englishName: "Dog", keywords: "xiao gou gou"),
        PetInfo(id: "bunny", name: "兔子", englishName: "Bunny", keywords: "tu zi tu"),
        PetInfo(id: "panda", name: "熊猫", englishName: "Panda", keywords: "xiong mao"),
        PetInfo(id: "fox", name: "狐狸", englishName: "Fox", keywords: "hu li"),
        PetInfo(id: "penguin", name: "企鹅", englishName: "Penguin", keywords: "qi e"),
        PetInfo(id: "dragon", name: "小龙", englishName: "Dragon", keywords: "xiao long long"),
        PetInfo(id: "unicorn", name: "独角兽", englishName: "Unicorn", keywords: "du jiao shou"),
        PetInfo(id: "axolotl", name: "美西螈", englishName: "Axolotl", keywords: "mei xi yuan liu jiao kong long"),
        PetInfo(id: "bee", name: "蜜蜂", englishName: "Bee", keywords: "mi feng"),
        PetInfo(id: "chick", name: "小鸡", englishName: "Chick", keywords: "xiao ji ji"),
        PetInfo(id: "hamster", name: "仓鼠", englishName: "Hamster", keywords: "cang shu"),
        PetInfo(id: "koala", name: "考拉", englishName: "Koala", keywords: "kao la shu xiong"),
        PetInfo(id: "lion", name: "狮子", englishName: "Lion", keywords: "shi zi"),
        PetInfo(id: "tiger", name: "老虎", englishName: "Tiger", keywords: "lao hu"),
        PetInfo(id: "elephant", name: "大象", englishName: "Elephant", keywords: "da xiang"),
        PetInfo(id: "giraffe", name: "长颈鹿", englishName: "Giraffe", keywords: "chang jing lu"),
        PetInfo(id: "monkey", name: "猴子", englishName: "Monkey", keywords: "hou zi"),
        PetInfo(id: "parrot", name: "鹦鹉", englishName: "Parrot", keywords: "ying wu"),
        PetInfo(id: "raccoon", name: "浣熊", englishName: "Raccoon", keywords: "huan xiong"),
        PetInfo(id: "squirrel", name: "松鼠", englishName: "Squirrel", keywords: "song shu"),
        PetInfo(id: "deer", name: "小鹿", englishName: "Deer", keywords: "xiao lu lu"),
        PetInfo(id: "goat", name: "山羊", englishName: "Goat", keywords: "shan yang"),
        PetInfo(id: "cow", name: "奶牛", englishName: "Cow", keywords: "nai niu"),
        PetInfo(id: "pig", name: "小猪", englishName: "Pig", keywords: "xiao zhu zhu"),
        PetInfo(id: "polar", name: "北极熊", englishName: "Polar Bear", keywords: "bei ji xiong bai xiong"),
        PetInfo(id: "yeti", name: "雪怪", englishName: "Yeti", keywords: "xue guai da xue guai"),
        PetInfo(id: "crystal-golem", name: "水晶魔像", englishName: "Crystal Golem", keywords: "shui jing mo xiang"),
        PetInfo(id: "crab", name: "螃蟹", englishName: "Crab", keywords: "pang xie"),
        PetInfo(id: "fish", name: "小鱼", englishName: "Fish", keywords: "xiao yu yu"),
        PetInfo(id: "mallard", name: "绿头鸭", englishName: "Mallard", keywords: "lv tou ya ya zi"),
        PetInfo(id: "eagle", name: "老鹰", englishName: "Eagle", keywords: "lao ying ying"),
        PetInfo(id: "beaver", name: "河狸", englishName: "Beaver", keywords: "he li"),
        PetInfo(id: "beetle", name: "甲虫", englishName: "Beetle", keywords: "jia chong"),
        PetInfo(id: "buffalo", name: "水牛", englishName: "Buffalo", keywords: "shui niu"),
        PetInfo(id: "caterpillar", name: "毛毛虫", englishName: "Caterpillar", keywords: "mao mao chong"),
        PetInfo(id: "donkey", name: "小驴", englishName: "Donkey", keywords: "xiao lv"),
        PetInfo(id: "hog", name: "野猪", englishName: "Hog", keywords: "ye zhu"),
        PetInfo(id: "hyena", name: "鬣狗", englishName: "Hyena", keywords: "lie gou"),
        PetInfo(id: "jackalope", name: "鹿角兔", englishName: "Jackalope", keywords: "lu jiao tu"),
        PetInfo(id: "mouse", name: "小老鼠", englishName: "Mouse", keywords: "lao shu xiao lao shu"),
        PetInfo(id: "platypus", name: "鸭嘴兽", englishName: "Platypus", keywords: "ya zui shou"),
        PetInfo(id: "skunk", name: "臭鼬", englishName: "Skunk", keywords: "chou you"),
        PetInfo(id: "tapir", name: "貘", englishName: "Tapir", keywords: "mo"),
        PetInfo(id: "zebra", name: "斑马", englishName: "Zebra", keywords: "ban ma")
    ]

    public static func info(for id: String) -> PetInfo {
        all.first(where: { $0.id == id }) ?? all[0]
    }

    public static func modelURL(for pet: PetInfo) -> URL? {
        resourceURL("Models/\(pet.modelFileName)")
    }

    public static func previewURL(for pet: PetInfo) -> URL? {
        resourceURL("Previews/\(pet.previewFileName)")
    }

    public static func textureURL() -> URL? {
        resourceURL("Models/Textures/colormap.png")
    }

    private static let resourceRoot: URL? = {
        let fm = FileManager.default
        let probe = "Models/animal-cat.obj"

        // Packaged .app: Contents/Resources is the first place to look. Check
        // it before touching Bundle.module, which traps if its SwiftPM bundle
        // is absent (as it is in a standalone app bundle).
        if let mainResources = Bundle.main.resourceURL,
           fm.fileExists(atPath: mainResources.appendingPathComponent(probe).path) {
            return mainResources
        }

        // swift run / swift test: SwiftPM's resource bundle.
        if let moduleResources = Bundle.module.resourceURL,
           fm.fileExists(atPath: moduleResources.appendingPathComponent(probe).path) {
            return moduleResources
        }
        let moduleBundle = Bundle.module.bundleURL
        if fm.fileExists(atPath: moduleBundle.appendingPathComponent(probe).path) {
            return moduleBundle
        }
        return nil
    }()

    private static func resourceURL(_ relativePath: String) -> URL? {
        guard let root = resourceRoot else { return nil }
        let url = root.appendingPathComponent(relativePath)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}
