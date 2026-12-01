import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var engine: TrainingEngine

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PlayerPanel()
                }
                Group {
                    PresetSection()
                    QualitySections()
                    RootSection()
                    AnnounceSection()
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
