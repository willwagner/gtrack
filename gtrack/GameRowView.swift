import SwiftUI
import CoreData

/**
 A SwiftUI view that displays a single row for a golf game (round) in a list.
 It shows a category-specific icon, the number of shots, and the formatted date and time.
 */
struct GameRowView: View {
    /// The Game object to display, observed for changes.
    @ObservedObject var game: Game

    var body: some View {
        HStack { // Arranges the icon and text horizontally.
            Group { // Applies common modifiers to all image variations.
                if let category = game.category { // Conditionally displays an icon based on game category.
                    switch category {
                    case "Casual":
                        Image("CasualIcon")
                            .resizable()
                    case "Range Session":
                        Image("RangeIcon")
                            .resizable()
                    case "Putting Green":
                        Image("PuttingSessionIcon")
                            .resizable()
                    case "Chipping Practice":
                        Image("ChippingSessionIcon")
                            .resizable()
                    case "Wedge Session":
                        Image("WedgeSessionIcon")
                            .resizable()
                    case "Tournament":
                        Image("TournamentIcon")
                            .resizable()
                    default:
                        // Fallback icon if category is unrecognized.
                        Image(systemName: "questionmark.circle")
                            .resizable()
                    }
                } else {
                    // Fallback icon if category is nil.
                    Image(systemName: "questionmark.circle")
                        .resizable()
                }
            }
            .scaledToFit()
            .frame(width: 75, height: 75) // Sets a fixed size for the icon.
            .clipShape(Circle())
            .background(Color.white)
            .clipShape(Circle())
            .padding(.trailing, 8) // Adds space between the icon and the text.

            VStack(alignment: .leading) { // Arranges the two lines of text vertically, aligned to the leading edge.
                /// First line of text: displays course name or "Practice Session"
                Text(titleFor(game: game))
                    .font(.headline) // Styles the text as a headline.
                    .foregroundColor(.appCreamyWhite)

                /// Middle line of text: "X shots"
                Text("\(game.shots?.count ?? 0) shots") // Displays the number of shots.
                    .font(.subheadline) // Styles the text as a subheadline.
                    .foregroundColor(.appCreamyWhite)

                /// Third line of text: "Played On: DayOfWeek, M/D/YY, H:M" or "Played On: M/D/YY, H:M"
                Text("Played On: \(formattedDate(for: game.created_on ?? Date()))") // Displays the formatted date and time.
                    .font(.subheadline) // Styles the text as a subheadline.
                    .foregroundColor(.appCreamyWhite.opacity(0.8))
            }
            Spacer() // Pushes content to the left, filling available space.
        }
        .padding()
        .background(Color.appPrimaryAccent)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.appNeutralStone, lineWidth: 1)
        )
    }
    
    private func titleFor(game: Game) -> String {
        var title = ""
        switch game.category {
        case GameCategory.puttingGreen:
            title = "Putting Session"
        case GameCategory.chippingPractice:
            title = "Chipping Practice"
        case GameCategory.wedgeSession:
            title = "Wedge Session"
        case GameCategory.rangeSession:
            title = "Range Session"
        case GameCategory.casual:
            title = "Casual Round"
        case GameCategory.tournament:
            title = "Tournament"
        default:
            title = "Round"
        }
        
        if let courseName = game.course?.name, !courseName.isEmpty {
            title += ": \(courseName)"
        }
        
        return title
    }

    /**
     Formats a given date string based on its proximity to the current date.
     - Parameter date: The Date object to format.
     - Returns: A formatted string like "Today, H:MM AM/PM", "Yesterday, H:MM AM/PM", "DayOfWeek, H:MM AM/PM", or "M/D/YY, H:MM AM/PM".
     */
    private func formattedDate(for date: Date) -> String {
        let calendar = Calendar.current
        let now = Date()

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "h:mm a" // Formats time with AM/PM.
        let timeString = dateFormatter.string(from: date)

        if calendar.isDateInToday(date) {
            return "Today, \(timeString)"
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday, \(timeString)"
        } else if let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: now), date >= sevenDaysAgo {
            dateFormatter.dateFormat = "EEEE" // Formats to full weekday name.
            let dayOfWeek = dateFormatter.string(from: date)
            return "\(dayOfWeek), \(timeString)"
        } else {
            dateFormatter.dateFormat = "M/d/yy" // Formats to Month/Day/Year.
            let monthDayYear = dateFormatter.string(from: date)
            return "\(monthDayYear), \(timeString)"
        }
    }
}

/// Preview provider for GameRowView.
#Preview {
    let context = PersistenceController.preview.container.newBackgroundContext()
    let game = Game(context: context)
    game.created_on = Date()
    game.shots = [Shot(context: context)]
    game.category = "Casual"

    return GameRowView(game: game)
} 