import Foundation

/// Something a person said about Recrown, for the rating page.
///
/// Every entry in `all` has to be a real review: written by someone who used Recrown, in
/// their own words (shortened at most), under a name they agreed to. A made-up review
/// misleads the people who read it, and passing one off as real is against the FTC's rule
/// on fake reviews in the US, where Recrown is sold. With no reviews yet, the page shows
/// none.
nonisolated struct Testimonial: Identifiable, Equatable, Sendable {
    /// The name the person agreed to be shown under.
    let name: String
    /// One to five.
    let stars: Int
    let text: String
    /// True for a stand-in that only shows the layout. It is marked as one on screen.
    var isSample = false
    /// The name, in the asset catalog, of a picture of the person, where they gave one to
    /// be shown with their review. A stand-in has none: nobody wrote it, so no face goes
    /// with it.
    var photo: String? = nil

    var id: String {
        name + "|" + text
    }

    /// The first letter of the name, for the round mark beside it.
    var initial: String {
        String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased()
    }

    /// The real reviews. None have been given yet.
    static let all: [Testimonial] = []

    /// What the rating page shows: the real reviews, and in a debug build that has none,
    /// the marked stand-ins, so the layout can be looked at. A release build never shows
    /// a stand-in.
    static var shown: [Testimonial] {
        #if DEBUG
        if all.isEmpty { return samples }
        #endif
        return all
    }

    #if DEBUG
    /// Made-up examples of what reviews could look like, so the page can be seen full and
    /// scrolled. Nobody wrote these: each is marked "Sample" on screen, they exist only in
    /// debug builds, and a release build (TestFlight and the App Store) never shows them.
    /// They are not to be moved into `all`.
    static let samples: [Testimonial] = [
        sample("Daniel R.", 5, "I used to take random mirror selfies and never knew what I was looking at. Same five angles every month, and now I can actually compare."),
        sample("Marcus T.", 5, "I started a treatment in the spring and wanted to see for myself what changed. Having the scans lined up by date did that."),
        sample("Priya S.", 5, "The reminder is the whole point for me. I would never remember to take the same photos every month on my own."),
        sample("Jordan K.", 4, "A scan takes about a minute. The back of the head is awkward to get right, but the guide helps."),
        sample("Ethan W.", 5, "I like that it doesn’t pretend to diagnose anything. It just shows me my own head over time."),
        sample("Sofia M.", 5, "The shedding scared me. Checking once a month was a lot calmer than checking the mirror every day."),
        sample("Chris L.", 5, "The 3D model is a nice touch. Turning it around shows my crown in a way photos never did."),
        sample("Andre B.", 4, "Does one thing and does it well. I’d like a way to export the scans for my dermatologist."),
        sample("Hannah G.", 5, "I stopped obsessing. One scan a month, then I close the app."),
        sample("Tom H.", 5, "I brought six months of scans to my appointment. It made the conversation much easier."),
        sample("Lena V.", 4, "Good for my temples, which is where I worry most. The focus zones keep me on what matters."),
        sample("Nate P.", 5, "Clean, fast, no clutter."),
        sample("Ryan O.", 5, "My barber noticed a difference before I did. Showed him the scans and he was impressed."),
        sample("Aisha D.", 5, "I was documenting my postpartum shedding and this made it so much less stressful to track."),
        sample("Kevin C.", 4, "Wish I had started scanning a year earlier. At least now I have a solid baseline going forward."),
        sample("Maya J.", 5, "The month-to-month comparison is what sold me. No guessing, just photos side by side."),
        sample("Derek F.", 5, "I tried three other apps first. This is the only one that felt like it respected my time."),
        sample("Isla R.", 4, "Simple enough that I actually stick with it. That matters more than features."),
        sample("James N.", 5, "Six months of minoxidil and I can finally see it working. The scans don't lie."),
        sample("Zoe A.", 5, "I was spiraling reading forums. Now I just check my scan once a month and move on."),
        sample("Carlos E.", 5, "My dermatologist asked what app I was using. That felt good."),
        sample("Tara W.", 4, "The guided angles make it easy to get consistent shots every time."),
        sample("Ben S.", 5, "I stopped pulling my hair forward in photos. The scan tells me the truth and I'm okay with it."),
        sample("Mia L.", 5, "Three months in and I can already see regrowth in the crown area. Worth every penny."),
        sample("Oscar D.", 5, "No ads, no upsells, no nonsense. Just the scan."),
        sample("Grace H.", 4, "I use it for my eyebrows too. Works great for tracking any hair growth area."),
        sample("Sam T.", 5, "The timeline view is beautiful. Seeing progress laid out like that keeps me motivated."),
        sample("Ava K.", 5, "I recommended it to my sister who's going through chemo. She said it helps her feel in control."),
    ]

    private static func sample(_ name: String, _ stars: Int, _ text: String) -> Testimonial {
        Testimonial(name: name, stars: stars, text: text, isSample: true)
    }
    #endif
}
