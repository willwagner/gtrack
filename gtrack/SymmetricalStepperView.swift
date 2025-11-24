import SwiftUI

struct SymmetricalStepperView: View {
    let title: String
    @Binding var value: Int16
    let unit: String
    let negativeLabel: String
    let positiveLabel: String
    var decrementIcon: String = "arrow.left.circle"
    var incrementIcon: String = "arrow.right.circle"
    var reversed: Bool = false

    @State private var amount: Int16 = 0
    @State private var direction: Int16 = 1 // 1 for positive, -1 for negative

    var body: some View {
        HStack {
            Text(title)
            Spacer()

            Button(action: { stepValue(by: -1) }) {
                Image(systemName: decrementIcon)
            }
            .buttonStyle(.plain)

            SelectAllTextField(value: $amount)
                .frame(width: 40)
            
            Text(unit)

            Picker("Direction", selection: $direction) {
                Text(negativeLabel).tag(Int16(-1))
                Text(positiveLabel).tag(Int16(1))
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()

            Button(action: { stepValue(by: 1) }) {
                Image(systemName: incrementIcon)
            }
            .buttonStyle(.plain)
        }
        .onAppear(perform: setupInitialState)
        .onChange(of: amount) { syncParentValue() }
        .onChange(of: direction) { syncParentValue() }
        .onChange(of: value) {
            // This ensures that if the parent value is changed externally (e.g., by the "Made It" picker),
            // the view's local state is updated to match.
            setupInitialState()
        }
    }
    
    /// Initializes the local state (`amount` and `direction`) from the parent `value`.
    private func setupInitialState() {
        if value == 0 {
            amount = 0
            // Do not change the direction when the value is zero.
            // This allows the user's picker selection to persist.
        } else if value > 0 {
            amount = value
            direction = 1
        } else { // value < 0
            amount = abs(value)
            direction = -1
        }
    }
    
    /// Updates the parent `value` based on the local `amount` and `direction`.
    private func syncParentValue() {
        // If the amount is set to 0, the overall value becomes 0, regardless of direction.
        if amount == 0 {
            if value != 0 {
                value = 0
            }
        } else {
            value = amount * direction
        }
    }
    
    /// Modifies the parent `value` directly based on the stepper buttons,
    /// which in turn will update the local state via `onChange(of: value)`.
    private func stepValue(by step: Int16) {
        let actualStep = reversed ? -step : step
        value += actualStep
    }
} 