import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: SettingsStore
    @EnvironmentObject private var engine: TrainingEngine

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PlayerPanel()
                }
                Group {
                    ModeSection()
                    PresetSection()
                    switch store.settings.mode {
                    case .chordQuality:
                        QualitySections()
                        RootSection()
                        AnnounceSection()
                    case .interval:
                        IntervalSection()
                    case .scaleDegree:
                        ScaleDegreeSection()
                    case .diatonicChord:
                        DiatonicSection()
                    case .progression:
                        ProgressionSection()
                    }
                    PlaybackSection()
                    TimingSection()
                    VoiceSection()
                }
                .disabled(engine.isActive)

                CreditSection()
            }
            .navigationTitle("コード耳トレ")
        }
    }
}
