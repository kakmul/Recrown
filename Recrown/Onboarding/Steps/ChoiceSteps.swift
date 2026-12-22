import SwiftUI

// MARK: - Generic choice screens

/// A question with exactly one answer. Picking only selects; Continue moves on.
struct SingleChoiceStep<Option: ChoiceOption>: View {
    let eyebrow: String
    let title: String
    var subtitle: String? = nil
    let options: [Option]
    @Binding var selection: Option?
    var badge: (Option) -> String? = { _ in nil }

    var body: some View {
        QuestionScaffold(eyebrow: eyebrow, title: title, subtitle: subtitle) {
            VStack(spacing: 10) {
                ForEach(options) { option in
                    OptionRow(
                        title: option.title,
                        subtitle: option.subtitle,
                        badge: badge(option),
                        isSelected: selection == option,
                        style: .single
                    ) {
                        selection = option
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// A question where several answers can apply.
struct MultiChoiceStep<Option: ChoiceOption>: View {
    let eyebrow: String
    let title: String
    var subtitle: String? = nil
    let options: [Option]
    let selection: Set<Option>
    let toggle: (Option) -> Void

    var body: some View {
        QuestionScaffold(eyebrow: eyebrow, title: title, subtitle: subtitle) {
            VStack(spacing: 10) {
                ForEach(options) { option in
                    OptionRow(
                        title: option.title,
                        subtitle: option.subtitle,
                        isSelected: selection.contains(option),
                        style: .multiple
                    ) {
                        toggle(option)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - Questions

struct GenderStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        let name = model.profile.firstName
        SingleChoiceStep(
            eyebrow: name.isEmpty ? "About you" : "Nice to meet you, \(name)",
            title: "Which best describes you?",
            subtitle: "Thinning tends to follow different patterns, so this helps us tailor your scalp map.",
            options: Gender.allCases,
            selection: $model.profile.gender
        )
    }
}

struct AgeStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "About you",
            title: "How old are you?",
            subtitle: "Hair changes with age. We use this to put your scans in context.",
            options: AgeRange.allCases,
            selection: $model.profile.age
        )
    }
}

struct ConcernsStep: View {
    let model: OnboardingModel

    var body: some View {
        MultiChoiceStep(
            eyebrow: "Your hair",
            title: "What have you been noticing?",
            subtitle: "Choose everything that applies.",
            options: Concern.ordered(for: model.profile.gender),
            selection: model.profile.concerns,
            toggle: { model.toggle($0) }
        )
    }
}

struct DurationStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your hair",
            title: "When did you first notice a change?",
            subtitle: "A rough guess is fine.",
            options: LossDuration.allCases,
            selection: $model.profile.duration
        )
    }
}

struct FamilyHistoryStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your background",
            title: "Does hair loss run in your family?",
            subtitle: "Genetics are the most common cause, from either side of the family.",
            options: FamilyHistory.allCases,
            selection: $model.profile.familyHistory
        )
    }
}

struct TreatmentsStep: View {
    let model: OnboardingModel

    var body: some View {
        MultiChoiceStep(
            eyebrow: "Your routine",
            title: "Are you using anything for your hair?",
            subtitle: "Choose everything that applies. Your scans will show how your scalp responds over time.",
            options: Treatment.allCases,
            selection: model.profile.treatments,
            toggle: { model.toggle($0) }
        )
    }
}

struct GoalStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your goal",
            title: "What matters most right now?",
            options: Goal.allCases,
            selection: $model.profile.goal
        )
    }
}

// MARK: - Questions about the hair and the routine around it

struct HairTypeStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your hair",
            title: "How would you describe your hair?",
            subtitle: "Texture changes how much scalp shows through in a photo.",
            options: HairType.allCases,
            selection: $model.profile.hairType
        )
    }
}

struct HairLengthStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your hair",
            title: "How long is it right now?",
            subtitle: "Length changes what a photo can show, so it’s noted with your baseline.",
            options: HairLength.allCases,
            selection: $model.profile.hairLength
        )
    }
}

struct StressStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your background",
            title: "How have your stress levels been lately?",
            subtitle: "A demanding stretch can show up in hair a few months later, so it’s noted with your baseline.",
            options: StressLevel.allCases,
            selection: $model.profile.stress
        )
    }
}

struct WashRhythmStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your routine",
            title: "How often do you wash your hair?",
            subtitle: "Clean and day-old hair photograph differently, so scans compare best at the same point in your routine.",
            options: WashRhythm.allCases,
            selection: $model.profile.washRhythm
        )
    }
}

struct StylingStep: View {
    let model: OnboardingModel

    var body: some View {
        MultiChoiceStep(
            eyebrow: "Your routine",
            title: "Is any of this part of your routine?",
            subtitle: "Choose everything that applies. They can change how hair looks from one scan to the next.",
            options: StylingHabit.allCases,
            selection: model.profile.styling,
            toggle: { model.toggle($0) }
        )
    }
}

struct ScalpFeelStep: View {
    let model: OnboardingModel

    var body: some View {
        MultiChoiceStep(
            eyebrow: "Your scalp",
            title: "How does your scalp feel most days?",
            subtitle: "Choose everything that applies.",
            options: ScalpFeel.allCases,
            selection: model.profile.scalpFeel,
            toggle: { model.toggle($0) }
        )
    }
}

struct SheddingStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your hair",
            title: "How much hair do you see falling out?",
            subtitle: "Think of your pillow, your brush and the shower drain.",
            options: Shedding.allCases,
            selection: $model.profile.shedding
        )
    }
}

struct CheckHabitStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your habits",
            title: "How do you keep an eye on your hair today?",
            options: CheckHabit.allCases,
            selection: $model.profile.checkHabit
        )
    }
}

struct MindshareStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your habits",
            title: "How often is your hair on your mind?",
            subtitle: "There’s no right answer.",
            options: Mindshare.allCases,
            selection: $model.profile.mindshare
        )
    }
}

struct TrackingSpanStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your goal",
            title: "How long do you want to track for?",
            subtitle: "Hair changes slowly, so tracking pays off over months, not days.",
            options: TrackingSpan.allCases,
            selection: $model.profile.trackingSpan
        )
    }
}

struct CadenceStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        SingleChoiceStep(
            eyebrow: "Your rhythm",
            title: "How often do you want to scan?",
            subtitle: "Hair grows about half an inch a month, so real change takes weeks to show.",
            options: ScanCadence.allCases,
            selection: $model.profile.cadence,
            badge: { $0 == .monthly ? "Recommended" : nil }
        )
    }
}

#if DEBUG
#Preview("Concerns") {
    ConcernsStep(model: OnboardingModel(step: .concerns, profile: .sample))
        .background(Theme.bg)
}
#endif
