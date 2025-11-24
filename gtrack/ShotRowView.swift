import SwiftUI
import CoreData

struct ShotRowView: View {
    @ObservedObject var shot: Shot
    @AppStorage("strokesGainedBenchmark") private var strokesGainedBenchmark: String = "Scratch"

    var body: some View {
        HStack {
            // Icon based on shot type
            shotIcon(for: shot)
                .resizable()
                .scaledToFit()
                .frame(width: 60, height: 60)
                .clipShape(Circle())
                .background(Color.white)
                .clipShape(Circle())
                .padding(.trailing, 12)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(titleFor(shot: shot))
                    .font(.headline)
                    .foregroundColor(shot.type == ShotType.putt ? .appSoftBlack : .appCreamyWhite)
                Text(subtitleFor(shot: shot))
                    .font(.subheadline)
                    .foregroundColor(shot.type == ShotType.putt ? .appSoftBlack.opacity(0.8) : .appCreamyWhite.opacity(0.8))
                if shot.outcome != ShotOutcome.mishit {
                    Text(lateralDisplacementFor(shot: shot))
                        .font(.subheadline)
                        .foregroundColor(shot.type == ShotType.putt ? .appSoftBlack.opacity(0.8) : .appCreamyWhite.opacity(0.8))
                    Text(String(format: "SG: %.2f", StrokesGainedCalculator.shared.calculateSG(shot: shot, benchmark: strokesGainedBenchmark)))
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(shot.type == ShotType.putt ? .appSoftBlack.opacity(0.8) : .appCreamyWhite.opacity(0.8))
                }
            }
            Spacer()
        }
        .padding()
        .background(shotColor(for: shot))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.appNeutralStone, lineWidth: 1)
        )
    }
    
    /// Determines the appropriate title for the shot based on its type.
    private func titleFor(shot: Shot) -> String {
        let hole = shot.hole > 0 ? "Hole \(shot.hole), " : ""

        if shot.type == ShotType.putt { // Putt
            let feet = shot.target_distance / 12
            let inches = shot.target_distance % 12
            return "\(hole)Putt, \(feet) ft \(inches) in"
        } else if shot.type == ShotType.chip { // Chip
            let club = shot.club?.name ?? "Unknown Club"
            if shot.game?.category == GameCategory.chippingPractice {
                return club
            } else {
                return "\(hole)\(club)"
            }
        } else if shot.type == ShotType.wedge { // Wedge
            let club = shot.club?.name ?? "Unknown Club"
            if shot.game?.category == GameCategory.wedgeSession {
                return club
            } else {
                return "\(hole)\(club)"
            }
        } else {
            let club = shot.club?.name ?? "Unknown Club"
            return "\(hole)\(club)"
        }
    }

    /// Determines the appropriate subtitle for the shot based on its type and outcome.
    private func subtitleFor(shot: Shot) -> String {
        if shot.type == ShotType.putt { // Putt
            let isHoled = shot.result_side == 0 && shot.result_updown == 0
            if isHoled {
                return "Made it"
            } else {
                var missDescription = "Missed"
                
                if shot.result_side != 0 {
                    let sideDirection = shot.result_side > 0 ? "Right" : "Left"
                    missDescription += " \(abs(shot.result_side))in \(sideDirection)"
                }
                
                if shot.result_updown != 0 {
                    let updownDirection = shot.result_updown > 0 ? "Long" : "Short"
                    missDescription += " \(abs(shot.result_updown))in \(updownDirection)"
                }
                
                return missDescription
            }
        } else if shot.type == ShotType.chip { // Chip
            let totalFeet = shot.chip_distance_to_green + shot.chip_distance_green_to_hole
            return "Started \(totalFeet) ft from hole"
        } else {
            if shot.outcome == ShotOutcome.mishit {
                return "Mishit"
            }
            let resultDistance = shot.result_distance
            let adjustedDistance = shot.adjustedDistance
            return "\(resultDistance)yds (\(adjustedDistance)yds adj)"
        }
    }
    
    private func lateralDisplacementFor(shot: Shot) -> String {
        if shot.type == ShotType.putt {
            return "" // No lateral displacement for putts
        } else {
            let displacement = shot.result_side
            let direction = displacement > 0 ? "Right" : "Left"
            return "\(abs(displacement)) yds \(direction)"
        }
    }
    
    private func shotIcon(for shot: Shot) -> Image {
        switch shot.type {
        case ShotType.fullShot:
            return Image("DriverIcon")
        case ShotType.approach:
            return Image("ApproachIcon")
        case ShotType.wedge:
            return Image("WedgeIcon")
        case ShotType.chip:
            return Image("ChipIcon")
        case ShotType.putt:
            return Image("PutterIcon")
        default:
            return Image(systemName: "questionmark.circle")
        }
    }
    
    private func shotColor(for shot: Shot) -> Color {
        switch shot.type {
        case ShotType.fullShot:
            return Color.appPrimaryAccent
        case ShotType.approach:
            return Color.appSkyBlue
        case ShotType.wedge:
            return Color.appNewBlue
        case ShotType.chip:
            return Color.appRichAccent
        case ShotType.putt:
            return Color.appSecondaryAccent
        default:
            return Color.appNeutralStone
        }
    }
}

#Preview {
    let context = PersistenceController.preview.container.viewContext
    let shot = Shot(context: context)
    shot.hole = 7
    shot.result_distance = 150
    
    let club = Club(context: context)
    club.name = "7 Iron"
    shot.club = club
    
    return ShotRowView(shot: shot)
} 