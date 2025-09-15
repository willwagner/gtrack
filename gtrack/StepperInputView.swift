import SwiftUI

struct StepperInputView: View {
    let title: String
    @Binding var value: Int16
    let unit: String?

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            
            Button(action: { value -= 1 }) {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.plain)
            
            SelectAllTextField(value: $value)
                .frame(width: 40)
            
            if let unit = unit {
                Text(unit)
            }
            
            Button(action: { value += 1 }) {
                Image(systemName: "plus.circle")
            }
            .buttonStyle(.plain)
        }
    }
} 