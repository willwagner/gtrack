import SwiftUI
import CoreData

struct CustomAttributeInputView: View {
    let customAttribute: CustomAttribute
    @Binding var value: Int16

    var body: some View {
        if customAttribute.type == 0 { // Number type
            StepperInputView(
                title: customAttribute.name ?? "Unnamed",
                value: $value,
                unit: customAttribute.units
            )
        } else { // Picker type
            Picker(customAttribute.name ?? "Unnamed", selection: $value) {
                if let options = customAttribute.options as? Set<AttributeOption> {
                    ForEach(options.sorted(by: { $0.order < $1.order })) { option in
                        Text(option.name ?? "").tag(option.order)
                    }
                }
            }
        }
    }
} 