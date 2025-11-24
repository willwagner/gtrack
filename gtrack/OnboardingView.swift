import SwiftUI

struct OnboardingView: View {
    var onComplete: () -> Void
    
    // The sequence of steps in the onboarding flow. This array can be easily modified
    // to add, remove, or reorder steps.
    private let steps: [OnboardingStep] = [.welcome, .legal, .clubs, .complete]
    
    @State private var currentStepIndex: Int = 0
    @AppStorage("agreedLegalVersion") private var agreedLegalVersion: String = ""
    
    private let currentLegalVersion = "1.0.0"

    // A computed property to get the current step.
    private var currentStep: OnboardingStep {
        steps[currentStepIndex]
    }
    
    var body: some View {
        VStack {
            // Display the view for the current step.
            stepView
                .animation(.default, value: currentStep) // Animate transitions
        }
    }
    
    // A computed property that returns the view for the current step.
    @ViewBuilder
    private var stepView: some View {
        switch currentStep {
        case .legal:
            legalStep
        case .welcome:
            welcomeStep
        case .clubs:
            clubStep
        case .complete:
            completionStep
        }
    }
    
    // MARK: - Step Views
    
    private var legalStep: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("Legalize")
                .font(.largeTitle)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)

            Text("Please review our terms of service and privacy policy. Click the 'I Agree' button to continue")
                .font(.body)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Text("TL;DR: All your data is stored only on your phone. We do collect usage and crash information on our servers in an anonymized way to make the product better.")
                .font(.caption)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Link("Terms of Service", destination: URL(string: "https://www.quantifiedgolf.com/terms")!)
                .padding(.top)
            
            Link("Privacy Policy", destination: URL(string: "https://www.quantifiedgolf.com/privacy")!)

            Spacer()
            
            HStack {
                Button("Previous") {
                    goToPreviousStep()
                }
                .buttonStyle(.bordered)
                
                Spacer()

                Button("I Agree") {
                    agreedLegalVersion = currentLegalVersion
                    goToNextStep()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }

    private var welcomeStep: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("Welcome to Quantified Golf!")
                .font(.largeTitle)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)

            Image("LaunchImage")
                .resizable()
                .scaledToFit()
                .frame(width: 150, height: 150)
                .padding()

            Text("Quantified Golf will track your golf game, provide insights, and show your progress. Let's begin by agreeing to our terms of service and privacy policy.")
                .font(.body)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Spacer()
            
            // Navigation buttons
            HStack {
                Spacer()
                Button("Next") {
                    goToNextStep()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }
    
    private var clubStep: some View {
        VStack {
            Text("Select Your Clubs")
                .font(.largeTitle)
                .fontWeight(.bold)
                .padding(.top)

            NavigationView {
                ClubSelectionView(isPresentedInOnboarding: true)
            }

            // Navigation buttons
            HStack {
                Button("Previous") {
                    goToPreviousStep()
                }
                .buttonStyle(.bordered)
                
                Spacer()
                
                Button("Next") {
                    goToNextStep()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }
    
    private var completionStep: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("You're all set!")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Image("LaunchImage")
                .resizable()
                .scaledToFit()
                .frame(width: 150, height: 150)
                .padding()

            Text("Now you can start entering your shot data.")
                .font(.body)
                .multilineTextAlignment(.center)
            
            Spacer()
            
            // Navigation buttons
            HStack {
                Button("Previous") {
                    goToPreviousStep()
                }
                .buttonStyle(.bordered)
                
                Spacer()
                
                Button("Done") {
                    onComplete()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }
    
    // MARK: - Navigation Logic
    
    private func goToNextStep() {
        if currentStepIndex < steps.count - 1 {
            currentStepIndex += 1
        }
    }
    
    private func goToPreviousStep() {
        if currentStepIndex > 0 {
            currentStepIndex -= 1
        }
    }
    
    // Enum to define the different steps. To add a new step, add a case here,
    // then add it to the `steps` array above, and implement its view.
    enum OnboardingStep {
        case legal
        case welcome
        case clubs
        case complete
    }
} 