import SwiftUI

public struct HomeView: View {
    @State private var workouts: [WorkoutTemplate] = []
    @State private var selectedWorkout: WorkoutTemplate?
    @State private var showingCustomWorkout = false
    @State private var workoutToEdit: WorkoutTemplate?
    @State private var navigationPath = NavigationPath()
    
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.verticalSizeClass) var verticalSizeClass
    
    var columns: [GridItem] {
        let isLandscape = verticalSizeClass == .compact
        let isIPad = UIDevice.current.userInterfaceIdiom == .pad
        
        if isIPad {
            return Array(repeating: GridItem(.flexible()), count: isLandscape ? 4 : 3)
        } else {
            return Array(repeating: GridItem(.flexible()), count: isLandscape ? 3 : 2)
        }
    }
    
    public var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                // Background gradient
                LinearGradient(
                    colors: [
                        Color(red: 0.95, green: 0.95, blue: 0.97),
                        Color.white
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        // Header section
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Nordic Sprints")
                                .font(.system(size: 42, weight: .black, design: .default))
                                .foregroundColor(.primary)
                                .tracking(-1)
                            
                            Text("Choose Your Workout")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal)
                        .padding(.top, 20)
                        
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(workouts) { workout in
                                WorkoutCardWithMenu(
                                    workout: workout,
                                    onTap: {
                                        navigationPath.append(workout)
                                    },
                                    onEdit: {
                                        workoutToEdit = workout
                                    },
                                    onDelete: {
                                        deleteWorkout(workout)
                                    }
                                )
                            }
                            
                            Button(action: {
                                showingCustomWorkout = true
                            }) {
                                VStack(spacing: 16) {
                                    ZStack {
                                        Circle()
                                            .fill(Color.blue.opacity(0.1))
                                            .frame(width: 60, height: 60)
                                        
                                        Image(systemName: "plus")
                                            .font(.system(size: 28, weight: .semibold))
                                            .foregroundColor(.blue)
                                    }
                                    
                                    Text("Custom")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundColor(.primary)
                                    
                                    Text("Create your own")
                                        .font(.system(size: 14))
                                        .foregroundColor(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 180)
                                .background(
                                    RoundedRectangle(cornerRadius: 20)
                                        .fill(Color.white)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 20)
                                                .stroke(style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
                                                .foregroundColor(.blue.opacity(0.3))
                                        )
                                )
                                .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 5)
                            }
                            .buttonStyle(ScaleButtonStyle())
                        }
                        .padding(.horizontal)
                        
                        Spacer(minLength: 30)
                    }
                    .padding(.vertical)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingSettings = true }) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.primary)
                    }
                }
            }
            .onAppear {
                loadWorkouts()
            }
            .sheet(isPresented: $showingCustomWorkout) {
                CustomWorkoutView { newWorkout in
                    if DatabaseManager.shared.saveCustomWorkout(newWorkout) {
                        loadWorkouts()
                    }
                }
            }
            .sheet(item: $workoutToEdit) { workout in
                EditWorkoutView(
                    workout: workout,
                    onSave: { updatedWorkout in
                        if DatabaseManager.shared.updateWorkout(updatedWorkout) {
                            loadWorkouts()
                        }
                    },
                    onDelete: { workout in
                        if DatabaseManager.shared.deleteWorkout(id: workout.id) {
                            loadWorkouts()
                        }
                    }
                )
            }
            .navigationDestination(for: WorkoutTemplate.self) { workout in
                WorkoutRouterView(workout: workout)
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView { _ in }
            }
        }
    }
    
    private func loadWorkouts() {
        workouts = DatabaseManager.shared.getAllWorkouts()
    }
    
    private func deleteWorkout(_ workout: WorkoutTemplate) {
        if DatabaseManager.shared.deleteWorkout(id: workout.id) {
            loadWorkouts()
        }
    }
    
    public init() {}
    @State private var showingSettings = false
}

struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct WorkoutCardWithMenu: View {
    let workout: WorkoutTemplate
    let onTap: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var showingDeleteConfirmation = false
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Main card button
            Button(action: onTap) {
                WorkoutCard(workout: workout)
            }
            .buttonStyle(ScaleButtonStyle())
            
            // Three dots menu with edit and delete actions
            Menu {
                Button("Edit", action: onEdit)
                Button("Delete", role: .destructive) {
                    showingDeleteConfirmation = true
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.gray)
                    .frame(width: 30, height: 30)
                    .background(
                        Circle()
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                    )
            }
            .offset(x: -8, y: 8)
        }
        .alert("Delete Workout", isPresented: $showingDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                onDelete()
            }
        } message: {
            Text("Are you sure you want to delete this workout?")
        }
    }
}

struct WorkoutCard: View {
    let workout: WorkoutTemplate
    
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
    
    // Define pastel colors for workout cards
    private var cardColor: Color {
        // First check if workout has a hex color value
        if workout.color.count == 6 && workout.color.range(of: "^[0-9A-Fa-f]{6}$", options: .regularExpression) != nil {
            return Color(hex: workout.color)
        }
        
        // Map color names to hex values
        if let hexColor = colorMap[workout.color] {
            return Color(hex: hexColor)
        }
        
        // Fallback based on workout names for default workouts
        switch workout.name {
        case "Beginner":
            return Color(hex: "A8E6CF") // Mint
        case "Fat Burn":
            return Color(hex: "FFDFBA") // Peach
        case "Cardio Builder":
            return Color(hex: "FFB3BA") // Pink
        case "Advanced HIIT":
            return Color(hex: "FFF2A0") // Butter
        case "SIT Protocol":
            return Color(hex: "B8E6B8") // Sage
        case "Tabata":
            return Color(hex: "FFB3E6") // Rose
        default:
            return Color(hex: "D4D4AA") // Sand
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Main content area
            VStack(alignment: .center, spacing: 12) {
                // Icon or custom indicator
                if workout.isCustom {
                    Text("CUSTOM")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.blue)
                        .cornerRadius(6)
                } else {
                    Image(systemName: workout.icon)
                        .font(.system(size: 32))
                        .foregroundColor(.gray.opacity(0.8))
                }
                
                Text(workout.name)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.black.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                
                // Workout details
                VStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 8, height: 8)
                        Text("Work")
                            .font(.system(size: 12, weight: .medium))
                        Text("\(Int(workout.sprintDuration))s")
                            .font(.system(size: 12, weight: .bold))
                    }
                    
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 8, height: 8)
                        Text("Rest")
                            .font(.system(size: 12, weight: .medium))
                        Text("\(Int(workout.walkDuration))s")
                            .font(.system(size: 12, weight: .bold))
                    }
                    
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.purple)
                            .frame(width: 8, height: 8)
                        Text("Rounds")
                            .font(.system(size: 12, weight: .medium))
                        Text("\(workout.rounds)")
                            .font(.system(size: 12, weight: .bold))
                    }
                }
                .foregroundColor(.black.opacity(0.7))
            }
            .padding()
            .frame(maxWidth: .infinity)
            .frame(height: 180)
            .background(cardColor)
            .cornerRadius(20)
            .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        }
    }
}
