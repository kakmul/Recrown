import StoreKit
import SwiftUI

/// Asks for a rating, once, on the way from the scan's summary to the offer, and shows
/// what people have said about Recrown.
///
/// Everything on it has to be true. The reviews are real ones (see `Testimonial`), and the
/// page makes no claim about how many people use Recrown or how they rate it.
struct RatingView: View {
    var reviews = Testimonial.shown
    var onContinue: () -> Void

    @Environment(\.requestReview) private var requestReview
    @State private var appeared = false

    var body: some View {
        ZStack {
            ImmersiveBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    heading
                    starsCard
                        .padding(.top, 24)
                        .reveal(appeared, delay: 0.08)
                    if !reviews.isEmpty {
                        Text("What people say")
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(Theme.inkSecondary)
                            .padding(.top, 26)
                            .reveal(appeared, delay: 0.16)
                            .accessibilityAddTraits(.isHeader)
                        // As many reviews as there are: the page scrolls under the button.
                        LazyVStack(spacing: 12) {
                            ForEach(Array(reviews.enumerated()), id: \.element.id) { index, review in
                                // Only the first few come in one after the other: the rest
                                // are below the screen's edge and wait for the scroll.
                                ReviewCard(review: review)
                                    .reveal(appeared, delay: 0.2 + Double(min(index, 4)) * 0.06)
                            }
                        }
                        .padding(.top, 12)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 28)
                .padding(.bottom, 28)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                footer
            }
        }
        .environment(\.colorScheme, .dark)
        .darkWindow()
        .task {
            appeared = true
            // The page is read for a moment before the system's prompt comes up over it.
            // Whether it comes up at all is the system's call: it shows it a few times a
            // year at most, and not to someone who has turned such prompts off.
            try? await Task.sleep(for: .milliseconds(1200))
            if !Task.isCancelled {
                requestReview()
            }
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow("A small favor")
            Text("Give us a rating.")
                .font(.serif(.title))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
            Text("Recrown is new, and ratings are how other people find it.")
                .font(.callout)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
        }
        .reveal(appeared, delay: 0)
    }

    /// Five stars to tap. They ask for a rating; they are not one.
    private var starsCard: some View {
        Button {
            requestReview()
        } label: {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(0..<5, id: \.self) { _ in
                        Image(systemName: "star.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(Theme.gold)
                    }
                }
                Text("Tap to rate Recrown")
                    .font(.system(.subheadline, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card(padding: 22)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rate Recrown")
        .accessibilityAddTraits(.isButton)
    }

    private var footer: some View {
        Button("Continue", action: onContinue)
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 16)
            .padding(.bottom, 10)
            .background {
                // Lets the reviews dissolve behind the button instead of being cut off.
                LinearGradient(
                    stops: [
                        .init(color: Theme.stage.opacity(0), location: 0),
                        .init(color: Theme.stage, location: 0.28),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
            }
            .reveal(appeared, delay: 0.4)
    }
}

/// One review: who wrote it, how many stars they gave and what they said.
private struct ReviewCard: View {
    let review: Testimonial

    /// The person's picture where they gave one, and the first letter of their name
    /// where they did not.
    @ViewBuilder private var avatar: some View {
        if let photo = review.photo, let picture = UIImage(named: photo) {
            Image(uiImage: picture)
                .resizable()
                .scaledToFill()
                .frame(width: 38, height: 38)
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else {
            Text(review.initial)
                .font(.serif(.headline))
                .foregroundStyle(Theme.gold)
                .frame(width: 38, height: 38)
                .background(Theme.gold.opacity(0.14), in: Circle())
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                avatar
                VStack(alignment: .leading, spacing: 4) {
                    Text(review.name)
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    HStack(spacing: 2) {
                        ForEach(0..<5, id: \.self) { index in
                            Image(systemName: index < review.stars ? "star.fill" : "star")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.gold)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            Text(review.text)
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(review.name), \(review.stars) out of 5 stars. \(review.text)"
        )
    }
}

#Preview {
    RatingView(onContinue: {})
}
