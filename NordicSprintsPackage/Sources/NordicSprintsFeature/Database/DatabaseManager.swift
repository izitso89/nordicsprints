import Foundation
import SQLite3

public final class DatabaseManager: @unchecked Sendable {
    public static let shared = DatabaseManager()
    private var db: OpaquePointer?
    private let dbName = "NordicSprints.db"
    
    private init() {
        openDatabase()
        createTables()
        insertDefaultWorkouts()
    }
    
    private func openDatabase() {
        let fileURL = try! FileManager.default
            .url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
            .appendingPathComponent(dbName)
        
        if sqlite3_open(fileURL.path, &db) != SQLITE_OK {
            print("Unable to open database")
        }
    }
    
    private func createTables() {
        let createWorkoutTemplatesTable = """
            CREATE TABLE IF NOT EXISTS workout_templates (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                sprint_duration REAL NOT NULL,
                walk_duration REAL NOT NULL,
                rounds INTEGER NOT NULL,
                work_rest_ratio TEXT NOT NULL,
                target_hr_percentage REAL NOT NULL,
                recovery_hr_percentage REAL NOT NULL,
                icon TEXT NOT NULL,
                color TEXT NOT NULL,
                description TEXT,
                is_custom INTEGER NOT NULL,
                is_deleted INTEGER DEFAULT 0,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                sync_id TEXT,
                user_id TEXT
            );
        """
        
        let createWorkoutSessionsTable = """
            CREATE TABLE IF NOT EXISTS workout_sessions (
                id TEXT PRIMARY KEY,
                template_id TEXT NOT NULL,
                started_at TIMESTAMP NOT NULL,
                completed_at TIMESTAMP,
                total_duration REAL,
                rounds_completed INTEGER,
                average_heart_rate REAL,
                max_heart_rate REAL,
                calories_burned REAL,
                distance_km REAL,
                notes TEXT,
                sync_id TEXT,
                user_id TEXT,
                FOREIGN KEY (template_id) REFERENCES workout_templates(id)
            );
        """
        
        let createHeartRateDataTable = """
            CREATE TABLE IF NOT EXISTS heart_rate_data (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id TEXT NOT NULL,
                timestamp TIMESTAMP NOT NULL,
                heart_rate REAL NOT NULL,
                is_sprint_phase INTEGER NOT NULL,
                FOREIGN KEY (session_id) REFERENCES workout_sessions(id)
            );
        """
        
        let createUserSettingsTable = """
            CREATE TABLE IF NOT EXISTS user_settings (
                id INTEGER PRIMARY KEY,
                user_age INTEGER,
                max_heart_rate INTEGER,
                voice_enabled INTEGER DEFAULT 1,
                countdown_enabled INTEGER DEFAULT 1,
                haptic_enabled INTEGER DEFAULT 1,
                theme TEXT DEFAULT 'system',
                use_vitals_band INTEGER DEFAULT 0,
                show_eta_end_in_band INTEGER DEFAULT 0,
                show_eta_chips INTEGER DEFAULT 1,
                last_sync_at TIMESTAMP
            );
        """
        
        if sqlite3_exec(db, createWorkoutTemplatesTable, nil, nil, nil) != SQLITE_OK {
            print("Failed to create workout_templates table")
        }
        
        if sqlite3_exec(db, createWorkoutSessionsTable, nil, nil, nil) != SQLITE_OK {
            print("Failed to create workout_sessions table")
        }
        
        if sqlite3_exec(db, createHeartRateDataTable, nil, nil, nil) != SQLITE_OK {
            print("Failed to create heart_rate_data table")
        }
        
        if sqlite3_exec(db, createUserSettingsTable, nil, nil, nil) != SQLITE_OK {
            print("Failed to create user_settings table")
        }

        // Lightweight migrations: ensure new columns exist
        ensureColumn(table: "workout_sessions", column: "distance_km", type: "REAL")
        ensureColumn(table: "user_settings", column: "use_vitals_band", type: "INTEGER DEFAULT 0")
        ensureColumn(table: "user_settings", column: "show_eta_end_in_band", type: "INTEGER DEFAULT 0")
        ensureColumn(table: "user_settings", column: "show_eta_chips", type: "INTEGER DEFAULT 1")
        
        // Add new columns for workout types
        ensureColumn(table: "workout_templates", column: "workout_type", type: "TEXT DEFAULT 'HIIT'")
        ensureColumn(table: "workout_templates", column: "emom_duration", type: "REAL")
        ensureColumn(table: "workout_templates", column: "emom_target_reps", type: "INTEGER")
        ensureColumn(table: "workout_templates", column: "rest_between_rounds", type: "REAL DEFAULT 0")
        ensureColumn(table: "workout_templates", column: "pyramid_steps", type: "TEXT")
        ensureColumn(table: "workout_templates", column: "pyramid_include_rest", type: "INTEGER DEFAULT 1")
    }

    private func ensureColumn(table: String, column: String, type: String) {
        let checkSQL = "PRAGMA table_info(\(table))"
        var stmt: OpaquePointer?
        var exists = false
        if sqlite3_prepare_v2(db, checkSQL, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let nameC = sqlite3_column_text(stmt, 1) {
                    let name = String(cString: nameC)
                    if name == column { exists = true; break }
                }
            }
            sqlite3_finalize(stmt)
        }
        if !exists {
            let alter = "ALTER TABLE \(table) ADD COLUMN \(column) \(type)"
            _ = sqlite3_exec(db, alter, nil, nil, nil)
        }
    }
    
    private func insertDefaultWorkouts() {
        let checkQuery = "SELECT COUNT(*) FROM workout_templates WHERE is_custom = 0"
        var checkStatement: OpaquePointer?
        
        var shouldInsert = true
        if sqlite3_prepare_v2(db, checkQuery, -1, &checkStatement, nil) == SQLITE_OK {
            if sqlite3_step(checkStatement) == SQLITE_ROW {
                let count = sqlite3_column_int(checkStatement, 0)
                shouldInsert = count == 0
            }
            sqlite3_finalize(checkStatement)
        }
        
        if !shouldInsert {
            return
        }
        
        let defaultWorkouts = [
            // name, workoutType, sprintDuration, walkDuration, rounds, workRestRatio, targetHR, recoveryHR, icon, color, description, emomDuration, emomTargetReps
            ("Beginner", "HIIT", 30.0, 90.0, 6, "1:3", 0.75, 0.50, "figure.walk", "A8E6CF", "Perfect for getting started with interval training", nil, nil),
            ("Fat Burn", "HIIT", 20.0, 40.0, 8, "1:2", 0.80, 0.55, "flame", "FFDFBA", "Optimized for maximum fat burning", nil, nil),
            ("Cardio Builder", "HIIT", 30.0, 30.0, 10, "1:1", 0.85, 0.60, "heart.fill", "FFB3BA", "Build cardiovascular endurance", nil, nil),
            ("Advanced HIIT", "HIIT", 40.0, 20.0, 8, "2:1", 0.90, 0.65, "bolt.fill", "FFF2A0", "High intensity for experienced athletes", nil, nil),
            ("SIT Protocol", "HIIT", 30.0, 240.0, 4, "1:8", 0.95, 0.50, "speedometer", "B8E6B8", "Sprint Interval Training for maximum power", nil, nil),
            ("Tabata Classic", "Tabata", 20.0, 10.0, 8, "2:1", 0.90, 0.70, "flame.fill", "FFB3BA", "Classic 4-minute Tabata: 20s all-out, 10s rest × 8", nil, nil),
            ("EMOM 10", "EMOM", 40.0, 20.0, 10, "2:1", 0.80, 0.65, "clock.fill", "B3D9FF", "Every Minute on the Minute: 10 rounds", 60.0, 10),
            ("Mini Pyramid", "Pyramid", 20.0, 15.0, 9, "4:3", 0.80, 0.60, "triangle.fill", "BFAAE6", "Quick pyramid: 20-30-40-30-20 seconds", nil, nil),
            ("Power Pyramid", "Pyramid", 30.0, 20.0, 13, "3:2", 0.85, 0.60, "triangle.fill", "FFB3E6", "Build power: 30-40-50-60-50-40-30 seconds", nil, nil)
        ]
        
        for workout in defaultWorkouts {
            let insertSQL = """
                INSERT INTO workout_templates 
                (id, name, workout_type, sprint_duration, walk_duration, rounds, work_rest_ratio, 
                 target_hr_percentage, recovery_hr_percentage, icon, color, description, is_custom,
                 emom_duration, emom_target_reps)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)
            """
            
            var insertStatement: OpaquePointer?
            if sqlite3_prepare_v2(db, insertSQL, -1, &insertStatement, nil) == SQLITE_OK {
                let uuid = UUID().uuidString
                sqlite3_bind_text(insertStatement, 1, (uuid as NSString).utf8String, -1, nil)
                sqlite3_bind_text(insertStatement, 2, (workout.0 as NSString).utf8String, -1, nil)
                sqlite3_bind_text(insertStatement, 3, (workout.1 as NSString).utf8String, -1, nil)
                sqlite3_bind_double(insertStatement, 4, workout.2)
                sqlite3_bind_double(insertStatement, 5, workout.3)
                sqlite3_bind_int(insertStatement, 6, Int32(workout.4))
                sqlite3_bind_text(insertStatement, 7, (workout.5 as NSString).utf8String, -1, nil)
                sqlite3_bind_double(insertStatement, 8, workout.6)
                sqlite3_bind_double(insertStatement, 9, workout.7)
                sqlite3_bind_text(insertStatement, 10, (workout.8 as NSString).utf8String, -1, nil)
                sqlite3_bind_text(insertStatement, 11, (workout.9 as NSString).utf8String, -1, nil)
                sqlite3_bind_text(insertStatement, 12, (workout.10 as NSString).utf8String, -1, nil)
                
                // Bind EMOM-specific fields
                if let emomDuration = workout.11 as? Double {
                    sqlite3_bind_double(insertStatement, 13, emomDuration)
                } else {
                    sqlite3_bind_null(insertStatement, 13)
                }
                
                if let emomTargetReps = workout.12 as? Int {
                    sqlite3_bind_int(insertStatement, 14, Int32(emomTargetReps))
                } else {
                    sqlite3_bind_null(insertStatement, 14)
                }
                
                if sqlite3_step(insertStatement) != SQLITE_DONE {
                    print("Failed to insert default workout: \(workout.0)")
                }
                sqlite3_finalize(insertStatement)
            }
        }
    }
    
    public func getAllWorkouts() -> [WorkoutTemplate] {
        var workouts: [WorkoutTemplate] = []
        let querySQL = "SELECT id, name, workout_type, sprint_duration, walk_duration, rounds, work_rest_ratio, target_hr_percentage, recovery_hr_percentage, icon, color, description, is_custom, emom_duration, emom_target_reps, rest_between_rounds, pyramid_steps, pyramid_include_rest FROM workout_templates WHERE is_deleted = 0 ORDER BY is_custom ASC, name ASC"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, querySQL, -1, &statement, nil) == SQLITE_OK {
            while sqlite3_step(statement) == SQLITE_ROW {
                let id = String(cString: sqlite3_column_text(statement, 0))
                let name = String(cString: sqlite3_column_text(statement, 1))
                let workoutTypeStr = sqlite3_column_text(statement, 2) != nil ? String(cString: sqlite3_column_text(statement, 2)) : "HIIT"
                let workoutType = WorkoutType(rawValue: workoutTypeStr) ?? .hiit
                let sprintDuration = sqlite3_column_double(statement, 3)
                let walkDuration = sqlite3_column_double(statement, 4)
                let rounds = Int(sqlite3_column_int(statement, 5))
                let targetHR = sqlite3_column_double(statement, 7)
                let recoveryHR = sqlite3_column_double(statement, 8)
                let icon = String(cString: sqlite3_column_text(statement, 9))
                let color = String(cString: sqlite3_column_text(statement, 10))
                let description = sqlite3_column_text(statement, 11) != nil ? String(cString: sqlite3_column_text(statement, 11)) : ""
                let isCustom = sqlite3_column_int(statement, 12) == 1
                let emomDuration = sqlite3_column_type(statement, 13) != SQLITE_NULL ? sqlite3_column_double(statement, 13) : nil
                let emomTargetReps = sqlite3_column_type(statement, 14) != SQLITE_NULL ? Int(sqlite3_column_int(statement, 14)) : nil
                let restBetweenRounds = sqlite3_column_type(statement, 15) != SQLITE_NULL ? sqlite3_column_double(statement, 15) : 0
                
                // Parse pyramid steps from JSON string
                var pyramidSteps: [TimeInterval]? = nil
                if sqlite3_column_type(statement, 16) != SQLITE_NULL,
                   let stepsString = sqlite3_column_text(statement, 16) {
                    let stepsStr = String(cString: stepsString)
                    if let data = stepsStr.data(using: .utf8),
                       let steps = try? JSONDecoder().decode([TimeInterval].self, from: data) {
                        pyramidSteps = steps
                    }
                }
                
                let pyramidIncludeRest = sqlite3_column_type(statement, 17) != SQLITE_NULL ? sqlite3_column_int(statement, 17) == 1 : true
                
                // Set pyramid steps for predefined pyramid workouts
                if workoutType == .pyramid && pyramidSteps == nil {
                    if name == "Mini Pyramid" {
                        pyramidSteps = [20, 30, 40]
                    } else if name == "Power Pyramid" {
                        pyramidSteps = [30, 40, 50, 60]
                    }
                }
                
                let workout = WorkoutTemplate(
                    id: id,
                    name: name,
                    workoutType: workoutType,
                    sprintDuration: sprintDuration,
                    walkDuration: walkDuration,
                    rounds: rounds,
                    targetHeartRatePercentage: targetHR,
                    recoveryHeartRatePercentage: recoveryHR,
                    icon: icon,
                    color: color,
                    description: description,
                    isCustom: isCustom,
                    emomDuration: emomDuration,
                    emomTargetReps: emomTargetReps,
                    restBetweenRounds: restBetweenRounds,
                    pyramidSteps: pyramidSteps,
                    pyramidIncludeRest: pyramidIncludeRest
                )
                workouts.append(workout)
            }
        }
        sqlite3_finalize(statement)
        
        return workouts
    }
    
    public func saveCustomWorkout(_ workout: WorkoutTemplate) -> Bool {
        let insertSQL = """
            INSERT INTO workout_templates 
            (id, name, workout_type, sprint_duration, walk_duration, rounds, work_rest_ratio, 
             target_hr_percentage, recovery_hr_percentage, icon, color, description, is_custom,
             emom_duration, emom_target_reps, rest_between_rounds, pyramid_steps, pyramid_include_rest)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?, ?)
        """
        
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, insertSQL, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, workout.id, -1, nil)
            sqlite3_bind_text(statement, 2, workout.name, -1, nil)
            sqlite3_bind_text(statement, 3, workout.workoutType.rawValue, -1, nil)
            sqlite3_bind_double(statement, 4, workout.sprintDuration)
            sqlite3_bind_double(statement, 5, workout.walkDuration)
            sqlite3_bind_int(statement, 6, Int32(workout.rounds))
            sqlite3_bind_text(statement, 7, workout.workRestRatio, -1, nil)
            sqlite3_bind_double(statement, 8, workout.targetHeartRatePercentage)
            sqlite3_bind_double(statement, 9, workout.recoveryHeartRatePercentage)
            sqlite3_bind_text(statement, 10, workout.icon, -1, nil)
            sqlite3_bind_text(statement, 11, workout.color, -1, nil)
            sqlite3_bind_text(statement, 12, workout.description, -1, nil)
            
            if let emomDuration = workout.emomDuration {
                sqlite3_bind_double(statement, 13, emomDuration)
            } else {
                sqlite3_bind_null(statement, 13)
            }
            
            if let emomTargetReps = workout.emomTargetReps {
                sqlite3_bind_int(statement, 14, Int32(emomTargetReps))
            } else {
                sqlite3_bind_null(statement, 14)
            }
            
            sqlite3_bind_double(statement, 15, workout.restBetweenRounds)
            
            // Bind pyramid fields
            if let pyramidSteps = workout.pyramidSteps,
               let stepsData = try? JSONEncoder().encode(pyramidSteps),
               let stepsString = String(data: stepsData, encoding: .utf8) {
                sqlite3_bind_text(statement, 16, stepsString, -1, nil)
            } else {
                sqlite3_bind_null(statement, 16)
            }
            
            sqlite3_bind_int(statement, 17, workout.pyramidIncludeRest ? 1 : 0)
            
            let result = sqlite3_step(statement) == SQLITE_DONE
            sqlite3_finalize(statement)
            return result
        }
        
        return false
    }
    
    public func updateWorkout(_ workout: WorkoutTemplate) -> Bool {
        let updateSQL = """
            UPDATE workout_templates 
            SET name = ?, sprint_duration = ?, walk_duration = ?, rounds = ?, 
                work_rest_ratio = ?, target_hr_percentage = ?, recovery_hr_percentage = ?,
                icon = ?, color = ?, description = ?, updated_at = CURRENT_TIMESTAMP
            WHERE id = ?
        """
        
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, updateSQL, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, workout.name, -1, nil)
            sqlite3_bind_double(statement, 2, workout.sprintDuration)
            sqlite3_bind_double(statement, 3, workout.walkDuration)
            sqlite3_bind_int(statement, 4, Int32(workout.rounds))
            sqlite3_bind_text(statement, 5, workout.workRestRatio, -1, nil)
            sqlite3_bind_double(statement, 6, workout.targetHeartRatePercentage)
            sqlite3_bind_double(statement, 7, workout.recoveryHeartRatePercentage)
            sqlite3_bind_text(statement, 8, workout.icon, -1, nil)
            sqlite3_bind_text(statement, 9, workout.color, -1, nil)
            sqlite3_bind_text(statement, 10, workout.description, -1, nil)
            sqlite3_bind_text(statement, 11, workout.id, -1, nil)
            
            let result = sqlite3_step(statement) == SQLITE_DONE
            sqlite3_finalize(statement)
            return result
        }
        
        return false
    }
    
    public func deleteWorkout(id: String) -> Bool {
        let deleteSQL = "UPDATE workout_templates SET is_deleted = 1 WHERE id = ? AND is_custom = 1"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, deleteSQL, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, id, -1, nil)
            let result = sqlite3_step(statement) == SQLITE_DONE
            sqlite3_finalize(statement)
            return result
        }
        
        return false
    }
}
// MARK: - User Settings
public struct UserSettings: Codable {
    public var voiceEnabled: Bool
    public var countdownEnabled: Bool
    public var hapticEnabled: Bool
    public var theme: String // "system", "high_contrast"
    public var useVitalsBand: Bool
    public var showEtaChips: Bool
    public var showEtaEndInBand: Bool
}

public extension DatabaseManager {
    func getUserSettings() -> UserSettings {
        let query = "SELECT voice_enabled, countdown_enabled, haptic_enabled, theme, use_vitals_band, show_eta_chips, show_eta_end_in_band FROM user_settings WHERE id = 1"
        var statement: OpaquePointer?
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            defer { sqlite3_finalize(statement) }
            if sqlite3_step(statement) == SQLITE_ROW {
                let voice = sqlite3_column_int(statement, 0) == 1
                let countdown = sqlite3_column_int(statement, 1) == 1
                let haptic = sqlite3_column_int(statement, 2) == 1
                let theme = String(cString: sqlite3_column_text(statement, 3))
                let useBand = sqlite3_column_int(statement, 4) == 1
                let showEta = sqlite3_column_int(statement, 5) == 1
                let showEtaEnd = sqlite3_column_int(statement, 6) == 1
                return UserSettings(voiceEnabled: voice, countdownEnabled: countdown, hapticEnabled: haptic, theme: theme, useVitalsBand: useBand, showEtaChips: showEta, showEtaEndInBand: showEtaEnd)
            }
        }
        // Create defaults if not present
        let defaults = UserSettings(voiceEnabled: true, countdownEnabled: true, hapticEnabled: true, theme: "system", useVitalsBand: false, showEtaChips: true, showEtaEndInBand: false)
        _ = saveUserSettings(defaults)
        return defaults
    }

    func saveUserSettings(_ settings: UserSettings) -> Bool {
        let upsert = """
            INSERT INTO user_settings (id, voice_enabled, countdown_enabled, haptic_enabled, theme, use_vitals_band, show_eta_chips, show_eta_end_in_band, last_sync_at)
            VALUES (1, ?, ?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP)
            ON CONFLICT(id) DO UPDATE SET 
                voice_enabled = excluded.voice_enabled,
                countdown_enabled = excluded.countdown_enabled,
                haptic_enabled = excluded.haptic_enabled,
                theme = excluded.theme,
                use_vitals_band = excluded.use_vitals_band,
                show_eta_chips = excluded.show_eta_chips,
                show_eta_end_in_band = excluded.show_eta_end_in_band,
                last_sync_at = CURRENT_TIMESTAMP
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, upsert, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int(stmt, 1, settings.voiceEnabled ? 1 : 0)
            sqlite3_bind_int(stmt, 2, settings.countdownEnabled ? 1 : 0)
            sqlite3_bind_int(stmt, 3, settings.hapticEnabled ? 1 : 0)
            sqlite3_bind_text(stmt, 4, settings.theme, -1, nil)
            sqlite3_bind_int(stmt, 5, settings.useVitalsBand ? 1 : 0)
            sqlite3_bind_int(stmt, 6, settings.showEtaChips ? 1 : 0)
            sqlite3_bind_int(stmt, 7, settings.showEtaEndInBand ? 1 : 0)
            let ok = sqlite3_step(stmt) == SQLITE_DONE
            sqlite3_finalize(stmt)
            return ok
        }
        return false
    }

    // MARK: - Workout Sessions
    func insertWorkoutSession(
        templateId: String,
        startedAt: Date,
        completedAt: Date,
        totalDuration: Double,
        roundsCompleted: Int,
        averageHeartRate: Double?,
        maxHeartRate: Double?,
        caloriesBurned: Double?,
        distanceKm: Double?,
        notes: String? = nil
    ) -> Bool {
        let sql = """
            INSERT INTO workout_sessions (
                id, template_id, started_at, completed_at, total_duration, rounds_completed,
                average_heart_rate, max_heart_rate, calories_burned, distance_km, notes
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            let id = UUID().uuidString
            sqlite3_bind_text(stmt, 1, id, -1, nil)
            sqlite3_bind_text(stmt, 2, templateId, -1, nil)
            let formatter = ISO8601DateFormatter()
            sqlite3_bind_text(stmt, 3, formatter.string(from: startedAt), -1, nil)
            sqlite3_bind_text(stmt, 4, formatter.string(from: completedAt), -1, nil)
            sqlite3_bind_double(stmt, 5, totalDuration)
            sqlite3_bind_int(stmt, 6, Int32(roundsCompleted))
            if let avg = averageHeartRate { sqlite3_bind_double(stmt, 7, avg) } else { sqlite3_bind_null(stmt, 7) }
            if let max = maxHeartRate { sqlite3_bind_double(stmt, 8, max) } else { sqlite3_bind_null(stmt, 8) }
            if let kcal = caloriesBurned { sqlite3_bind_double(stmt, 9, kcal) } else { sqlite3_bind_null(stmt, 9) }
            if let dist = distanceKm { sqlite3_bind_double(stmt, 10, dist) } else { sqlite3_bind_null(stmt, 10) }
            if let n = notes { sqlite3_bind_text(stmt, 11, n, -1, nil) } else { sqlite3_bind_null(stmt, 11) }
            let ok = sqlite3_step(stmt) == SQLITE_DONE
            sqlite3_finalize(stmt)
            return ok
        }
        return false
    }
}
