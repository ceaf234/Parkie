import SwiftUI

/// Detail view showing full information about a parking location.
struct LocationDetailView: View {
    let location: ParkingLocation
    let image: UIImage?
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var showingDeleteConfirmation = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Photo
                if let image = image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .aspectRatio(4/3, contentMode: .fit)
                        .overlay {
                            VStack(spacing: 8) {
                                Image(systemName: "photo")
                                    .font(.largeTitle)
                                Text("Image not available")
                                    .font(.caption)
                            }
                            .foregroundStyle(.secondary)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                // Details
                VStack(alignment: .leading, spacing: 12) {
                    if let freeHoursDisplay = location.freeHoursDisplay {
                        Label(freeHoursDisplay, systemImage: "clock")
                            .font(.headline)
                            .foregroundStyle(.blue)
                    }

                    if let notes = location.notes, !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Notes")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Text(notes)
                                .font(.body)
                        }
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Created")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(DateFormatting.shortString(from: location.createdAt))
                        }
                        .font(.caption)

                        HStack {
                            Text("Updated")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(DateFormatting.shortString(from: location.updatedAt))
                        }
                        .font(.caption)
                    }
                }
                .padding()
                .background(Color(.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // Actions
                VStack(spacing: 12) {
                    Button {
                        onEdit()
                    } label: {
                        Label("Edit Location", systemImage: "pencil")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button(role: .destructive) {
                        showingDeleteConfirmation = true
                    } label: {
                        Label("Delete Location", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(location.name)
        .navigationBarTitleDisplayMode(.large)
        .confirmationDialog(
            "Delete Location",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                onDelete()
            }
        } message: {
            Text("Are you sure you want to delete \"\(location.name)\"? This action cannot be undone.")
        }
    }
}

#Preview {
    NavigationStack {
        LocationDetailView(
            location: ParkingLocation(
                name: "Downtown Parking Garage",
                freeHours: 2,
                notes: "Located near the main entrance. Use the validation machine by the elevator on level 2.",
                photoLocalIdentifier: "test.jpg"
            ),
            image: nil,
            onEdit: {},
            onDelete: {}
        )
    }
}
