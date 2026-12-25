import Foundation

/// Concrete UI language. Add a case here plus its table entries to add a locale.
public enum AppLanguage: String, CaseIterable, Sendable {
    case zhHans = "zh-Hans"
    case en = "en"

    /// First supported language among the user's preferred languages.
    /// Falls back to Simplified Chinese, the app's original language.
    public static func systemDefault(preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        for tag in preferred {
            let lower = tag.lowercased()
            if lower.hasPrefix("zh") { return .zhHans }
            if lower.hasPrefix("en") { return .en }
        }
        return .zhHans
    }
}

/// User-selectable language setting, persisted in UserDefaults.
public enum LanguagePreference: String, CaseIterable, Sendable {
    case system
    case zhHans = "zh-Hans"
    case en = "en"

    public func resolved(preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        switch self {
        case .system: return AppLanguage.systemDefault(preferred: preferred)
        case .zhHans: return .zhHans
        case .en: return .en
        }
    }
}

public enum L10nKey: String, CaseIterable, Sendable {
    case appName

    case menuPet = "menu.pet"
    case menuFeed = "menu.feed"
    case menuPlay = "menu.play"
    case menuSleep = "menu.sleep"
    case menuWake = "menu.wake"
    case menuChangePet = "menu.changePet"
    case menuResetPosition = "menu.resetPosition"
    case menuSize = "menu.size"
    case menuAlwaysOnTop = "menu.alwaysOnTop"
    case menuHideInFullscreen = "menu.hideInFullscreen"
    case menuHidePet = "menu.hidePet"
    case menuShowPet = "menu.showPet"
    case menuQuit = "menu.quit"
    case menuLanguage = "menu.language"

    case sizeSmall = "size.small"
    case sizeMedium = "size.medium"
    case sizeLarge = "size.large"

    case languageSystem = "language.system"
    case languageZhHans = "language.zhHans"
    case languageEnglish = "language.en"

    case statsMood = "stats.mood"
    case statsFullness = "stats.fullness"
    case statsEnergy = "stats.energy"

    case pickerWindowTitle = "picker.windowTitle"
    case pickerTitle = "picker.title"
    case pickerSubtitle = "picker.subtitle"
    case pickerDone = "picker.done"
    case pickerDoneAccessibility = "picker.doneAccessibility"
    case pickerSearchPlaceholder = "picker.searchPlaceholder"
    case pickerClearSearch = "picker.clearSearch"
    case pickerEmptyTitle = "picker.emptyTitle"
    case pickerEmptyHint = "picker.emptyHint"
    case pickerClearButton = "picker.clearButton"

    case speechExhausted = "speech.exhausted"
    case speechGoodnight = "speech.goodnight"
    case speechWhoa = "speech.whoa"
    case speechPutDown = "speech.putDown"
    case speechGreetingFirst = "speech.greetingFirst"
    case speechGreetingBack = "speech.greetingBack"
    case speechGreetingNewPet = "speech.greetingNewPet"

    case usageHeader = "usage.header"
    case usageTitle = "usage.title"
    case usageRun = "usage.run"
    case usageRenderIcon = "usage.renderIcon"
    case usageRenderSnapshots = "usage.renderSnapshots"
    case usageHelp = "usage.help"
    case usageInteractions = "usage.interactions"
    case usageClick = "usage.click"
    case usageDoubleClick = "usage.doubleClick"
    case usageDrag = "usage.drag"
    case usageRightClick = "usage.rightClick"
    case usageMenuBar = "usage.menuBar"
}

/// Randomizable groups of pet speech lines.
public enum MessageGroup: String, CaseIterable, Sendable {
    case pet, feed, play, idle, hungry, tired, wake, busy, full, playTired, land, graze
}

public enum L10n {
    public static let defaultsKey = "appLanguage"

    public static var preference: LanguagePreference {
        get {
            guard let raw = UserDefaults.standard.string(forKey: defaultsKey),
                  let preference = LanguagePreference(rawValue: raw) else { return .system }
            return preference
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey)
        }
    }

    public static var language: AppLanguage { preference.resolved() }

    public static func string(_ key: L10nKey, language: AppLanguage = L10n.language) -> String {
        strings[language]?[key] ?? strings[.zhHans]?[key] ?? key.rawValue
    }

    public static func format(_ key: L10nKey, _ argument: String, language: AppLanguage = L10n.language) -> String {
        string(key, language: language).replacingOccurrences(of: "%@", with: argument)
    }

    public static func messages(_ group: MessageGroup, language: AppLanguage = L10n.language) -> [String] {
        messageTables[language]?[group] ?? messageTables[.zhHans]?[group] ?? []
    }

    private static let strings: [AppLanguage: [L10nKey: String]] = [
        .zhHans: [
            .appName: "方块宠物",
            .menuPet: "摸摸头",
            .menuFeed: "喂食",
            .menuPlay: "陪它玩",
            .menuSleep: "哄它睡觉",
            .menuWake: "叫醒它",
            .menuChangePet: "更换宠物…",
            .menuResetPosition: "回到桌面底部",
            .menuSize: "大小",
            .menuAlwaysOnTop: "始终置顶",
            .menuHideInFullscreen: "全屏应用中隐藏",
            .menuHidePet: "隐藏宠物",
            .menuShowPet: "显示宠物",
            .menuQuit: "退出方块宠物",
            .menuLanguage: "语言",
            .sizeSmall: "小",
            .sizeMedium: "中",
            .sizeLarge: "大",
            .languageSystem: "跟随系统",
            .languageZhHans: "简体中文",
            .languageEnglish: "English",
            .statsMood: "心情",
            .statsFullness: "饱食",
            .statsEnergy: "精力",
            .pickerWindowTitle: "更换宠物",
            .pickerTitle: "挑一只方块宠物",
            .pickerSubtitle: "点一下就能换上，它会立刻出现在桌面上",
            .pickerDone: "完成",
            .pickerDoneAccessibility: "完成并关闭",
            .pickerSearchPlaceholder: "搜索名字、英文或拼音",
            .pickerClearSearch: "清空搜索",
            .pickerEmptyTitle: "没找到这位小伙伴",
            .pickerEmptyHint: "换个名字试试，比如「猫」「mao」或「dragon」",
            .pickerClearButton: "清空搜索",
            .speechExhausted: "好困…我先睡一会儿",
            .speechGoodnight: "晚安…做个好梦",
            .speechWhoa: "哇啊——！",
            .speechPutDown: "放我下来～",
            .speechGreetingFirst: "你好，我是%@！点我摸摸头，拖我出去玩～",
            .speechGreetingBack: "我回来啦～",
            .speechGreetingNewPet: "你好，我是%@！",
            .usageHeader: "方块宠物 (CubePets) — 基于 Kenney Cube Pets 3.0 的 macOS 桌面宠物",
            .usageTitle: "用法:",
            .usageRun: "  CubePets                         启动桌面宠物（菜单栏应用）",
            .usageRenderIcon: "  CubePets --render-icon <out.png> 渲染 1024×1024 应用图标",
            .usageRenderSnapshots: "  CubePets --render-snapshots <dir> 渲染各状态截图到目录",
            .usageHelp: "  CubePets --help                  显示帮助",
            .usageInteractions: "交互:",
            .usageClick: "  单击宠物    摸摸头",
            .usageDoubleClick: "  双击宠物    陪它玩",
            .usageDrag: "  拖动宠物    拎起来，松手后落回桌面底部",
            .usageRightClick: "  右键宠物    打开功能菜单",
            .usageMenuBar: "  菜单栏图标  喂食、玩耍、睡觉、更换宠物、大小、置顶、隐藏、退出"
        ],
        .en: [
            .appName: "CubePets",
            .menuPet: "Pet",
            .menuFeed: "Feed",
            .menuPlay: "Play",
            .menuSleep: "Put to Sleep",
            .menuWake: "Wake Up",
            .menuChangePet: "Change Pet…",
            .menuResetPosition: "Back to Bottom",
            .menuSize: "Size",
            .menuAlwaysOnTop: "Always on Top",
            .menuHideInFullscreen: "Hide in Fullscreen Apps",
            .menuHidePet: "Hide Pet",
            .menuShowPet: "Show Pet",
            .menuQuit: "Quit CubePets",
            .menuLanguage: "Language",
            .sizeSmall: "Small",
            .sizeMedium: "Medium",
            .sizeLarge: "Large",
            .languageSystem: "Follow System",
            .languageZhHans: "简体中文",
            .languageEnglish: "English",
            .statsMood: "Mood",
            .statsFullness: "Fullness",
            .statsEnergy: "Energy",
            .pickerWindowTitle: "Change Pet",
            .pickerTitle: "Pick a Cube Pet",
            .pickerSubtitle: "Click one to switch — it'll appear on your desktop right away",
            .pickerDone: "Done",
            .pickerDoneAccessibility: "Done and close",
            .pickerSearchPlaceholder: "Search name, English, or pinyin",
            .pickerClearSearch: "Clear search",
            .pickerEmptyTitle: "No pets found",
            .pickerEmptyHint: "Try another name, like “cat”, “mao”, or “dragon”",
            .pickerClearButton: "Clear Search",
            .speechExhausted: "So sleepy… I'll take a nap",
            .speechGoodnight: "Good night… sweet dreams",
            .speechWhoa: "Whoa—!",
            .speechPutDown: "Put me down~",
            .speechGreetingFirst: "Hi, I'm %@! Click to pet me, drag me out to play~",
            .speechGreetingBack: "I'm back~",
            .speechGreetingNewPet: "Hi, I'm %@!",
            .usageHeader: "CubePets — a macOS desktop pet powered by Kenney Cube Pets 3.0",
            .usageTitle: "Usage:",
            .usageRun: "  CubePets                         Launch the desktop pet (menu bar app)",
            .usageRenderIcon: "  CubePets --render-icon <out.png> Render the 1024×1024 app icon",
            .usageRenderSnapshots: "  CubePets --render-snapshots <dir> Render state snapshots into a directory",
            .usageHelp: "  CubePets --help                  Show this help",
            .usageInteractions: "Interactions:",
            .usageClick: "  Click pet        Pet",
            .usageDoubleClick: "  Double-click pet Play",
            .usageDrag: "  Drag pet         Pick up; drop it back to the bottom of the desktop",
            .usageRightClick: "  Right-click pet  Open the action menu",
            .usageMenuBar: "  Menu bar icon    Feed, play, sleep, change pet, size, always on top, hide, quit"
        ]
    ]

    private static let messageTables: [AppLanguage: [MessageGroup: [String]]] = [
        .zhHans: [
            .pet: ["好舒服～", "再摸摸～", "嘿嘿嘿", "最喜欢你了！", "呼噜呼噜…", "痒痒的～"],
            .feed: ["开饭啦！", "啊呜啊呜～", "是我最爱的零食！", "好吃！"],
            .play: ["接住小球！", "一起玩吧～", "看我的！", "球球别跑～"],
            .idle: ["今天也要开心呀～", "要不要摸摸我？", "我在陪你哦", "坐久了要起来动一动～",
                    "工作辛苦啦", "偷偷看你一眼"],
            .hungry: ["肚子咕咕叫了…", "有点饿，想吃东西～", "有零食吗？"],
            .tired: ["有点累了…晚安", "充电时间到～", "眼皮好重…"],
            .wake: ["睡饱啦！", "伸个懒腰～", "早上好！", "唔…我醒啦"],
            .busy: ["嘿嘿～", "别闹啦～", "再摸一下嘛"],
            .full: ["吃不下啦，肚子圆滚滚的～", "真的吃不下了…"],
            .playTired: ["太困啦，先让我睡一会儿…", "没力气玩了，想睡觉…"],
            .land: ["安全着陆！", "哎哟…屁股疼", "稳稳落地～"],
            .graze: ["有点饿了，先吃点草垫垫～", "青草也挺香的", "自己动手，丰衣足食～", "嚼嚼嚼…"]
        ],
        .en: [
            .pet: ["So cozy~", "Pet me again~", "Hehehe", "I like you the most!", "Purr purr…", "That tickles~"],
            .feed: ["Dinner time!", "Nom nom~", "My favorite snack!", "Yummy!"],
            .play: ["Catch the ball!", "Let's play~", "Watch me!", "Don't run away, ball~"],
            .idle: ["Let's have a good day~", "Wanna pet me?", "I'm here with you",
                    "Stretch a little after sitting so long~", "Good work today", "Just peeking at you"],
            .hungry: ["My tummy is rumbling…", "A little hungry, got a snack?", "Any snacks?"],
            .tired: ["A bit tired… good night", "Recharge time~", "My eyelids are so heavy…"],
            .wake: ["All rested!", "Big stretch~", "Good morning!", "Mm… I'm awake"],
            .busy: ["Hehe~", "Stop it~", "One more pet~"],
            .full: ["Can't eat another bite, my belly's round~", "Really full…"],
            .playTired: ["Too sleepy, let me nap first…", "No energy to play, I want to sleep…"],
            .land: ["Safe landing!", "Ouch… my bottom", "Landed cleanly~"],
            .graze: ["A bit hungry, let me nibble some grass~", "Grass tastes pretty good", "Helping myself to a snack~", "Munch munch…"]
        ]
    ]
}
