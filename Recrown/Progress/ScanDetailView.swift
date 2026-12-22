import SwiftUI

/// One scan, opened from the list: its photos as they were taken, its 3D model and what
/// the scan holds.
struct ScanDetailView: View {
    let scan: Scan
    let profile: UserProfile
    /// Called with the baseline and this scan when the person asks to compare them.
    var onCompare: (Scan, Scan) -> Void

    @Environment(MainModel.self) private var main
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsDelete = false

    private var isBaseline: Bool {
        scan.id == main.baseline?.id
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        Text(scan.date.formatted(date: .complete, time: .omitted))
                            .font(.serif(.title2))
                            .foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("Taken at \(scan.date.formatted(date: .omitted, time: .shortened))")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSecondary)
                        .padding(.top, 4)

                    photos
                        .padding(.top, 20)

                    if !isBaseline, let baseline = main.baseline {
                        Button {
                            onCompare(baseline, scan)
                        } label: {
                            Label("Compare with baseline", systemImage: "rectangle.split.2x1")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 20)
                    }

                    ScanModelCard(scan: scan, store: main.store)
                        .padding(.top, 20)

                    facts
                        .padding(.top, 12)

                    if !isBaseline {
                        Button("Delete this scan", role: .destructive) {
                            confirmsDelete = true
                        }
                        .font(.system(.subheadline, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.top, 16)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(main.title(of: scan))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .confirmationDialog(
                "Delete this scan?",
                isPresented: $confirmsDelete,
                titleVisibility: .visible
            ) {
                Button("Delete scan", role: .destructive) {
                    main.delete(scan)
                    dismiss()
                }
            } message: {
                Text("Its photos and its 3D model are removed from this iPhone. This can’t be undone.")
            }
        }
        .tint(Theme.brand)
    }

    /// The photos in a row that scrolls sideways, running out to the screen's edges.
    private var photos: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(scan.photos, id: \.angle) { photo in
                    VStack(alignment: .leading, spacing: 8) {
                        ScanPhotoView(scan: scan, angle: photo.angle, store: main.store, maxPixel: 900, cornerRadius: 16)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(photo.angle.title)
                                .font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            if let issue = photo.quality?.issue {
                                Text(issue.title)
                                    .font(.footnote)
                                    .foregroundStyle(Theme.gold)
                            } else {
                                Text(photo.angle.shows)
                                    .font(.footnote)
                                    .foregroundStyle(Theme.inkSecondary)
                            }
                        }
                    }
                    .frame(width: 210)
                    .accessibilityElement(children: .combine)
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, Theme.screenPadding)
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Theme.screenPadding)
    }

    private var facts: some View {
        let flagged = scan.flagged
        let check = flagged.isEmpty
            ? "All \(scan.photos.count) clear"
            : ListFormatter.localizedString(byJoining: flagged.map { "\($0.angle.title): \($0.quality?.issue?.title.lowercased() ?? "")" })
        return VStack(spacing: 0) {
            fact("calendar", "Captured", scan.date.formatted(date: .abbreviated, time: .shortened))
            RowDivider(inset: 50)
            fact("checkmark.seal", "Photo check", check)
            RowDivider(inset: 50)
            fact("scope", "Focus zones", profile.focusZonesSummary)
            if !isBaseline, let baseline = main.baseline {
                let days = Calendar.current.dateComponents([.day], from: baseline.date, to: scan.date).day ?? 0
                RowDivider(inset: 50)
                fact("flag.checkered", "After baseline", days == 1 ? "1 day" : "\(days) days")
            }
        }
        .card(padding: 0)
    }

    private func fact(_ symbol: String, _ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.brand)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
            Spacer(minLength: 12)
            Text(value)
                .font(.system(.subheadline, weight: .medium))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
    }
}
