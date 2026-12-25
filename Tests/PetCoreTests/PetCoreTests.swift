import CoreGraphics
import XCTest
@testable import PetCore

final class PetCoreTests: XCTestCase {
    private func makeBrain(stats: PetStats = PetStats(), roll: @escaping () -> Double = { 0.99 }) -> PetBrain {
        PetBrain(stats: stats, random: roll)
    }

    func testCatalogContainsEveryAnimalAndResource() {
        XCTAssertEqual(PetCatalog.all.count, 45)
        XCTAssertEqual(Set(PetCatalog.all.map(\.id)).count, 45)
        for pet in PetCatalog.all {
            XCTAssertNotNil(PetCatalog.modelURL(for: pet), "Missing model for \(pet.id)")
            XCTAssertNotNil(PetCatalog.previewURL(for: pet), "Missing preview for \(pet.id)")
        }
        XCTAssertNotNil(PetCatalog.textureURL())
        XCTAssertEqual(PetCatalog.info(for: "cat").name, "猫咪")
    }

    func testPettingEntersHappyThenReturnsToIdle() {
        let brain = makeBrain()
        let before = brain.stats.mood
        let events = brain.pet()
        XCTAssertEqual(brain.activity.kind, .happy)
        XCTAssertTrue(events.contains(.hearts(3)))
        XCTAssertGreaterThan(brain.stats.mood, before)

        _ = brain.update(dt: 1.8)
        XCTAssertEqual(brain.activity.kind, .idle)
    }

    func testFeedingRaisesFullnessAndEnds() {
        let brain = makeBrain(stats: PetStats(mood: 50, fullness: 40, energy: 80))
        let events = brain.feed()
        XCTAssertEqual(brain.activity.kind, .eating)
        XCTAssertTrue(events.contains(.entered(.eating)))
        XCTAssertEqual(brain.stats.fullness, 72, accuracy: 0.01)

        _ = brain.update(dt: 2.7)
        XCTAssertEqual(brain.activity.kind, .idle)
    }

    func testHungryPetGrazesAutomaticallyAndRecoversFullness() {
        let brain = makeBrain(stats: PetStats(mood: 70, fullness: 22, energy: 80))
        let events = brain.update(dt: 0.1)
        XCTAssertEqual(brain.activity.kind, .grazing)
        XCTAssertTrue(events.contains(.entered(.grazing)))

        let fullnessBefore = brain.stats.fullness
        _ = brain.update(dt: 3.0)
        XCTAssertEqual(brain.activity.kind, .grazing)
        XCTAssertGreaterThan(brain.stats.fullness, fullnessBefore + 20)

        _ = brain.update(dt: 1.1)
        XCTAssertNotEqual(brain.activity.kind, .grazing)
        XCTAssertGreaterThan(brain.stats.fullness, PetBrain.autoGrazeFullnessThreshold)
    }

    func testPetDoesNotGrazeWhenFullOrAsleep() {
        let full = makeBrain(stats: PetStats(mood: 70, fullness: 80, energy: 80))
        _ = full.update(dt: 0.1)
        XCTAssertNotEqual(full.activity.kind, .grazing)

        let sleepy = makeBrain(stats: PetStats(mood: 70, fullness: 5, energy: 80))
        _ = sleepy.toggleSleep()
        _ = sleepy.update(dt: 0.1)
        XCTAssertEqual(sleepy.activity.kind, .sleeping)
    }

    func testFeedingWhenFullDoesNotChangeActivity() {
        let brain = makeBrain(stats: PetStats(mood: 50, fullness: 99, energy: 80))
        let events = brain.feed()
        XCTAssertEqual(brain.activity.kind, .idle)
        XCTAssertFalse(events.contains(.entered(.eating)))
    }

    func testPlayingSpendsEnergyAndEnds() {
        let brain = makeBrain(stats: PetStats(mood: 50, fullness: 70, energy: 80))
        let events = brain.play()
        XCTAssertEqual(brain.activity.kind, .playing)
        XCTAssertTrue(events.contains(.sparkles))
        XCTAssertEqual(brain.stats.energy, 73, accuracy: 0.01)

        _ = brain.update(dt: 4.3)
        XCTAssertEqual(brain.activity.kind, .idle)
    }

    func testPlayRefusesWhenExhausted() {
        let brain = makeBrain(stats: PetStats(mood: 50, fullness: 70, energy: 8))
        let events = brain.play()
        XCTAssertEqual(brain.activity.kind, .idle)
        XCTAssertFalse(events.contains(.sparkles))
    }

    func testExhaustionForcesSleepAndFullEnergyWakes() {
        let brain = makeBrain(stats: PetStats(mood: 70, fullness: 70, energy: 5))
        _ = brain.update(dt: 0.1)
        XCTAssertEqual(brain.activity.kind, .sleeping)

        _ = brain.update(dt: 25)
        XCTAssertEqual(brain.activity.kind, .idle)
        XCTAssertGreaterThan(brain.stats.energy, 98)
    }

    func testToggleSleepWakes() {
        let brain = makeBrain()
        _ = brain.toggleSleep()
        XCTAssertEqual(brain.activity.kind, .sleeping)
        _ = brain.toggleSleep()
        XCTAssertEqual(brain.activity.kind, .idle)
    }

    func testFullEnergyNapStillLastsAMoment() {
        let brain = makeBrain(stats: PetStats(mood: 80, fullness: 80, energy: 100))
        _ = brain.toggleSleep()
        _ = brain.update(dt: 1.0)
        XCTAssertEqual(brain.activity.kind, .sleeping)
        _ = brain.update(dt: 2.2)
        XCTAssertEqual(brain.activity.kind, .idle)
    }

    func testDragFallLandLifecycle() {
        let brain = makeBrain()
        _ = brain.beginDrag()
        XCTAssertEqual(brain.activity.kind, .dragged)
        XCTAssertTrue(brain.pet().isEmpty, "Petting must be ignored while dragging")

        _ = brain.endDrag()
        XCTAssertEqual(brain.activity.kind, .falling)
        _ = brain.land()
        XCTAssertEqual(brain.activity.kind, .idle)
    }

    func testWalkingReversesAtScreenEdge() {
        let brain = makeBrain(stats: PetStats(mood: 80, fullness: 80, energy: 80), roll: { 0.1 })
        _ = brain.update(dt: 3.0)
        guard case .walking(let direction) = brain.activity else {
            return XCTFail("Expected walking, got \(brain.activity)")
        }
        XCTAssertEqual(direction, -1)
        let timeBefore = brain.activityTime
        brain.reverseWalking()
        guard case .walking(let reversed) = brain.activity else {
            return XCTFail("Expected walking after reverse")
        }
        XCTAssertEqual(reversed, 1)
        XCTAssertEqual(brain.activityTime, timeBefore, accuracy: 0.0001)
    }

    func testOfflineTimeIsBoundedAndRestsPet() {
        let brain = makeBrain(stats: PetStats(mood: 80, fullness: 80, energy: 20))
        brain.applyOfflineTime(48 * 3600)
        XCTAssertEqual(brain.stats.energy, 100, accuracy: 0.01)
        XCTAssertEqual(brain.stats.fullness, 8, accuracy: 0.01)
        XCTAssertEqual(brain.stats.mood, 51.2, accuracy: 0.01)
    }

    func testLocalizationTablesCoverEveryKeyAndGroup() {
        for language in AppLanguage.allCases {
            for key in L10nKey.allCases {
                let value = L10n.string(key, language: language)
                XCTAssertFalse(value.isEmpty, "\(language) missing key \(key)")
                XCTAssertNotEqual(value, key.rawValue, "\(language) missing key \(key)")
            }
            for group in MessageGroup.allCases {
                XCTAssertFalse(L10n.messages(group, language: language).isEmpty,
                               "\(language) missing messages for \(group)")
            }
        }
    }

    func testSystemLanguageResolution() {
        XCTAssertEqual(AppLanguage.systemDefault(preferred: ["zh-Hans-CN", "en-US"]), .zhHans)
        XCTAssertEqual(AppLanguage.systemDefault(preferred: ["zh-TW"]), .zhHans)
        XCTAssertEqual(AppLanguage.systemDefault(preferred: ["en-US", "zh-Hans"]), .en)
        XCTAssertEqual(AppLanguage.systemDefault(preferred: ["ja-JP", "en-GB"]), .en)
        XCTAssertEqual(AppLanguage.systemDefault(preferred: ["ja-JP"]), .zhHans)
        XCTAssertEqual(LanguagePreference.system.resolved(preferred: ["en-US"]), .en)
        XCTAssertEqual(LanguagePreference.en.resolved(preferred: ["zh-Hans"]), .en)
        XCTAssertEqual(LanguagePreference.zhHans.resolved(preferred: ["en-US"]), .zhHans)
    }

    func testLocalizedStringsAndPetNames() {
        XCTAssertEqual(L10n.string(.menuFeed, language: .en), "Feed")
        XCTAssertEqual(L10n.string(.menuFeed, language: .zhHans), "喂食")
        XCTAssertEqual(L10n.format(.speechGreetingNewPet, "Cat", language: .en), "Hi, I'm Cat!")
        let cat = PetCatalog.info(for: "cat")
        XCTAssertEqual(cat.displayName(language: .zhHans), "猫咪")
        XCTAssertEqual(cat.alternateName(language: .zhHans), "Cat")
        XCTAssertEqual(cat.displayName(language: .en), "Cat")
        XCTAssertEqual(cat.alternateName(language: .en), "猫咪")
    }

    func testStatsStayClamped() {
        let brain = makeBrain(stats: PetStats(mood: 500, fullness: -20, energy: 100))
        _ = brain.update(dt: 10)
        XCTAssertTrue((0...100).contains(brain.stats.mood))
        XCTAssertTrue((0...100).contains(brain.stats.fullness))
        XCTAssertTrue((0...100).contains(brain.stats.energy))
    }

    func testWalkingOffLedgeFallsAndLands() {
        let brain = makeBrain(stats: PetStats(mood: 80, fullness: 80, energy: 80), roll: { 0.1 })
        _ = brain.update(dt: 3.0)
        guard case .walking = brain.activity else {
            return XCTFail("Expected walking, got \(brain.activity)")
        }
        let events = brain.beginFall()
        XCTAssertEqual(brain.activity.kind, .falling)
        XCTAssertTrue(events.contains(.entered(.falling)))
        _ = brain.land()
        XCTAssertEqual(brain.activity.kind, .idle)
    }

    func testScreenLayoutWalksAcrossAdjacentScreens() {
        let left = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let right = CGRect(x: 1920, y: 0, width: 2560, height: 1440)
        let layout = ScreenLayout(screens: [left, right])
        let halfWidth: CGFloat = 150
        let margin: CGFloat = 4

        XCTAssertEqual(layout.neighborIndex(of: 0, direction: 1), 1)
        XCTAssertEqual(layout.neighborIndex(of: 1, direction: -1), 0)
        XCTAssertNil(layout.neighborIndex(of: 0, direction: -1))
        XCTAssertEqual(layout.walkingLimit(from: 0, direction: 1, halfWidth: halfWidth, margin: margin),
                       right.maxX - halfWidth - margin)
        XCTAssertEqual(layout.walkingLimit(from: 1, direction: -1, halfWidth: halfWidth, margin: margin),
                       left.minX + halfWidth + margin)
        XCTAssertEqual(layout.horizontalChainBounds(containing: 0).minX, left.minX)
        XCTAssertEqual(layout.horizontalChainBounds(containing: 0).maxX, right.maxX)
    }

    func testScreenLayoutSeamBelongsToRightScreen() {
        let layout = ScreenLayout(screens: [
            CGRect(x: 0, y: 0, width: 1920, height: 1080),
            CGRect(x: 1920, y: 0, width: 1920, height: 1080),
        ])
        XCTAssertEqual(layout.screenIndex(forCenterX: 1919.9, feetY: 0), 0)
        XCTAssertEqual(layout.screenIndex(forCenterX: 1920, feetY: 0), 1)
    }

    func testScreenLayoutLandingPicksScreenUnderPet() {
        let high = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let low = CGRect(x: 1920, y: -400, width: 1920, height: 1080)
        let layout = ScreenLayout(screens: [high, low])

        let onHigh = layout.landing(forCenterX: 1000, feetY: 0)
        XCTAssertEqual(onHigh?.index, 0)
        XCTAssertEqual(onHigh?.floorY, 0)
        let onLow = layout.landing(forCenterX: 2000, feetY: 0)
        XCTAssertEqual(onLow?.index, 1)
        XCTAssertEqual(onLow?.floorY, -400)
        // Feet already below every floor: land on the lowest screen.
        let below = layout.landing(forCenterX: 2000, feetY: -600)
        XCTAssertEqual(below?.index, 1)
        XCTAssertEqual(below?.floorY, -400)
    }

    func testScreenLayoutSeparatesGapsAndVerticalStacks() {
        let base = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let gap = CGRect(x: 1100, y: 0, width: 1000, height: 800)
        let above = CGRect(x: 0, y: 800, width: 1000, height: 800)

        let gapped = ScreenLayout(screens: [base, gap])
        XCTAssertNil(gapped.neighborIndex(of: 0, direction: 1))
        XCTAssertEqual(gapped.walkingLimit(from: 0, direction: 1, halfWidth: 50, margin: 4), 946)
        XCTAssertEqual(gapped.horizontalChainBounds(containing: 0).maxX, base.maxX)

        let stacked = ScreenLayout(screens: [base, above])
        XCTAssertNil(stacked.neighborIndex(of: 0, direction: 1))
        XCTAssertEqual(stacked.screenIndex(forCenterX: 500, feetY: 0), 0)
        XCTAssertEqual(stacked.screenIndex(forCenterX: 500, feetY: 800), 1)
        XCTAssertEqual(stacked.unionFrame, base.union(above))
    }
}
