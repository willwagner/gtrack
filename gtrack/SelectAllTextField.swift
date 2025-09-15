import SwiftUI
import UIKit

/**
 A SwiftUI view that wraps a `UITextField` to provide a "select all on focus" behavior.
 This is particularly useful for numeric input fields where users are likely to replace the entire value.
 */
struct SelectAllTextField: UIViewRepresentable {
    // Binding to the external value.
    @Binding var value: Int16
    
    // A coordinator to handle delegate callbacks from the UITextField.
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    // Creates the underlying UITextField.
    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField()
        textField.delegate = context.coordinator
        textField.keyboardType = .numberPad
        textField.textAlignment = .center
        textField.setContentHuggingPriority(.defaultHigh, for: .vertical)
        return textField
    }
    
    // Updates the UITextField when the bound value changes.
    func updateUIView(_ uiView: UITextField, context: Context) {
        uiView.text = "\(value)"
    }
    
    /**
     The coordinator acts as a bridge between the UIKit world of `UITextFieldDelegate`
     and the SwiftUI world of this `UIViewRepresentable`.
     */
    class Coordinator: NSObject, UITextFieldDelegate {
        var parent: SelectAllTextField
        
        init(_ textField: SelectAllTextField) {
            self.parent = textField
        }
        
        // When editing begins (i.e., the field is focused), select all text.
        func textFieldDidBeginEditing(_ textField: UITextField) {
            DispatchQueue.main.async {
                textField.selectAll(nil)
            }
        }
        
        // As the text changes, update the bound SwiftUI value.
        func textFieldDidChangeSelection(_ textField: UITextField) {
            if let text = textField.text, let number = Int16(text) {
                parent.value = number
            }
        }
    }
}

/**
 A SwiftUI view that wraps a `UITextField` to provide a "select all on focus" behavior for Double values.
 This is particularly useful for numeric input fields where users are likely to replace the entire value.
 */
struct SelectAllDoubleTextField: UIViewRepresentable {
    // Binding to the external value.
    @Binding var value: Double
    
    // A coordinator to handle delegate callbacks from the UITextField.
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    // Creates the underlying UITextField.
    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField()
        textField.delegate = context.coordinator
        textField.keyboardType = .numberPad
        textField.textAlignment = .center
        textField.setContentHuggingPriority(.defaultHigh, for: .vertical)
        return textField
    }
    
    // Updates the UITextField when the bound value changes.
    func updateUIView(_ uiView: UITextField, context: Context) {
        uiView.text = "\(Int(value))"
    }
    
    /**
     The coordinator acts as a bridge between the UIKit world of `UITextFieldDelegate`
     and the SwiftUI world of this `UIViewRepresentable`.
     */
    class Coordinator: NSObject, UITextFieldDelegate {
        var parent: SelectAllDoubleTextField
        
        init(_ textField: SelectAllDoubleTextField) {
            self.parent = textField
        }
        
        // When editing begins (i.e., the field is focused), select all text.
        func textFieldDidBeginEditing(_ textField: UITextField) {
            DispatchQueue.main.async {
                textField.selectAll(nil)
            }
        }
        
        // As the text changes, update the bound SwiftUI value.
        func textFieldDidChangeSelection(_ textField: UITextField) {
            if let text = textField.text, let number = Double(text) {
                parent.value = number
            }
        }
    }
}

#Preview {
    struct PreviewWrapper: View {
        @State private var value: Int16 = 123
        @State private var doubleValue: Double = 123.0
        var body: some View {
            VStack {
                SelectAllTextField(value: $value)
                    .frame(height: 40)
                    .padding()
                SelectAllDoubleTextField(value: $doubleValue)
                    .frame(height: 40)
                    .padding()
            }
        }
    }
    return PreviewWrapper()
} 