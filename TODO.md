# NordicSprints Enhancement Roadmap

## Phase 1: Core Enhancements (Priority 1 - Immediate)

### 🏃‍♂️ Enhanced Workout Types
- [ ] **Tabata Mode** - 20s work/10s rest × 8 rounds with specific UI
  - [ ] Create TabataTimerView with fixed intervals
  - [ ] Add Tabata-specific countdown visualization
  - [ ] Include total time display (4 minutes)
  
- [ ] **EMOM Mode** - Every Minute on the Minute
  - [ ] Add rep counter interface
  - [ ] Implement minute-based timer reset
  - [ ] Show remaining time in current minute
  
- [ ] **Pyramid Intervals** - Progressive duration changes
  - [ ] Support increasing/decreasing/both patterns
  - [ ] Visual pyramid display showing current position
  - [ ] Customizable increment steps (5s, 10s, 15s, etc.)
  
- [ ] **Circuit Training** - Multiple exercises in sequence
  - [ ] Exercise name display and management
  - [ ] Exercise-specific durations
  - [ ] Visual exercise queue/list
  
- [ ] **Warmup/Cooldown Phases** 
  - [ ] Optional pre-workout warmup timer
  - [ ] Optional post-workout cooldown timer
  - [ ] Different visual styling for these phases

### ⏱️ Advanced Timer Features
- [ ] **Countdown Beeps** 
  - [ ] Audio cues in final 3 seconds
  - [ ] Customizable beep volume and tone
  - [ ] Option to disable/enable
  
- [ ] **Half-Time Alerts**
  - [ ] Notification at 50% interval completion
  - [ ] Visual and audio indication
  - [ ] Customizable alert style
  
- [ ] **Multi-Stage Workouts**
  - [ ] Chain different workout types together
  - [ ] Transition screens between stages
  - [ ] Total workout progress indicator
  
- [ ] **Auto-Pause Detection**
  - [ ] Pause when no movement detected (CoreMotion)
  - [ ] Pause when HR drops below threshold
  - [ ] Configurable sensitivity
  
- [ ] **Exercise Name Callouts**
  - [ ] Announce next exercise 5 seconds early
  - [ ] Text-to-speech integration
  - [ ] Visual preview of next exercise
  
- [ ] **Configurable Rest Between Rounds**
  - [ ] Different rest duration after each round
  - [ ] Progressive rest (shorter/longer each round)
  - [ ] Skip rest option

### 📅 Calendar & History View
- [ ] **Monthly Calendar View**
  - [ ] Visual grid showing completed workouts
  - [ ] Color coding by workout type
  - [ ] Mini stats on each day
  
- [ ] **Workout Streaks**
  - [ ] Track consecutive workout days
  - [ ] Streak badges and milestones
  - [ ] Rest day tracking
  
- [ ] **Quick Stats Dashboard**
  - [ ] Daily summary (time, calories, sessions)
  - [ ] Weekly summary with graphs
  - [ ] Monthly trends and totals
  
- [ ] **Workout Detail View**
  - [ ] Tap calendar day to see full details
  - [ ] Heart rate graph
  - [ ] Round-by-round breakdown
  
- [ ] **Export Calendar Data**
  - [ ] Share monthly progress as image
  - [ ] Export to CSV for analysis
  - [ ] Integration with Apple Health monthly view

## Phase 2: Supporting Features (Priority 2 - Next Sprint)

### 📱 Platform Features
- [ ] **Home Screen Widget**
  - [ ] Quick start for favorite workouts
  - [ ] Today's workout reminder
  - [ ] Streak counter display
  
- [ ] **Workout Templates Library**
  - [ ] Expand preset workouts (10+ templates)
  - [ ] Categories: Beginner, Intermediate, Advanced
  - [ ] Workout of the day suggestion
  
- [ ] **Heart Rate Zone Analysis**
  - [ ] Time in each zone per workout
  - [ ] Zone distribution graphs
  - [ ] Optimal zone recommendations

- [ ] **Personal Records**
  - [ ] Track best performances
  - [ ] PR notifications during workouts
  - [ ] Historical PR progression
  
- [ ] **Basic Apple Watch App**
  - [ ] Standalone workout capability
  - [ ] Sync with iPhone app
  - [ ] Wrist-based controls

## Phase 3: Nice-to-Have (Priority 3 - Future)

### 🎵 Advanced Features
- [ ] Music Integration (Spotify/Apple Music API)
- [ ] Social Sharing (workout results to social media)
- [ ] Advanced Analytics (VO2 max estimation, fitness trends)
- [ ] Multiple Voice Packs (different trainer voices)
- [ ] iCloud Sync (cross-device synchronization)
- [ ] Siri Shortcuts ("Start my morning HIIT")
- [ ] Live Activities / Dynamic Island support
- [ ] iPad-optimized layout

## 🐛 Known Bugs to Fix (Priority 0 - Before Enhancements)
- [ ] Text labels overlapping with circle on some devices
- [ ] Button layout issues on smaller screens
- [ ] Countdown animation smoothness
- [ ] Memory leaks in timer
- [ ] HealthKit permissions on iPad

## 📝 Technical Debt
- [ ] Migrate to SwiftData from SQLite
- [ ] Add comprehensive unit tests
- [ ] Implement proper error handling
- [ ] Add accessibility labels throughout
- [ ] Performance optimization for older devices
- [ ] Code documentation

## 🎯 Success Metrics
- App Store rating > 4.5 stars
- Daily active users > 1000
- Workout completion rate > 80%
- User retention (30 day) > 40%
- Average workouts per week > 3

---

*Last Updated: [Current Date]*
*Version: 1.0.0*