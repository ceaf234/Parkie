import SwiftUI
import WatchKit

/// Detail view showing a parking location image on Apple Watch.
struct WatchDetailView: View {
    let location: ParkingLocationDTO
    @State private var image: UIImage?
    @State private var isLoading = true

    private let imageStorage = WatchImageStorage.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                // Image
                Group {
                    if let image = image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    } else if isLoading {
                        ProgressView()
                            .frame(height: 120)
                    } else {
                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(height: 120)
                            .overlay {
                                VStack(spacing: 4) {
                                    Image(systemName: "photo")
                                        .font(.title2)
                                    Text("No Image")
                                        .font(.caption2)
                                }
                                .foregroundStyle(.secondary)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }

                // Free hours badge
                if let freeHoursDisplay = location.freeHoursDisplay {
                    Text(freeHoursDisplay)
                        .font(.caption)
                        .foregroundStyle(.blue)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.2))
                        .clipShape(Capsule())
                }

                // Notes
                if let notes = location.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
            }
            .padding(.vertical)
        }
        .navigationTitle(location.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadImage()
        }
    }

    private func loadImage() async {
        isLoading = true
        defer { isLoading = false }

        if let loadedImage = await imageStorage.loadImage(forId: location.id) {
            await MainActor.run {
                image = loadedImage
            }
        }
    }
}

#Preview {
    NavigationStack {
        WatchDetailView(
            location: ParkingLocationDTO(
                id: UUID(),
                name: "Downtown Parking",
                freeHours: 2,
                notes: "Near the elevator on level 2",
                updatedAt: Date(),
                createdAt: Date()
            )
        )
    }
}
