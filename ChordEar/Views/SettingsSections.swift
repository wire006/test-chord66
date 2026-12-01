import SwiftUI

// MARK: - プリセット

struct PresetSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Section {
            ForEach(Preset.all) { preset in
                Button {
                    preset.apply(to: &store.settings)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.title)
                                .foregroundStyle(.primary)
                            Text(preset.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if preset.matches(store.settings) {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }
            }
        } header: {
            Text("練習ステップ")
        } footer: {
            Text("種類の聞き分けから始めて、慣れたらルート当てに進みます。下の項目で自由に組み合わせることもできます。")
        }
    }
}

// MARK: - コードの種類

struct QualitySections: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        ForEach(QualityGroup.allCases) { group in
            Section(group.title) {
                ForEach(ChordQuality.allCases.filter { $0.group == group }) { quality in
                    Toggle(isOn: binding(for: quality)) {
                        HStack(spacing: 12) {
                            Text("C" + quality.symbol)
                                .font(.body.monospaced().weight(.semibold))
                                .frame(minWidth: 64, alignment: .leading)
                            Text(quality.japaneseName)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func binding(for quality: ChordQuality) -> Binding<Bool> {
        Binding {
            store.settings.qualities.contains(quality)
        } set: { isOn in
            if isOn {
                store.settings.qualities.insert(quality)
            } else {
                store.settings.qualities.remove(quality)
            }
        }
    }
}

// MARK: - ルート

struct RootSection: View {
    @EnvironmentObject private var store: SettingsStore

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)

    var body: some View {
        Section {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(PitchClass.allCases) { root in
                    let selected = store.settings.roots.contains(root)
                    Text(root.symbol)
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selected ? Color.accentColor : Color(.secondarySystemFill))
                        )
                        .foregroundStyle(selected ? Color.white : Color.primary)
                        .contentShape(Rectangle())
                        .onTapGesture { toggle(root) }
                        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                }
            }
            .padding(.vertical, 4)

            HStack {
                Button("全キー") { store.settings.roots = Set(PitchClass.allCases) }
                Button("Cのみ") { store.settings.roots = [.c] }
                Spacer()
                Button("クリア") { store.settings.roots = [] }
            }
            .buttonStyle(.bordered)
        } header: {
            Text("ルート")
        } footer: {
            Text("種類の聞き分けだけを練習するときは「Cのみ」、ルートに惑わされずに聞き分ける練習は「全キー」がおすすめです。")
        }
    }

    private func toggle(_ root: PitchClass) {
        if store.settings.roots.contains(root) {
            store.settings.roots.remove(root)
        } else {
            store.settings.roots.insert(root)
        }
    }
}

// MARK: - 読み上げ

struct AnnounceSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Section {
            Picker("読み上げ", selection: $store.settings.announce) {
                ForEach(AnnounceStyle.allCases) { style in
                    Text(style.label).tag(style)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("答えの読み上げ")
        } footer: {
            Text(store.settings.announce.example)
        }
    }
}

// MARK: - 鳴らし方

struct PlaybackSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Section("鳴らし方") {
            Stepper("鳴らす回数: \(store.settings.repeatCount)回", value: $store.settings.repeatCount, in: 1...5)
            Picker("パターン", selection: $store.settings.pattern) {
                ForEach(PlayPattern.allCases) { pattern in
                    Text(pattern.label).tag(pattern)
                }
            }
            Toggle("転回形をランダムにする", isOn: $store.settings.randomInversion)
            Toggle("ルートをベースで鳴らす", isOn: $store.settings.includeBass)
            Toggle("答えの後にもう一度鳴らす", isOn: $store.settings.replayAfterAnswer)
        }
    }
}

// MARK: - タイミング・問題数

struct TimingSection: View {
    @EnvironmentObject private var store: SettingsStore

    private let counts = [10, 20, 30, 50, 100, 0]

    var body: some View {
        Section {
            SliderRow(title: "和音の長さ", value: $store.settings.chordDuration, range: 0.8...3.0, step: 0.1, format: seconds)
            SliderRow(title: "和音と和音の間", value: $store.settings.gapBetweenRepeats, range: 0.0...3.0, step: 0.1, format: seconds)
            SliderRow(title: "考える時間", value: $store.settings.thinkTime, range: 0.5...6.0, step: 0.5, format: seconds)
            SliderRow(title: "答えの後の間", value: $store.settings.gapAfterAnswer, range: 0.5...5.0, step: 0.5, format: seconds)
            Picker("問題数", selection: $store.settings.questionCount) {
                ForEach(counts, id: \.self) { count in
                    Text(count == 0 ? "無制限" : "\(count)問").tag(count)
                }
            }
        } header: {
            Text("タイミング・問題数")
        } footer: {
            Text("「和音と和音の間」は、同じ和音を繰り返すときの無音の長さです。1問あたり 約\(Int(store.settings.estimatedSecondsPerQuestion.rounded()))秒")
        }
    }

    private func seconds(_ value: Double) -> String {
        String(format: "%.1f秒", value)
    }
}

// MARK: - 音声

struct VoiceSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Section {
            SliderRow(title: "読み上げの速さ", value: $store.settings.speechRate, range: 0.3...0.6, step: 0.05) {
                String(format: "%.2f", $0)
            }
            SliderRow(title: "和音の音量", value: $store.settings.chordVolume, range: 0.1...1.0, step: 0.05, format: percent)
            SliderRow(title: "声の音量", value: $store.settings.voiceVolume, range: 0.1...1.0, step: 0.05, format: percent)
        } header: {
            Text("音声")
        } footer: {
            Text("iPhoneの「設定 > アクセシビリティ > 読み上げコンテンツ > 声 > 英語」で高品質な音声(拡張・プレミアム)をダウンロードすると、自動的にそちらが使われます。")
        }
    }

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}

// MARK: - クレジット

struct CreditSection: View {
    var body: some View {
        Section("クレジット") {
            VStack(alignment: .leading, spacing: 4) {
                Text("ピアノ音源: Salamander Grand Piano")
                Text("© Alexander Holm / CC BY 3.0")
                    .foregroundStyle(.secondary)
                Text("短3度ごとのサンプルをモノラル化・短く加工して使用")
                    .foregroundStyle(.secondary)
            }
            .font(.footnote)
            Link("ライセンス(CC BY 3.0)", destination: URL(string: "https://creativecommons.org/licenses/by/3.0/")!)
                .font(.footnote)
        }
    }
}

// MARK: - 共通部品

struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(format(value))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range, step: step)
        }
    }
}
