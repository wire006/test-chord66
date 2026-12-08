import SwiftUI

/// 画面上部の再生パネル。
struct PlayerPanel: View {
    @EnvironmentObject private var store: SettingsStore
    @EnvironmentObject private var engine: TrainingEngine

    var body: some View {
        VStack(spacing: 14) {
            switch engine.state {
            case .idle, .finished:
                idleView
            case .preparing:
                ProgressView("準備中…")
                    .padding(.vertical, 24)
            case .playing, .paused:
                playingView
            }

            if let message = engine.errorMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    // MARK: - 停止中

    private var idleView: some View {
        VStack(spacing: 12) {
            if engine.state == .finished {
                Text("おつかれさまでした!(\(engine.completedCount)問)")
                    .font(.headline)
            }
            Text(summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                engine.start(with: store.settings)
            } label: {
                Label("スタート", systemImage: "play.fill")
                    .font(.title3.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!store.settings.isValid)

            if let message = store.settings.validationMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }

    private var summary: String {
        let s = store.settings
        let count = s.questionCount > 0 ? "\(s.questionCount)問" : "無制限"
        var text = "モード: \(s.mode.label)\n"
        switch s.mode {
        case .chordQuality:
            let qualities = s.qualities.sorted().map { "C" + $0.symbol }.joined(separator: " / ")
            let roots = s.roots.count == PitchClass.allCases.count
                ? "全12キー"
                : s.roots.sorted().map(\.symbol).joined(separator: ", ")
            text += "種類: \(qualities)\nルート: \(roots)\n読み上げ: \(s.announce.label)"
        case .interval:
            let intervals = s.intervals.sorted().map(\.symbol).joined(separator: " / ")
            let directions = s.intervalDirections.sorted().map(\.label).joined(separator: "・")
            text += "音程: \(intervals)\n鳴らし方: \(directions)"
            if s.intervalFixFirstNote {
                text += "\n最初の音: \(s.intervalFirstNote.symbol)(固定)"
            }
        case .scaleDegree:
            let degrees = s.scaleDegrees.sorted().map { "\($0.rawValue)" }.joined(separator: " / ")
            text += "音: \(degrees)(キーは毎問変化)"
        case .diatonicChord:
            let degrees = s.diatonicDegrees.sorted()
                .map { $0.roman + $0.diatonicQuality(seventh: s.diatonicSevenths).symbol }
                .joined(separator: " / ")
            text += "和音: \(degrees)(キーは毎問変化)"
        case .progression:
            switch s.progressionSource {
            case .curated:
                let names = ChordProgression.all.filter { s.progressions.contains($0.id) }.map(\.name)
                text += "進行: \(names.count)種類(\(names.prefix(3).joined(separator: "・"))\(names.count > 3 ? "…" : ""))"
                text += "\n答え: \(s.progressionAnnounce.label)"
            case .random:
                let degrees = s.progressionRandomDegrees.sorted()
                    .map { ProgressionChord($0, $0.diatonicQuality(seventh: s.progressionRandomSevenths)).symbol }
                    .joined(separator: " / ")
                text += "ランダム進行(\(s.progressionRandomLength)和音): \(degrees)"
            }
            text += "\nキーは毎問変化"
        }
        text += "\n\(count)"
        if s.questionCount > 0 {
            let minutes = s.estimatedSecondsPerQuestion * Double(s.questionCount) / 60
            text += "(約\(Int(minutes.rounded(.up)))分)"
        }
        return text
    }

    // MARK: - 再生中

    private var playingView: some View {
        VStack(spacing: 12) {
            Text(progressText)
                .font(.headline)
                .monospacedDigit()

            VStack(spacing: 4) {
                if let question = engine.currentQuestion, engine.answerRevealed {
                    Text(question.answer.title)
                        .font(.system(size: 60, weight: .bold, design: .rounded))
                        .lineLimit(2)
                        .minimumScaleFactor(0.3)
                        .multilineTextAlignment(.center)
                    Text(question.answer.detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("?")
                        .font(.system(size: 60, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text("聞いて考えよう")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 110)

            HStack(spacing: 12) {
                Button {
                    engine.togglePlayPause()
                } label: {
                    Image(systemName: engine.state == .playing ? "pause.fill" : "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    engine.skip()
                } label: {
                    Image(systemName: "forward.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button(role: .destructive) {
                    engine.stop()
                } label: {
                    Image(systemName: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
            .font(.title2)

            Text("画面をロックしても再生は続きます。ロック画面やイヤホンからも一時停止・次へ操作ができます。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var progressText: String {
        guard let question = engine.currentQuestion else { return "" }
        if let total = engine.totalCount {
            return "第 \(question.number) 問 / \(total)"
        }
        return "第 \(question.number) 問"
    }
}
