import Foundation

/// An answer that can be shown as a row in a choice list.
nonisolated protocol ChoiceOption: Hashable, Identifiable, Sendable {
    var title: String { get }
    var subtitle: String? { get }
}

nonisolated enum Gender: String, Codable, CaseIterable, ChoiceOption {
    case woman, man, nonBinary, undisclosed

    var id: Self { self }

    var title: String {
        switch self {
        case .woman: "Woman"
        case .man: "Man"
        case .nonBinary: "Non-binary"
        case .undisclosed: "Prefer not to say"
        }
    }

    var subtitle: String? { nil }
}

nonisolated enum AgeRange: String, Codable, CaseIterable, ChoiceOption {
    case under25, from25to34, from35to44, from45to54, over55

    var id: Self { self }

    var title: String {
        switch self {
        case .under25: "Under 25"
        case .from25to34: "25 – 34"
        case .from35to44: "35 – 44"
        case .from45to54: "45 – 54"
        case .over55: "55 or older"
        }
    }

    var subtitle: String? { nil }
}

nonisolated enum Concern: String, Codable, CaseIterable, ChoiceOption {
    case recedingHairline, crownThinning, wideningPart, overallThinning, shedding, patches, monitoring

    var id: Self { self }

    var title: String {
        switch self {
        case .recedingHairline: "Receding hairline"
        case .crownThinning: "Thinning at the crown"
        case .wideningPart: "Widening part"
        case .overallThinning: "Overall thinning"
        case .shedding: "Increased shedding"
        case .patches: "Patchy spots"
        case .monitoring: "Nothing yet"
        }
    }

    var subtitle: String? {
        switch self {
        case .recedingHairline: "Hairline or temples moving back"
        case .crownThinning: "A sparser spot on top or toward the back"
        case .wideningPart: "More scalp showing along your part"
        case .overallThinning: "Less volume or density all over"
        case .shedding: "More hair in the shower, brush or pillow"
        case .patches: "Distinct round or uneven patches"
        case .monitoring: "I just want to keep an eye on things"
        }
    }

    /// The order to present concerns in, leading with the patterns most typical for each group.
    static func ordered(for gender: Gender?) -> [Concern] {
        switch gender {
        case .woman:
            [.wideningPart, .overallThinning, .shedding, .recedingHairline, .crownThinning, .patches, .monitoring]
        case .man:
            [.recedingHairline, .crownThinning, .overallThinning, .shedding, .wideningPart, .patches, .monitoring]
        default:
            [.recedingHairline, .crownThinning, .wideningPart, .overallThinning, .shedding, .patches, .monitoring]
        }
    }
}

/// The regions of the scalp that Recrown tracks.
nonisolated enum ScalpZone: String, Codable, CaseIterable, ChoiceOption {
    case hairline, temples, midScalp, crown, sides, back

    var id: Self { self }

    var title: String {
        switch self {
        case .hairline: "Hairline"
        case .temples: "Temples"
        case .midScalp: "Top"
        case .crown: "Crown"
        case .sides: "Sides"
        case .back: "Back"
        }
    }

    var subtitle: String? { nil }
}

nonisolated enum LossDuration: String, Codable, CaseIterable, ChoiceOption {
    case underSixMonths, sixToTwelveMonths, oneToThreeYears, overThreeYears, unsure

    var id: Self { self }

    var title: String {
        switch self {
        case .underSixMonths: "In the last 6 months"
        case .sixToTwelveMonths: "6 – 12 months ago"
        case .oneToThreeYears: "1 – 3 years ago"
        case .overThreeYears: "More than 3 years ago"
        case .unsure: "I’m not sure"
        }
    }

    var subtitle: String? { nil }
}

nonisolated enum FamilyHistory: String, Codable, CaseIterable, ChoiceOption {
    case mothersSide, fathersSide, bothSides, noHistory, unsure

    var id: Self { self }

    var title: String {
        switch self {
        case .mothersSide: "Yes, on my mother’s side"
        case .fathersSide: "Yes, on my father’s side"
        case .bothSides: "Yes, on both sides"
        case .noHistory: "Not that I know of"
        case .unsure: "I’m not sure"
        }
    }

    var subtitle: String? { nil }
}

nonisolated enum Treatment: String, Codable, CaseIterable, ChoiceOption {
    case minoxidil, finasteride, spironolactone, supplements, medicatedShampoo
    case microneedling, lightTherapy, inClinic, transplant, nothing
    // Everyday care, ticked off with the treatments. The onboarding doesn't ask about it:
    // the answers on washing and styling decide what goes into the routine.
    case wash, looseStyle, noHeat

    var id: Self { self }

    /// True for everyday care, as opposed to something used against hair loss.
    var isCare: Bool {
        switch self {
        case .wash, .looseStyle, .noHeat: true
        default: false
        }
    }

    /// What the onboarding asks about: everything but the care items.
    static var asked: [Treatment] {
        allCases.filter { !$0.isCare }
    }

    var title: String {
        switch self {
        case .minoxidil: "Minoxidil"
        case .finasteride: "Finasteride or dutasteride"
        case .spironolactone: "Spironolactone"
        case .supplements: "Supplements"
        case .medicatedShampoo: "Medicated shampoo"
        case .microneedling: "Microneedling"
        case .lightTherapy: "Laser cap or comb"
        case .inClinic: "PRP or in-clinic treatments"
        case .transplant: "Hair transplant"
        case .nothing: "Nothing yet"
        case .wash: "Wash hair"
        case .looseStyle: "Loose hairstyle"
        case .noHeat: "No heat styling"
        }
    }

    var subtitle: String? {
        switch self {
        case .minoxidil: "Topical or oral"
        case .supplements: "Biotin, iron, vitamin D and similar"
        case .medicatedShampoo: "Such as ketoconazole"
        case .lightTherapy: "Low-level light therapy"
        case .nothing: "I haven’t started anything"
        case .wash: "Shampoo on the scalp, then conditioner"
        case .looseStyle: "Nothing pulled tight today"
        case .noHeat: "Air-dry, no hot tools today"
        default: nil
        }
    }

    /// A compact name for summaries.
    var shortTitle: String {
        switch self {
        case .finasteride: "Finasteride"
        case .lightTherapy: "Light therapy"
        case .inClinic: "In-clinic treatments"
        default: title
        }
    }
}

nonisolated enum Goal: String, Codable, CaseIterable, ChoiceOption {
    case stopLoss, regrow, treatmentWorking, monitor, doctorVisit

    var id: Self { self }

    var title: String {
        switch self {
        case .stopLoss: "Stop further loss"
        case .regrow: "Regrow what I’ve lost"
        case .treatmentWorking: "Know if my treatment is working"
        case .monitor: "Monitor changes over time"
        case .doctorVisit: "Prepare for a doctor’s visit"
        }
    }

    var subtitle: String? {
        switch self {
        case .stopLoss: "Hold on to what I have"
        case .regrow: "Look for new growth in my photos"
        case .treatmentWorking: "Dated photos instead of guesswork"
        case .monitor: "Catch changes early"
        case .doctorVisit: "Bring clear records to my dermatologist"
        }
    }
}

nonisolated enum HairType: String, Codable, CaseIterable, ChoiceOption {
    case straight, wavy, curly, coily

    var id: Self { self }

    var title: String {
        switch self {
        case .straight: "Straight"
        case .wavy: "Wavy"
        case .curly: "Curly"
        case .coily: "Coily"
        }
    }

    var subtitle: String? {
        switch self {
        case .straight: "Lies flat from root to tip"
        case .wavy: "Loose bends or an S shape"
        case .curly: "Defined curls or ringlets"
        case .coily: "Tight coils or zigzags"
        }
    }
}

nonisolated enum HairLength: String, Codable, CaseIterable, ChoiceOption {
    case buzzed, short, medium, long

    var id: Self { self }

    var title: String {
        switch self {
        case .buzzed: "Shaved or buzzed"
        case .short: "Short"
        case .medium: "Medium"
        case .long: "Long"
        }
    }

    var subtitle: String? {
        switch self {
        case .buzzed: "A few millimeters at most"
        case .short: "Above the ears"
        case .medium: "Past the ears, down to the shoulders"
        case .long: "Below the shoulders"
        }
    }
}

nonisolated enum Shedding: String, Codable, CaseIterable, ChoiceOption {
    case hardlyAny, aFew, moreThanBefore, clumps, unsure

    var id: Self { self }

    var title: String {
        switch self {
        case .hardlyAny: "Hardly any"
        case .aFew: "A few hairs a day"
        case .moreThanBefore: "More than I used to"
        case .clumps: "Several hairs at a time"
        case .unsure: "I haven’t paid attention"
        }
    }

    var subtitle: String? {
        switch self {
        case .moreThanBefore: "It has picked up lately"
        case .clumps: "In the shower or when I run a hand through"
        default: nil
        }
    }
}

nonisolated enum ScalpFeel: String, Codable, CaseIterable, ChoiceOption {
    case comfortable, oily, flaky, itchy, tender

    var id: Self { self }

    var title: String {
        switch self {
        case .comfortable: "Comfortable"
        case .oily: "Oily"
        case .flaky: "Dry or flaky"
        case .itchy: "Itchy"
        case .tender: "Tender or sore"
        }
    }

    var subtitle: String? {
        switch self {
        case .comfortable: "Nothing I notice"
        case .oily: "Greasy within a day of washing"
        default: nil
        }
    }
}

nonisolated enum WashRhythm: String, Codable, CaseIterable, ChoiceOption {
    case daily, everyFewDays, weekly, lessOften

    var id: Self { self }

    var title: String {
        switch self {
        case .daily: "Every day"
        case .everyFewDays: "Every 2 – 3 days"
        case .weekly: "About once a week"
        case .lessOften: "Less often"
        }
    }

    var subtitle: String? { nil }
}

nonisolated enum StylingHabit: String, Codable, CaseIterable, ChoiceOption {
    case tightStyles, heat, coloring, headwear, concealers, noneOfThese

    var id: Self { self }

    var title: String {
        switch self {
        case .tightStyles: "Tight hairstyles"
        case .heat: "Heat styling"
        case .coloring: "Coloring or bleaching"
        case .headwear: "Hats or helmets most days"
        case .concealers: "Hair fibers or concealers"
        case .noneOfThese: "None of these"
        }
    }

    var subtitle: String? {
        switch self {
        case .tightStyles: "Ponytails, buns, braids or extensions"
        case .heat: "Blow dryer, straightener or curling iron"
        case .concealers: "They can hide scalp in a photo"
        default: nil
        }
    }
}

nonisolated enum StressLevel: String, Codable, CaseIterable, ChoiceOption {
    case low, moderate, high, veryHigh

    var id: Self { self }

    var title: String {
        switch self {
        case .low: "Low"
        case .moderate: "Moderate"
        case .high: "High"
        case .veryHigh: "Very high"
        }
    }

    var subtitle: String? {
        switch self {
        case .low: "Things are calm"
        case .moderate: "The usual ups and downs"
        case .high: "It has been a demanding stretch"
        case .veryHigh: "It has been a lot for a while"
        }
    }
}

nonisolated enum CheckHabit: String, Codable, CaseIterable, ChoiceOption {
    case mirror, photos, someoneElse, avoid

    var id: Self { self }

    var title: String {
        switch self {
        case .mirror: "In the mirror"
        case .photos: "Photos now and then"
        case .someoneElse: "I ask someone else"
        case .avoid: "I try not to look"
        }
    }

    var subtitle: String? { nil }
}

nonisolated enum Mindshare: String, Codable, CaseIterable, ChoiceOption {
    case rarely, sometimes, mostDays, constantly

    var id: Self { self }

    var title: String {
        switch self {
        case .rarely: "Rarely"
        case .sometimes: "Now and then"
        case .mostDays: "Most days"
        case .constantly: "Almost all the time"
        }
    }

    var subtitle: String? { nil }
}

nonisolated enum TrackingSpan: String, Codable, CaseIterable, ChoiceOption {
    case threeMonths, sixMonths, year, openEnded

    var id: Self { self }

    var title: String {
        switch self {
        case .threeMonths: "3 months"
        case .sixMonths: "6 months"
        case .year: "A year"
        case .openEnded: "As long as it takes"
        }
    }

    var subtitle: String? {
        switch self {
        case .threeMonths: "A first comparison or two"
        case .sixMonths: "Long enough for slow changes to show"
        case .year: "A full year of scans"
        case .openEnded: nil
        }
    }
}

nonisolated enum ScanCadence: String, Codable, CaseIterable, ChoiceOption {
    case biweekly, monthly, quarterly

    var id: Self { self }

    var title: String {
        switch self {
        case .biweekly: "Every 2 weeks"
        case .monthly: "Monthly"
        case .quarterly: "Every 3 months"
        }
    }

    var subtitle: String? {
        switch self {
        case .biweekly: "Close tracking for a new treatment"
        case .monthly: "The sweet spot for most people"
        case .quarterly: "Low-effort check-ins"
        }
    }

    /// Labels for the first scans after the baseline, used in the timeline preview.
    var milestones: [String] {
        switch self {
        case .biweekly: ["Week 2", "Week 4", "Week 6"]
        case .monthly: ["Month 1", "Month 2", "Month 3"]
        case .quarterly: ["Month 3", "Month 6", "Month 9"]
        }
    }
}

/// Everything the onboarding learns about a person.
nonisolated struct UserProfile: Codable, Equatable, Sendable {
    var name = ""
    var gender: Gender?
    var age: AgeRange?
    var concerns: Set<Concern> = []
    var zones: Set<ScalpZone> = []
    /// True when the person could not say where they notice thinning; every zone is tracked evenly.
    var zonesUnsure = false
    var duration: LossDuration?
    var familyHistory: FamilyHistory?
    var treatments: Set<Treatment> = []
    var goal: Goal?
    var cadence: ScanCadence? = .monthly
    var remindersEnabled = false
    var createdAt = Date.now
    // What the hair and the routine around it were like at the baseline.
    var hairType: HairType?
    var hairLength: HairLength?
    var shedding: Shedding?
    var scalpFeel: Set<ScalpFeel> = []
    var washRhythm: WashRhythm?
    var styling: Set<StylingHabit> = []
    var stress: StressLevel?
    var checkHabit: CheckHabit?
    var mindshare: Mindshare?
    var trackingSpan: TrackingSpan?
    /// True once the care items the answers call for were put into the routine. That
    /// happens once; after it the routine is the person's to change.
    var careAdded = false

    var firstName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var tracksWholeScalp: Bool {
        zonesUnsure || zones.isEmpty
    }

    /// The zones to highlight on the scalp map.
    var focusZones: Set<ScalpZone> {
        tracksWholeScalp ? Set(ScalpZone.allCases) : zones
    }

    var focusZonesSummary: String {
        if tracksWholeScalp { return "Full scalp" }
        let names = ScalpZone.allCases.filter { zones.contains($0) }.map(\.title)
        return ListFormatter.localizedString(byJoining: names)
    }

    /// The hair as it was at the baseline, in a word or two: "Short, wavy". Nil when
    /// neither was answered.
    var hairSummary: String? {
        switch (hairLength, hairType) {
        case (let length?, let type?): "\(length.title), \(type.title.lowercased())"
        case (let length?, nil): length.title
        case (nil, let type?): type.title
        case (nil, nil): nil
        }
    }

    var treatmentsSummary: String {
        let names = Treatment.allCases
            .filter { treatments.contains($0) && $0 != .nothing }
            .map(\.shortTitle)
        if names.isEmpty { return "No treatments yet" }
        return ListFormatter.localizedString(byJoining: names)
    }

    #if DEBUG
    /// A filled-in profile for previews and for jumping straight to late onboarding steps.
    static var sample: UserProfile {
        var profile = UserProfile()
        profile.name = "Alex"
        profile.gender = .woman
        profile.age = .from25to34
        profile.concerns = [.wideningPart, .shedding]
        profile.zones = [.midScalp, .crown]
        profile.duration = .sixToTwelveMonths
        profile.familyHistory = .mothersSide
        profile.treatments = [.minoxidil, .supplements]
        profile.goal = .treatmentWorking
        profile.cadence = .monthly
        profile.hairType = .wavy
        profile.hairLength = .medium
        profile.shedding = .moreThanBefore
        profile.scalpFeel = [.comfortable]
        profile.washRhythm = .everyFewDays
        profile.styling = [.heat]
        profile.stress = .moderate
        profile.checkHabit = .mirror
        profile.mindshare = .mostDays
        profile.trackingSpan = .sixMonths
        return profile
    }
    #endif
}

nonisolated extension UserProfile {
    /// Reads a saved profile, whichever version of the app saved it: an answer the saved
    /// profile doesn't hold is left unanswered, so adding a question never loses a profile.
    init(from decoder: any Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? name
        gender = try values.decodeIfPresent(Gender.self, forKey: .gender)
        age = try values.decodeIfPresent(AgeRange.self, forKey: .age)
        concerns = try values.decodeIfPresent(Set<Concern>.self, forKey: .concerns) ?? []
        zones = try values.decodeIfPresent(Set<ScalpZone>.self, forKey: .zones) ?? []
        zonesUnsure = try values.decodeIfPresent(Bool.self, forKey: .zonesUnsure) ?? false
        duration = try values.decodeIfPresent(LossDuration.self, forKey: .duration)
        familyHistory = try values.decodeIfPresent(FamilyHistory.self, forKey: .familyHistory)
        treatments = try values.decodeIfPresent(Set<Treatment>.self, forKey: .treatments) ?? []
        goal = try values.decodeIfPresent(Goal.self, forKey: .goal)
        cadence = try values.decodeIfPresent(ScanCadence.self, forKey: .cadence)
        remindersEnabled = try values.decodeIfPresent(Bool.self, forKey: .remindersEnabled) ?? false
        createdAt = try values.decodeIfPresent(Date.self, forKey: .createdAt) ?? createdAt
        hairType = try values.decodeIfPresent(HairType.self, forKey: .hairType)
        hairLength = try values.decodeIfPresent(HairLength.self, forKey: .hairLength)
        shedding = try values.decodeIfPresent(Shedding.self, forKey: .shedding)
        scalpFeel = try values.decodeIfPresent(Set<ScalpFeel>.self, forKey: .scalpFeel) ?? []
        washRhythm = try values.decodeIfPresent(WashRhythm.self, forKey: .washRhythm)
        styling = try values.decodeIfPresent(Set<StylingHabit>.self, forKey: .styling) ?? []
        stress = try values.decodeIfPresent(StressLevel.self, forKey: .stress)
        checkHabit = try values.decodeIfPresent(CheckHabit.self, forKey: .checkHabit)
        mindshare = try values.decodeIfPresent(Mindshare.self, forKey: .mindshare)
        trackingSpan = try values.decodeIfPresent(TrackingSpan.self, forKey: .trackingSpan)
        careAdded = try values.decodeIfPresent(Bool.self, forKey: .careAdded) ?? false
    }

    /// Puts the care items the answers call for into the routine, the first time only.
    /// Returns whether anything changed.
    @discardableResult
    mutating func addCareOnce() -> Bool {
        guard !careAdded else { return false }
        treatments.formUnion(CareGuide.carePlan(for: self))
        careAdded = true
        return true
    }
}

/// Persists the profile on device.
nonisolated enum ProfileStore {
    private static let key = "recrown.profile.v1"

    static func load(from defaults: UserDefaults = .standard) -> UserProfile? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(UserProfile.self, from: data)
    }

    /// The saved profile for the app to run on. A profile saved before the routine had
    /// care items gets them here, once, and is saved again.
    static func loadAddingCare(from defaults: UserDefaults = .standard) -> UserProfile? {
        guard var profile = load(from: defaults) else { return nil }
        if profile.addCareOnce() {
            save(profile, to: defaults)
        }
        return profile
    }

    static func save(_ profile: UserProfile, to defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(profile) else { return }
        defaults.set(data, forKey: key)
    }

    static func clear(from defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }
}
