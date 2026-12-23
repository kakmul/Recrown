import Foundation

/// How a treatment is come by.
nonisolated enum CareAccess: Equatable, Sendable {
    case overTheCounter, prescription, device, clinic

    var title: String {
        switch self {
        case .overTheCounter: "No prescription"
        case .prescription: "Prescription"
        case .device: "Device"
        case .clinic: "In clinic"
        }
    }
}

/// Where a piece of the guide comes from, for the link under it. Every sentence in the guide
/// that says what a label or the American Academy of Dermatology (AAD) says was read on one
/// of these pages in December 2026.
nonisolated struct CareSource: Equatable, Sendable {
    let title: String
    let url: URL

    private init(_ title: String, _ address: String) {
        self.title = title
        url = URL(string: address)!
    }

    static let mensMinoxidilLabel = CareSource(
        "Men’s minoxidil 5% foam label (DailyMed)",
        "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=1b5e2860-6855-4a65-8bbc-e064172a1adf"
    )
    static let womensMinoxidilLabel = CareSource(
        "Women’s minoxidil 5% foam label (DailyMed)",
        "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=4d328537-b7f5-43cc-9837-c5a0c6c390f8"
    )
    static let finasterideLabel = CareSource(
        "Finasteride 1 mg label (DailyMed)",
        "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=6f904709-65aa-44ce-b144-b4c8a0416e36"
    )
    static let ketoconazoleLabel = CareSource(
        "Ketoconazole 1% shampoo label (DailyMed)",
        "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=f9d06476-1c56-476d-bcf5-fb37b7baf46a"
    )
    static let aadTreatment = CareSource(
        "AAD: Hair loss, diagnosis and treatment",
        "https://www.aad.org/public/diseases/hair-loss/treatment/diagnosis-treat"
    )
    static let aadHairCare = CareSource(
        "AAD: Tips for healthy hair",
        "https://www.aad.org/public/everyday-care/hair-scalp-care/hair/healthy-hair-tips"
    )
    static let aadTips = CareSource(
        "AAD: Hair loss, tips for managing",
        "https://www.aad.org/public/diseases/hair-loss/treatment/tips"
    )
    static let aadBlackHair = CareSource(
        "AAD: Black hair, tips for everyday care",
        "https://www.aad.org/public/everyday-care/hair-scalp-care/hair/care-african-american"
    )
    static let aadShedding = CareSource(
        "AAD: Hair loss or hair shedding?",
        "https://www.aad.org/public/diseases/hair-loss/insider/shedding"
    )
}

/// General information about one treatment: what its label and dermatology guidance say
/// about using it. Nothing in it is worked out from the scans, and it is not a prescription.
nonisolated struct CareNote: Identifiable, Equatable, Sendable {
    let treatment: Treatment
    let access: CareAccess
    /// What it comes down to, for the row in the list.
    let brief: String
    let summary: String
    let usage: [String]
    /// How it fits around washing. Nil when there is nothing to time.
    let washing: String?
    let expect: String?
    let cautions: [String]
    let sources: [CareSource]

    var id: Treatment { treatment }
}

/// How often to wash and how to go easy on the hair, picked by the person's answers.
nonisolated struct WashAdvice: Equatable, Sendable {
    /// The headline: "As often as it gets oily".
    let rhythm: String
    let why: String
    /// How washing fits around the treatments in the routine.
    let withRoutine: [String]
    let washing: [String]
    /// What else to know day to day.
    let care: [String]
    let sources: [CareSource]
}

/// A treatment to look into, with the reason it is listed for this person.
nonisolated struct CareSuggestion: Identifiable, Equatable, Sendable {
    let treatment: Treatment
    let reason: String

    var id: Treatment { treatment }
}

nonisolated enum CareGuide {
    static let disclaimer = "General information from product labels and the American Academy of Dermatology (AAD), not medical advice. It isn’t based on your scans. Talk to a doctor or pharmacist before you start, change or stop a treatment."

    // MARK: - Treatments

    static func note(for treatment: Treatment, gender: Gender?) -> CareNote? {
        switch treatment {
        case .minoxidil:
            return minoxidil(gender: gender)
        case .finasteride:
            return CareNote(
                treatment: treatment,
                access: .prescription,
                brief: "A daily tablet, as prescribed",
                summary: "A prescription tablet. Finasteride 1 mg is approved for male pattern hair loss, in men only.",
                usage: [
                    "Take it the way your doctor prescribes it. The label describes one tablet a day.",
                    "Dutasteride is a related prescription medicine: follow your doctor’s directions for it.",
                ],
                washing: nil,
                expect: "The label says it generally takes three months or more of daily use to see a benefit, and that the effect reverses within 12 months of stopping.",
                cautions: [
                    "For men only: the label says it is not for women.",
                    "Women who are or may be pregnant should not handle crushed or broken tablets.",
                    "The label lists lower sex drive, erection and ejaculation problems, breast tenderness or enlargement, and depression, including thoughts of suicide, among the side effects. Tell your doctor about any change.",
                    "It lowers PSA, a blood test for the prostate. Tell any doctor who orders that test that you take it.",
                ],
                sources: [.finasterideLabel]
            )
        case .spironolactone:
            return CareNote(
                treatment: treatment,
                access: .prescription,
                brief: "A tablet, as prescribed",
                summary: "A prescription tablet that dermatologists use for women who have female pattern hair loss.",
                usage: [
                    "Take it the way your doctor prescribes it.",
                ],
                washing: nil,
                expect: nil,
                cautions: [
                    "The AAD says it is essential not to become pregnant while taking it: it can cause birth defects.",
                    "A doctor decides whether it suits you and how much to take.",
                ],
                sources: [.aadTreatment]
            )
        case .supplements:
            return CareNote(
                treatment: treatment,
                access: .overTheCounter,
                brief: "Only when a blood test shows you’re low",
                summary: "Biotin, iron, zinc, vitamin D and similar.",
                usage: [
                    "The AAD says to take biotin, iron or zinc only when a blood test shows that you are low in it.",
                    "Ask your doctor for the test before you start one.",
                ],
                washing: nil,
                expect: nil,
                cautions: [
                    "The AAD says that when your levels are normal, taking a supplement can be harmful.",
                    "Tell your doctor which supplements you take.",
                ],
                sources: [.aadTreatment]
            )
        case .medicatedShampoo:
            return CareNote(
                treatment: treatment,
                access: .overTheCounter,
                brief: "On wash days, as its label says",
                summary: "An anti-dandruff shampoo such as ketoconazole. It is labeled for the flaking, scaling and itching of dandruff, not for hair loss. The 1% strength is sold without a prescription; 2% needs one.",
                usage: [
                    "The 1% ketoconazole label says to use it every 3 to 4 days for up to 8 weeks, then only as needed to control dandruff.",
                    "Wet your hair, lather, rinse well, and repeat.",
                    "If yours is a different shampoo or a doctor prescribed it, go by its label or your doctor.",
                ],
                washing: "On the days you use it, it takes the place of your usual shampoo.",
                expect: nil,
                cautions: [
                    "Not on a scalp that is broken or inflamed.",
                    "Stop and ask a doctor if it gets worse or hasn’t improved in 2 to 4 weeks.",
                    "If you are pregnant or breastfeeding, ask a doctor before you use it.",
                ],
                sources: [.ketoconazoleLabel]
            )
        case .microneedling:
            return CareNote(
                treatment: treatment,
                access: .device,
                brief: "Check with a dermatologist first",
                summary: "A roller or pen with fine needles for the scalp.",
                usage: [
                    "The AAD says it is best to check with your dermatologist before you use a device at home. Ask how often and how to use yours.",
                    "Log each session here so it shows next to your scans.",
                ],
                washing: nil,
                expect: "The AAD says a few studies have shown that it can help stimulate hair growth.",
                cautions: [
                    "Not on a sore, broken or infected scalp.",
                ],
                sources: [.aadTreatment]
            )
        case .lightTherapy:
            return CareNote(
                treatment: treatment,
                access: .device,
                brief: "On your device’s schedule",
                summary: "A laser cap or comb for home use, also called low-level light therapy.",
                usage: [
                    "Follow the schedule in your device’s instructions: it differs from one device to the next.",
                    "Log each session here so it shows next to your scans.",
                ],
                washing: nil,
                expect: "The AAD says that not everyone who used a laser saw regrowth.",
                cautions: [
                    "Ask a dermatologist whether it is worth trying for your kind of hair loss.",
                ],
                sources: [.aadTreatment]
            )
        case .inClinic:
            return CareNote(
                treatment: treatment,
                access: .clinic,
                brief: "On your clinic’s schedule",
                summary: "Treatments such as PRP injections, given at a dermatologist’s office.",
                usage: [
                    "Your clinic sets how often you come in.",
                    "Log each visit here so it shows next to your scans.",
                ],
                washing: "Ask the clinic when you can wash your hair again after a visit.",
                expect: nil,
                cautions: [
                    "Tell the clinic which medicines you take.",
                ],
                sources: [.aadTreatment]
            )
        case .transplant:
            return CareNote(
                treatment: treatment,
                access: .clinic,
                brief: "As your surgeon says",
                summary: "Surgery that moves hair from one part of the scalp to another.",
                usage: [
                    "Your surgeon’s aftercare instructions come first, before anything in this guide.",
                ],
                washing: "Your surgeon says when and how you may wash after the procedure.",
                expect: nil,
                cautions: [
                    "Ask your surgeon before you put anything on your scalp while it heals.",
                ],
                sources: [.aadTreatment]
            )
        case .nothing, .wash, .looseStyle, .noHeat:
            // The care items are explained on the washing and care page.
            return nil
        }
    }

    /// Minoxidil's label differs between the men's and the women's product: how often, how
    /// long until results, when to stop, and whom it is not for.
    private static func minoxidil(gender: Gender?) -> CareNote {
        let dose: String
        let brief: String
        let expect: String
        var cautions = ["Not for anyone under 18."]
        let noRegrowth: String
        let sources: [CareSource]
        switch gender {
        case .man:
            dose = "The men’s 5% foam label says half a capful on the scalp, in the area of hair loss, twice a day."
            brief = "Twice a day, on a dry scalp"
            expect = "The label says results may show at 2 months and that some men need at least 4, and its leaflet says hair loss may go up for the first 2 weeks. The AAD says it usually takes about 6 to 12 months to see results."
            cautions.append("The men’s label is for the top of the scalp. It says not to use it for hair loss at the front.")
            noRegrowth = "4 months"
            sources = [.mensMinoxidilLabel, .aadTreatment]
        case .woman:
            dose = "The women’s 5% foam label says half a capful on the scalp, in the area of hair loss, once a day."
            brief = "Once a day, on a dry scalp"
            expect = "The label says results may show at 3 months and that it can take at least 6. The AAD says it usually takes about 6 to 12 months to see results."
            cautions.append("The label says it may be harmful when you are pregnant or breastfeeding, and that it is not for hair loss that comes with childbirth.")
            noRegrowth = "6 months"
            sources = [.womensMinoxidilLabel, .aadTreatment]
        default:
            dose = "The 5% foam label says half a capful on the scalp, in the area of hair loss: twice a day for the men’s product, once a day for the women’s."
            brief = "Every day, on a dry scalp"
            expect = "The labels say results may show at 2 months on the men’s product and 3 on the women’s, and that it can take at least 4 to 6. The AAD says it usually takes about 6 to 12 months to see results."
            cautions.append("The women’s label says it may be harmful when you are pregnant or breastfeeding. The men’s label says not to use it for hair loss at the front.")
            noRegrowth = "4 months (6 on the women’s foam)"
            sources = [.mensMinoxidilLabel, .womensMinoxidilLabel, .aadTreatment]
        }
        cautions += [
            "Not for sudden or patchy hair loss, when hair loss doesn’t run in your family, or when you don’t know the reason for it. See a doctor instead.",
            "Not on a scalp that is red, inflamed, infected, irritated or painful.",
            "Ask a doctor first if you have heart disease.",
            "Stop and ask a doctor for chest pain, a fast heartbeat, faintness or dizziness, sudden unexplained weight gain, swollen hands or feet, a red or irritated scalp, or unwanted facial hair.",
            "Stop and ask a doctor if you see no regrowth after \(noRegrowth).",
        ]
        return CareNote(
            treatment: .minoxidil,
            access: .overTheCounter,
            brief: brief,
            summary: "A foam or liquid for the scalp, sold without a prescription. Minoxidil tablets are prescription only: take those as your doctor says.",
            usage: [
                dose,
                "Keep using it every day. The label says that once you stop, hair loss begins again.",
            ],
            washing: "If you wash first, towel-dry your hair so your scalp is dry before you put it on. Then leave it on for about 4 hours before you wash again.",
            expect: expect,
            cautions: cautions,
            sources: sources
        )
    }

    // MARK: - Care in the routine

    /// The care items a person's answers call for: washing for everyone, and a looser
    /// style or a day without heat for those who said they wear tight styles or use heat.
    static func carePlan(for profile: UserProfile) -> Set<Treatment> {
        var plan: Set<Treatment> = [.wash]
        if profile.styling.contains(.tightStyles) {
            plan.insert(.looseStyle)
        }
        if profile.styling.contains(.heat) {
            plan.insert(.noHeat)
        }
        return plan
    }

    // MARK: - Where to start

    /// The kinds of loss that pattern hair loss treatments are meant for.
    private static let patternConcerns: Set<Concern> = [.recedingHairline, .crownThinning, .wideningPart, .overallThinning]

    /// Treatments to look into that aren't in the routine yet. The ones for pattern hair
    /// loss are listed only for someone who has noticed that kind of thinning, and the
    /// prescription tablets only for the group they are used in.
    static func suggestions(for profile: UserProfile) -> [CareSuggestion] {
        var list: [CareSuggestion] = []
        func add(_ treatment: Treatment, _ reason: String) {
            guard !profile.treatments.contains(treatment) else { return }
            list.append(CareSuggestion(treatment: treatment, reason: reason))
        }

        let pattern = profile.concerns.intersection(patternConcerns)
        if !pattern.isEmpty {
            switch profile.gender {
            case .man:
                add(.minoxidil, pattern == [.recedingHairline]
                    ? "The most commonly used treatment for male pattern hair loss. Its label covers the top of the scalp, not the hairline."
                    : "The most commonly used treatment for male pattern hair loss. No prescription needed.")
                add(.finasteride, "A prescription tablet for men. A doctor decides whether it suits you.")
            case .woman:
                add(.minoxidil, "The most recommended treatment for female pattern hair loss. No prescription needed.")
                add(.spironolactone, "A prescription tablet dermatologists use for female pattern hair loss. Not during pregnancy.")
            default:
                add(.minoxidil, "The most used treatment for pattern hair loss. No prescription needed.")
            }
        }
        if !profile.scalpFeel.isDisjoint(with: [.flaky, .itchy]) {
            add(.medicatedShampoo, "You said your scalp is flaky or itchy. An anti-dandruff shampoo is labeled for that.")
        }
        return list
    }

    /// Why this person should be seen before trying anything, from what they answered.
    /// Nil when nothing they said points that way. The signs are the ones the minoxidil
    /// label names as reasons not to use it.
    static func doctorFirst(for profile: UserProfile) -> String? {
        var signs: [String] = []
        if profile.concerns.contains(.patches) {
            signs.append("patchy spots")
        }
        if profile.scalpFeel.contains(.tender) {
            signs.append("a tender or sore scalp")
        }
        if profile.duration == .underSixMonths, shedsMore(profile) {
            signs.append("shedding that came on in the last few months")
        }
        if profile.familyHistory == .noHistory, !profile.concerns.subtracting([.monitoring]).isEmpty {
            signs.append("no hair loss in your family")
        }
        guard !signs.isEmpty else { return nil }
        return "You mentioned \(ListFormatter.localizedString(byJoining: signs)). The minoxidil label says it isn’t for sudden or patchy loss, a painful scalp or hair loss that doesn’t run in the family, and to see a doctor instead. A dermatologist can find the cause, and the cause decides what helps."
    }

    private static func shedsMore(_ profile: UserProfile) -> Bool {
        profile.concerns.contains(.shedding) || profile.shedding == .moreThanBefore || profile.shedding == .clumps
    }

    // MARK: - Washing

    static func washing(for profile: UserProfile) -> WashAdvice {
        var sources: [CareSource] = [.aadHairCare]
        let rhythm: String
        var why: String
        let conditioner: String
        switch profile.hairType {
        case .curly, .coily:
            rhythm = "When it needs it, at least every 2 to 3 weeks"
            why = "You said your hair is \(profile.hairType == .coily ? "coily" : "curly"). For hair that is dry, textured, curly or thick, the AAD says to shampoo when needed, at least once every 2 to 3 weeks."
            if profile.hairType == .coily {
                why += " Its advice for Black hair is once a week or every other week."
                sources.append(.aadBlackHair)
            }
            conditioner = "Use conditioner along the whole length of your hair."
        case .straight where profile.scalpFeel.contains(.oily):
            rhythm = "Every day, if it gets oily that fast"
            why = "You said your hair is straight and your scalp gets oily. The AAD says to wash based on how often your hair gets dirty or oily, and that with straight hair and an oily scalp you may want to shampoo every day."
            conditioner = "Put conditioner on the ends of your hair."
        default:
            rhythm = "As often as it gets oily"
            why = "There is no set number. The AAD says to wash your hair based on how often it gets dirty or oily."
            conditioner = profile.hairType == .straight
                ? "Put conditioner on the ends of your hair."
                : "Put conditioner on the ends if your hair is fine or straight, and along the whole length if it is dry or curly."
        }

        var withRoutine: [String] = []
        if profile.treatments.contains(.minoxidil) {
            withRoutine.append("Minoxidil: if you wash first, towel-dry so your scalp is dry before you put it on. Then leave it on for about 4 hours before you wash again.")
        }
        if profile.treatments.contains(.medicatedShampoo) {
            withRoutine.append("Medicated shampoo: on the days its label says to use it, it takes the place of your usual shampoo.")
        }
        if profile.treatments.contains(.inClinic) {
            withRoutine.append("In-clinic treatments: ask the clinic when you can wash again after a visit.")
        }
        if profile.treatments.contains(.transplant) {
            withRoutine.append("Hair transplant: your surgeon says when and how you may wash while it heals.")
        }

        var washing = [
            "Put the shampoo on your scalp, not along the whole length of your hair.",
            conditioner,
        ]
        if !profile.scalpFeel.isDisjoint(with: [.flaky, .itchy]), !profile.treatments.contains(.medicatedShampoo) {
            washing.append("For flakes or itch, an anti-dandruff shampoo is labeled for that. See a doctor if it hasn’t eased in 2 to 4 weeks.")
        }

        var care = [
            "Wrap wet hair in a towel instead of rubbing it dry. The AAD says rough rubbing can cause damage.",
        ]
        if profile.styling.contains(.tightStyles) {
            care.append("You wear tight styles. The AAD says to stop wearing hair tightly pulled back in a bun, ponytail, pigtails, cornrows or braids: in time, anything that pulls on your hair can cause permanent hair loss.")
        }
        if profile.styling.contains(.heat) {
            care.append("You use heat. The AAD says to let your hair dry naturally when you can, to use the lowest heat setting on your blow-dryer, and to limit curling irons, flat irons and hot combs.")
        }
        if profile.styling.contains(.coloring) {
            care.append("You color or bleach. The AAD says to stop coloring, perming, straightening and relaxing at home, and to find a salon that specializes in it if you want it done.")
        }
        if !profile.styling.isDisjoint(with: [.tightStyles, .heat, .coloring]) {
            sources.append(.aadTips)
        }
        if shedsMore(profile) {
            care.append("You said you shed more than you used to. The AAD says shedding more a few months after a stressful event is normal and temporary, and that hair tends to regain its fullness within six to nine months.")
            sources.append(.aadShedding)
        }

        return WashAdvice(rhythm: rhythm, why: why, withRoutine: withRoutine, washing: washing, care: care, sources: sources)
    }
}

/// When the person washes: every so many days, counted from the last wash that was ticked
/// off, or from the day the plan was made while none was. The AAD gives no number, only to
/// go by how oily the hair gets, so the rhythm is the person's own answer, and every day for
/// straight hair on an oily scalp.
nonisolated struct WashPlan: Equatable, Sendable {
    /// Days from one wash to the next: 1 is every day.
    let interval: Int
    /// The day the turns are counted from until a wash is ticked off.
    let start: Date

    init(profile: UserProfile) {
        if profile.hairType == .straight, profile.scalpFeel.contains(.oily) {
            interval = 1
        } else {
            switch profile.washRhythm {
            case .daily: interval = 1
            case .everyFewDays, nil: interval = 3
            case .weekly: interval = 7
            case .lessOften: interval = 14
            }
        }
        start = profile.createdAt
    }

    var title: String {
        switch interval {
        case 1: "Every day"
        case 3: "Every 2 to 3 days"
        case 7: "About once a week"
        default: "At least every 2 weeks"
        }
    }

    /// How many days a day lies after the last wash before it, or after the start while
    /// no wash was ticked off before it. Nil for a day before the start.
    private func daysIn(on day: Date, log: RoutineLog, calendar: Calendar) -> Int? {
        let day = calendar.startOfDay(for: day)
        let from = log.lastDay(of: .wash, before: day, calendar: calendar) ?? calendar.startOfDay(for: start)
        guard let days = calendar.dateComponents([.day], from: from, to: day).day, days >= 0 else { return nil }
        return days
    }

    /// Whether it is washing's turn on a day: every `interval` days from the last wash, or
    /// from the start. A turn that is missed is not carried to the next day: the one
    /// after it comes `interval` days later.
    func isDue(on day: Date, log: RoutineLog, calendar: Calendar = .current) -> Bool {
        guard interval > 1 else { return true }
        guard let days = daysIn(on: day, log: log, calendar: calendar) else { return false }
        return days % interval == 0
    }

    /// The line under "Wash hair" on a day: the rhythm, and where that day stands in it.
    func detail(on day: Date, log: RoutineLog, calendar: Calendar = .current) -> String {
        guard interval > 1, !log.done(on: day, calendar: calendar).contains(.wash),
              let days = daysIn(on: day, log: log, calendar: calendar) else { return title }
        let left = (interval - days % interval) % interval
        if left == 0 {
            return "\(title) · due"
        }
        return "\(title) · next in \(left == 1 ? "1 day" : "\(left) days")"
    }
}
