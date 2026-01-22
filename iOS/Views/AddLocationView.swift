import SwiftUI

/// View for adding or editing a parking location.
struct AddLocationView: View {
    @Environment(\.dismiss) private var dismiss

    let existingLocation: ParkingLocation?
    let onSave: (String, Double?, String?, UIImage?) async -> Bool

    @State private var name: String = ""
    @State private var freeHoursText: String = ""
    @State private var notes: String = ""
    @State private var selectedImage: UIImage?
    @State private var showingNameError = false
    @State private var showingImageError = false
    @State private var isSaving = false

    private var isEditing: Bool {
        existingLocation != nil
    }

    private var freeHours: Double? {
        guard !freeHoursText.isEmpty else { return nil }
        return Double(freeHoursText)
    }

    init(
        existingLocation: ParkingLocation? = nil,
        existingImage: UIImage? = nil,
        onSave: @escaping (String, Double?, String?, UIImage?) async -> Bool
    ) {
        self.existingLocation = existingLocation
        self.onSave = onSave

        if let location = existingLocation {
            _name = State(initialValue: location.name)
            _freeHoursText = State(initialValue: location.freeHours.map { String($0) } ?? "")
            _notes = State(initialValue: location.notes ?? "")
            _selectedImage = State(initialValue: existingImage)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ImagePickerButton(selectedImage: $selectedImage)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)

                    if showingImageError {
                        Text("Please add a photo")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section("Location Details") {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.words)

                    if showingNameError {
                        Text("Name is required")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    TextField("Free Hours (optional)", text: $freeHoursText)
                        .keyboardType(.decimalPad)

                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle(isEditing ? "Edit Location" : "New Location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .disabled(isSaving)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "Save" : "Add") {
                        Task {
                            await saveLocation()
                        }
                    }
                    .disabled(isSaving)
                }
            }
            .interactiveDismissDisabled(isSaving)
            .overlay {
                if isSaving {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                        .overlay {
                            ProgressView("Saving...")
                                .padding()
                                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                        }
                }
            }
        }
    }

    private func validateForm() -> Bool {
        var isValid = true

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty {
            showingNameError = true
            isValid = false
        } else {
            showingNameError = false
        }

        // For new locations, image is required
        if !isEditing && selectedImage == nil {
            showingImageError = true
            isValid = false
        } else {
            showingImageError = false
        }

        return isValid
    }

    private func saveLocation() async {
        guard validateForm() else { return }

        isSaving = true

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        let success = await onSave(
            trimmedName,
            freeHours,
            trimmedNotes.isEmpty ? nil : trimmedNotes,
            selectedImage
        )

        isSaving = false

        if success {
            dismiss()
        }
    }
}

#Preview("Add New") {
    AddLocationView { name, hours, notes, image in
        print("Save: \(name), \(String(describing: hours)), \(String(describing: notes))")
        return true
    }
}

#Preview("Edit Existing") {
    AddLocationView(
        existingLocation: ParkingLocation(
            name: "Downtown Parking",
            freeHours: 2,
            notes: "Near the coffee shop",
            photoLocalIdentifier: "test.jpg"
        )
    ) { name, hours, notes, image in
        print("Save: \(name), \(String(describing: hours)), \(String(describing: notes))")
        return true
    }
}
