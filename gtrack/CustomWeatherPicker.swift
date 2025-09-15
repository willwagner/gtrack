import SwiftUI

struct CustomWeatherPicker: View {
    @Binding var selectedWeather: Int16

    private let weatherOptions: [(id: Int16, icon: String, name: String)] = [
        (0, "sun.max", "Sunny"),
        (1, "cloud.sun", "Cloudy"),
        (2, "cloud.rain", "Rain")
    ]

    var body: some View {
        HStack(spacing: 5) {
            ForEach(weatherOptions, id: \.id) { option in
                Button(action: {
                    selectedWeather = option.id
                }) {
                    VStack(spacing: 2) { // Reduced spacing
                        Image(systemName: option.icon)
                            .font(.title3) // Made icon smaller
                        Text(option.name)
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6) // Reduced vertical padding
                    .foregroundColor(selectedWeather == option.id ? .appCreamyWhite : .appSoftBlack)
                    .background(selectedWeather == option.id ? Color.appPrimaryAccent : Color.appCreamyWhite)
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(selectedWeather == option.id ? Color.appPrimaryAccent : Color.appNeutralStone, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain) // Prevent form styling from interfering with the button
            }
        }
        .frame(height: 55) // Reduced overall height
    }
}

// Preview requires a state variable
struct CustomWeatherPicker_Previews: PreviewProvider {
    @State static var previewSelection: Int16 = 0
    static var previews: some View {
        CustomWeatherPicker(selectedWeather: $previewSelection)
            .padding()
    }
} 