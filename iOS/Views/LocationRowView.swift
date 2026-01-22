import SwiftUI

/// A row view displaying a parking location in the dashboard list.
struct LocationRowView: View {
    let location: ParkingLocation
    let thumbnail: UIImage?

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail
            Group {
                if let thumbnail = thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                } else {
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .overlay {
                            Image(systemName: "photo")
                                .foregroundStyle(.secondary)
                        }
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            // Details
            VStack(alignment: .leading, spacing: 4) {
                Text(location.name)
                    .font(.headline)
                    .lineLimit(1)

                if let freeHoursDisplay = location.freeHoursDisplay {
                    Text(freeHoursDisplay)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if let notes = location.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    List {
        LocationRowView(
            location: ParkingLocation(
                name: "Downtown Parking",
                freeHours: 2,
                notes: "Near the coffee shop",
                photoLocalIdentifier: "test.jpg"
            ),
            thumbnail: nil
        )

        LocationRowView(
            location: ParkingLocation(
                name: "Mall Garage",
                freeHours: 3,
                photoLocalIdentifier: "test2.jpg"
            ),
            thumbnail: nil
        )

        LocationRowView(
            location: ParkingLocation(
                name: "Street Parking",
                photoLocalIdentifier: "test3.jpg"
            ),
            thumbnail: nil
        )
    }
}
