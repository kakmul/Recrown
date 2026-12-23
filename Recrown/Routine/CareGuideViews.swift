import SwiftUI

/// The care guide on the Routine tab: how washing and each treatment in the routine are
/// usually handled, and where people usually start when they use nothing yet. It is general
/// information picked by the person's answers; nothing in it is worked out from the scans.
struct CareGuideSection: View {
    let profile: UserProfile
    var onUpdateProfile: (UserProfile) -> Void

    @State private var opened: CareNote?
    @State private var showsWashing = false

    var body: some View {
        let notes = profile.activeTreatments.compactMap { CareGuide.note(for: $0, gender: profile.gender) }
        let suggestions = CareGuide.suggestions(for: profile)
        let washing = CareGuide.washing(for: profile)

        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "Care guide", icon: "book.closed")
                VStack(spacing: 0) {
                    GuideRow(symbol: "shower", title: "Washing and care", detail: washing.rhythm) {
                        showsWashing = true
                    }
                    ForEach(notes) { note in
                        RowDivider(inset: 62)
                        GuideRow(symbol: note.treatment.symbol, title: note.treatment.shortTitle, detail: note.brief) {
                            opened = note
                        }
                    }
                }
                .card(padding: 0)
            }

            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: notes.isEmpty ? "Where to start" : "Other options", icon: "lightbulb")
                    if let reason = CareGuide.doctorFirst(for: profile) {
                        DoctorFirstCard(reason: reason)
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, suggestion in
                            if index > 0 {
                                RowDivider(inset: 62)
                            }
                            GuideRow(
                                symbol: suggestion.treatment.symbol,
                                title: suggestion.treatment.shortTitle,
                                detail: suggestion.reason
                            ) {
                                opened = CareGuide.note(for: suggestion.treatment, gender: profile.gender)
                            }
                        }
                    }
                    .card(padding: 0)
                }
            }

            Text(CareGuide.disclaimer)
                .font(.caption)
                .foregroundStyle(Theme.inkTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .sheet(item: $opened) { note in
            CareNoteSheet(note: note, isInRoutine: profile.treatments.contains(note.treatment)) {
                var changed = profile
                changed.treatments.remove(.nothing)
                changed.treatments.insert(note.treatment)
                onUpdateProfile(changed)
            }
        }
        .sheet(isPresented: $showsWashing) {
            WashingSheet(advice: washing)
        }
    }
}

/// One line of the guide: a symbol, a name, what it comes down to, and a way in.
private struct GuideRow: View {
    let symbol: String
    let title: String
    let detail: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                SymbolBadge(symbol: symbol)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(.body, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.inkTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Stands over the options when something the person answered is a reason to be seen
/// before trying anything.
private struct DoctorFirstCard: View {
    let reason: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            SymbolBadge(symbol: "stethoscope", color: Theme.gold, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text("See a dermatologist first")
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(reason)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(Theme.gold.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .strokeBorder(Theme.gold.opacity(0.3), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Sheets

/// The frame of a guide sheet: a title, Done, and the page color.
private struct GuideSheet<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .tint(Theme.brand)
    }
}

/// What a treatment's label and dermatology guidance say about using it.
private struct CareNoteSheet: View {
    let note: CareNote
    let isInRoutine: Bool
    var onAdd: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GuideSheet(title: note.treatment.shortTitle) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    SymbolBadge(symbol: note.treatment.symbol, size: 48)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(note.treatment.title)
                            .font(.serif(.title2))
                            .foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Tag(text: note.access.title, color: note.access == .prescription ? Theme.gold : Theme.brand)
                    }
                }
                Text(note.summary)
                    .font(.callout)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            GuideBlock(title: "How it’s usually used", icon: "clock", lines: note.usage)
            if let washing = note.washing {
                GuideBlock(title: "Around washing", icon: "shower", lines: [washing])
            }
            if let expect = note.expect {
                GuideBlock(title: "What to expect", icon: "hourglass", lines: [expect])
            }
            GuideBlock(title: "Check first", icon: "exclamationmark.triangle", lines: note.cautions)

            GuideFooter(sources: note.sources)

            if !isInRoutine {
                VStack(spacing: 8) {
                    Button("Add to my routine") {
                        onAdd()
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    if note.access == .prescription {
                        Text("Add it once a doctor has prescribed it for you.")
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}

/// How often to wash, how that fits around the routine, and how to go easy on the hair.
private struct WashingSheet: View {
    let advice: WashAdvice

    var body: some View {
        GuideSheet(title: "Washing and care") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    SymbolBadge(symbol: "shower", size: 48)
                    Text(advice.rhythm)
                        .font(.serif(.title2))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(advice.why)
                    .font(.callout)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !advice.withRoutine.isEmpty {
                GuideBlock(title: "With your routine", icon: "checklist", lines: advice.withRoutine)
            }
            GuideBlock(title: "When you wash", icon: "drop", lines: advice.washing)
            if !advice.care.isEmpty {
                GuideBlock(title: "Day to day", icon: "leaf", lines: advice.care)
            }

            GuideFooter(sources: advice.sources)
        }
    }
}

/// A titled card of short lines, each with a dot in front.
private struct GuideBlock: View {
    let title: String
    let icon: String
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: title, icon: icon)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(lines, id: \.self) { line in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Circle()
                            .fill(Theme.brand)
                            .frame(width: 5, height: 5)
                            .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 4 }
                            .accessibilityHidden(true)
                        Text(line)
                            .font(.subheadline)
                            .foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(padding: 16)
        }
    }
}

/// Where the information comes from, and what it is not.
private struct GuideFooter: View {
    let sources: [CareSource]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(sources.count == 1 ? "Source" : "Sources")
                .font(.system(.footnote, weight: .semibold))
                .foregroundStyle(Theme.inkSecondary)
            ForEach(sources, id: \.url) { source in
                Link(destination: source.url) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(source.title)
                            .multilineTextAlignment(.leading)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .bold))
                            .accessibilityHidden(true)
                    }
                    .font(.system(.footnote, weight: .semibold))
                    .foregroundStyle(Theme.brand)
                    .frame(minHeight: 30)
                }
            }
            Text(CareGuide.disclaimer)
                .font(.caption)
                .foregroundStyle(Theme.inkTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#if DEBUG
#Preview {
    ScrollView {
        CareGuideSection(profile: .sample, onUpdateProfile: { _ in })
            .padding(Theme.screenPadding)
    }
    .background(Theme.bg)
}
#endif
