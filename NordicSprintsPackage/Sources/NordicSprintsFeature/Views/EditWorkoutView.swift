import SwiftUI

public struct EditWorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var sprintDuration: Int
    @State private var walkDuration: Int
    @State private var rounds: Int
    @State private var selectedColor: String
    @State private var showingDeleteConfirmation = false
    
    let workout: WorkoutTemplate
    let onSave: (WorkoutTemplate) -> Void
    let onDelete: (WorkoutTemplate) -> Void
    
    private let colors = [
        "A8E6CF", // Mint
        "FFB3BA", // Pink
        "BFAAE6", // Lavender
        "FFDFBA", // Peach
        "B8E6B8", // Sage
        "FFF2A0", // Butter
        "FFB3E6", // Rose
        "D4D4AA", // Sand
        "B3D9FF", // Sky
        "FFB3B3", // Coral
        "D4FF87", // Lime
        "FFF4E0"  // Cream
    ]
    
    // Map color names to hex values
    private let colorMap: [String: String] = [
        "green": "A8E6CF",
        "orange": "FFDFBA",
        "red": "FFB3BA",
        "purple": "BFAAE6",
        "indigo": "B8E6B8",
        "pink": "FFB3E6",
        "blue": "B3D9FF",
        "yellow": "FFF2A0"
    ]
    
    public init(workout: WorkoutTemplate, onSave: @escaping (WorkoutTemplate) -> Void, onDelete: @escaping (WorkoutTemplate) -> Void) {
        self.workout = workout
        self.onSave = onSave
        self.onDelete = onDelete
        _name = State(initialValue: workout.name)
        _sprintDuration = State(initialValue: Int(workout.sprintDuration))
        _walkDuration = State(initialValue: Int(workout.walkDuration))
        _rounds = State(initialValue: workout.rounds)
        
        // Handle both hex colors and color names
        let colorMapTemp: [String: String] = [
            "green": "A8E6CF",
            "orange": "FFDFBA",
            "red": "FFB3BA",
            "purple": "BFAAE6",
            "indigo": "B8E6B8",
            "pink": "FFB3E6",
            "blue": "B3D9FF",
            "yellow": "FFF2A0"
        ]
        
        if workout.color.count == 6 && workout.color.range(of: "^[0-9A-Fa-f]{6}$", options: .regularExpression) != nil {
            _selectedColor = State(initialValue: workout.color)
        } else if let hexColor = colorMapTemp[workout.color] {
            _selectedColor = State(initialValue: hexColor)
        } else {
            _selectedColor = State(initialValue: "A8E6CF") // Default to mint
        }
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Custom navigation bar
            HStack {
                Button(action: { dismiss() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 20, weight: .semibold))
                        Text("Back")
                            .font(.system(size: 18))
                    }
                    .foregroundColor(.black)
                }
                
                Spacer()
                
                Text(name.isEmpty ? "Configure" : name)
                    .font(.system(size: 24, weight: .black))
                    .foregroundColor(.gray.opacity(0.9))
                
                Spacer()
                
                Button(action: saveWorkout) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(isValid ? .black : .gray)
                }
                .disabled(!isValid)
            }
            .padding(.horizontal)
            .padding(.top, 20)
            .padding(.bottom, 10)
            .background(Color.white)
            
            ZStack {
                // Background gradient
                LinearGradient(
                    colors: [
                        Color(red: 0.98, green: 0.98, blue: 1.0),
                        Color.white
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 32) {
                        // Preview Card Section
                        VStack(spacing: 16) {
                            Text("PREVIEW")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.gray)
                            
                            // Preview card with shadow
                            VStack(spacing: 16) {
                                RoundedRectangle(cornerRadius: 24)
                                    .fill(Color(hex: selectedColor))
                                    .frame(width: 200, height: 200)
                                    .shadow(color: .black.opacity(0.2), radius: 20, x: 0, y: 10)
                                    .overlay(
                                        Text(name.isEmpty ? "Name" : name)
                                            .font(.system(size: 32, weight: .black))
                                            .foregroundColor(.gray.opacity(0.8))
                                            .multilineTextAlignment(.center)
                                    )
                                
                                // Quick stats
                                HStack(spacing: 40) {
                                    VStack(spacing: 4) {
                                        Text(formatDuration(sprintDuration))
                                            .font(.system(size: 24, weight: .black))
                                            .foregroundColor(.green)
                                        Text("Work")
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundColor(.gray)
                                    }
                                    
                                    VStack(spacing: 4) {
                                        Text(walkDuration > 0 ? formatDuration(walkDuration) : "—")
                                            .font(.system(size: 24, weight: .black))
                                            .foregroundColor(.blue)
                                        Text("Rest")
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundColor(.gray)
                                    }
                                    
                                    VStack(spacing: 4) {
                                        Text("\(rounds)")
                                            .font(.system(size: 24, weight: .black))
                                            .foregroundColor(.purple)
                                        Text("Rounds")
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundColor(.gray)
                                    }
                                }
                            }
                        }
                        .padding(.top, 20)
                        
                        // Configuration Form
                        VStack(spacing: 32) {
                            // Interval Name
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Interval Name")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(.gray.opacity(0.8))
                                
                                TextField("Enter name (e.g., Sprint, Run, Plank)", text: $name)
                                    .font(.system(size: 18, weight: .medium))
                                    .padding(16)
                                    .background(Color.white)
                                    .cornerRadius(16)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16)
                                            .stroke(Color.gray.opacity(0.2), lineWidth: 2)
                                    )
                            }
                            
                            // Durations - Vertical Stack
                            VStack(spacing: 20) {
                                // Work Time
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Work Time")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(.gray.opacity(0.8))
                                    
                                    HStack {
                                        Button(action: { if sprintDuration > 10 { sprintDuration -= 5 } }) {
                                            Image(systemName: "minus.circle.fill")
                                                .font(.system(size: 28))
                                                .foregroundColor(sprintDuration > 10 ? .green : .gray.opacity(0.3))
                                        }
                                        .disabled(sprintDuration <= 10)
                                        
                                        Spacer()
                                        
                                        VStack(spacing: 2) {
                                            Text("\(sprintDuration)")
                                                .font(.system(size: 32, weight: .bold))
                                                .foregroundColor(.black)
                                            Text("seconds")
                                                .font(.system(size: 12))
                                                .foregroundColor(.gray)
                                        }
                                        
                                        Spacer()
                                        
                                        Button(action: { if sprintDuration < 300 { sprintDuration += 5 } }) {
                                            Image(systemName: "plus.circle.fill")
                                                .font(.system(size: 28))
                                                .foregroundColor(sprintDuration < 300 ? .green : .gray.opacity(0.3))
                                        }
                                        .disabled(sprintDuration >= 300)
                                    }
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 16)
                                    .background(Color.white)
                                    .cornerRadius(16)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16)
                                            .stroke(Color.green.opacity(0.5), lineWidth: 2)
                                    )
                                }
                                
                                // Rest Time
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Rest Time")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(.gray.opacity(0.8))
                                    
                                    HStack {
                                        Button(action: { if walkDuration > 10 { walkDuration -= 5 } }) {
                                            Image(systemName: "minus.circle.fill")
                                                .font(.system(size: 28))
                                                .foregroundColor(walkDuration > 10 ? .blue : .gray.opacity(0.3))
                                        }
                                        .disabled(walkDuration <= 10)
                                        
                                        Spacer()
                                        
                                        VStack(spacing: 2) {
                                            Text("\(walkDuration)")
                                                .font(.system(size: 32, weight: .bold))
                                                .foregroundColor(.black)
                                            Text("seconds")
                                                .font(.system(size: 12))
                                                .foregroundColor(.gray)
                                        }
                                        
                                        Spacer()
                                        
                                        Button(action: { if walkDuration < 300 { walkDuration += 5 } }) {
                                            Image(systemName: "plus.circle.fill")
                                                .font(.system(size: 28))
                                                .foregroundColor(walkDuration < 300 ? .blue : .gray.opacity(0.3))
                                        }
                                        .disabled(walkDuration >= 300)
                                    }
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 16)
                                    .background(Color.white)
                                    .cornerRadius(16)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16)
                                            .stroke(Color.blue.opacity(0.5), lineWidth: 2)
                                    )
                                }
                                
                                // Rounds
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Rounds")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(.gray.opacity(0.8))
                                    
                                    HStack {
                                        Button(action: { if rounds > 1 { rounds -= 1 } }) {
                                            Image(systemName: "minus.circle.fill")
                                                .font(.system(size: 28))
                                                .foregroundColor(rounds > 1 ? .purple : .gray.opacity(0.3))
                                        }
                                        .disabled(rounds <= 1)
                                        
                                        Spacer()
                                        
                                        VStack(spacing: 2) {
                                            Text("\(rounds)")
                                                .font(.system(size: 32, weight: .bold))
                                                .foregroundColor(.black)
                                            Text("rounds")
                                                .font(.system(size: 12))
                                                .foregroundColor(.gray)
                                        }
                                        
                                        Spacer()
                                        
                                        Button(action: { if rounds < 50 { rounds += 1 } }) {
                                            Image(systemName: "plus.circle.fill")
                                                .font(.system(size: 28))
                                                .foregroundColor(rounds < 50 ? .purple : .gray.opacity(0.3))
                                        }
                                        .disabled(rounds >= 50)
                                    }
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 16)
                                    .background(Color.white)
                                    .cornerRadius(16)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16)
                                            .stroke(Color.purple.opacity(0.5), lineWidth: 2)
                                    )
                                }
                            }
                            
                            // Color Theme Selection
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Color Theme")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(.gray.opacity(0.8))
                                
                                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 16) {
                                    ForEach(colors, id: \.self) { color in
                                        Button(action: {
                                            withAnimation(.easeInOut(duration: 0.2)) {
                                                selectedColor = color
                                            }
                                        }) {
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 16)
                                                    .fill(Color(hex: color))
                                                    .frame(height: 55)
                                                    .shadow(color: selectedColor == color ? .black.opacity(0.2) : .clear, 
                                                           radius: 8, x: 0, y: 4)
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 16)
                                                            .stroke(
                                                                selectedColor == color ? Color.gray.opacity(0.8) : Color.clear,
                                                                lineWidth: 4
                                                            )
                                                    )
                                                    .scaleEffect(selectedColor == color ? 1.05 : 1.0)
                                                
                                                if selectedColor == color {
                                                    Image(systemName: "checkmark")
                                                        .font(.system(size: 24, weight: .bold))
                                                        .foregroundColor(.gray.opacity(0.8))
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        
                        // Save Button
                        Button(action: saveWorkout) {
                            Text("Save Changes")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 64)
                                .background(
                                    RoundedRectangle(cornerRadius: 20)
                                        .fill(Color.black)
                                        .shadow(color: .black.opacity(0.3), radius: 15, x: 0, y: 8)
                                )
                        }
                        .padding(.horizontal, 20)
                        .disabled(!isValid)
                        .opacity(isValid ? 1.0 : 0.5)
                        
                        // Delete button for custom workouts
                        if workout.isCustom {
                            Button(action: {
                                showingDeleteConfirmation = true
                            }) {
                                Text("Delete Workout")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.red)
                            }
                            .padding(.bottom, 30)
                        }
                    }
                    .padding(.vertical)
                }
            }
        }
        .alert("Delete Workout", isPresented: $showingDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                onDelete(workout)
                dismiss()
            }
        } message: {
            Text("Are you sure you want to delete this workout? This action cannot be undone.")
        }
    }
    
    private var isValid: Bool {
        !name.isEmpty &&
        sprintDuration >= 10 &&
        walkDuration >= 10 &&
        rounds > 0
    }
    
    private func formatDuration(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let remainingSeconds = seconds % 60
        if minutes > 0 {
            return "\(minutes):\(String(format: "%02d", remainingSeconds))"
        }
        return "\(seconds)s"
    }
    
    private func saveWorkout() {
        guard isValid else { return }
        
        var updatedWorkout = workout
        updatedWorkout.name = name
        updatedWorkout.sprintDuration = TimeInterval(sprintDuration)
        updatedWorkout.walkDuration = TimeInterval(walkDuration)
        updatedWorkout.rounds = rounds
        updatedWorkout.color = selectedColor
        
        onSave(updatedWorkout)
        dismiss()
    }
}
