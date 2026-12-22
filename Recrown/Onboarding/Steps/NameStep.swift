import SwiftUI

struct NameStep: View {
    @Bindable var model: OnboardingModel
    @FocusState private var isFocused: Bool

    var body: some View {
        QuestionScaffold(
            eyebrow: "Welcome",
            title: "First, what should we call you?",
            subtitle: "We’ll use it to personalize your plan."
        ) {
            TextField("Your first name", text: $model.profile.name)
                .font(.serif(.title2, weight: .regular))
                .foregroundStyle(Theme.ink)
                .tint(Theme.brand)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.continue)
                .focused($isFocused)
                .onSubmit {
                    model.primaryTapped()
                }
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(isFocused ? Theme.brand : Theme.stroke)
                        .frame(height: isFocused ? 2 : 1)
                        .animation(.smooth(duration: 0.2), value: isFocused)
                }
        }
        .onAppear {
            isFocused = true
        }
    }
}
