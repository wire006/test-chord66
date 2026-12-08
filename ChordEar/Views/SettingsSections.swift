import SwiftUI

extension SettingsStore {
    /// 集合型の設定に、ある値が含まれるかを切り替える Binding。
    func membership<T: Hashable>(_ keyPath: WritableKeyPath<TrainingSettings, Set<T>>, _ value: T) -> Binding<Bool> {
        Binding {
            self.settings[keyPath: keyPath].contains(value)
        } set: { isOn in
            if isOn {
                self.settings[keyPath: keyPath].insert(value)
            } else {
                self.settings[keyPath: keyPath].remove(value)
            }
        }
    }
}

// MARK: - モード

struct ModeSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Section {
            Picker("モード", selection: $store.settings.mode) {
                ForEach(TrainingMode.allCases) { mode in
                    Text(mode.shortLabel).tag(mode)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("練習モード")
        } footer: {
            Text(store.settings.mode.explanation)
        }
    }
}

// MARK: - プリセット

struct PresetSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Section {
            ForEach(Preset.presets(for: store.settings.mode)) { preset in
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
            Text("上から順に進めるのがおすすめです。下の項目で自由に組み合わせることもできます。")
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

// MARK: - A: 音程

struct IntervalSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Section("出題する音程") {
            ForEach(IntervalKind.allCases) { kind in
                Toggle(isOn: store.membership(\.intervals, kind)) {
                    HStack(spacing: 12) {
                        Text(kind.symbol)
                            .font(.body.monospaced().weight(.semibold))
                            .frame(minWidth: 40, alignment: .leading)
                        Text(kind.japaneseName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        Section {
            ForEach(IntervalDirection.allCases) { direction in
                Toggle(direction.label, isOn: store.membership(\.intervalDirections, direction))
            }
        } header: {
            Text("音程の鳴らし方")
        } footer: {
            Text("上行: 低い音→高い音 / 下行: 高い音→低い音 / 同時: 2音を一緒に鳴らす。複数選ぶと毎問ランダムになります。")
        }
        Section {
            Toggle("最初の音を固定する", isOn: $store.settings.intervalFixFirstNote)
            if store.settings.intervalFixFirstNote {
                Picker("最初の音", selection: $store.settings.intervalFirstNote) {
                    ForEach(PitchClass.allCases) { pitchClass in
                        Text(pitchClass.symbol).tag(pitchClass)
                    }
                }
            }
        } header: {
            Text("最初の音")
        } footer: {
            Text("固定すると、いつも同じ音を基準に2つ目の音を聞き取る練習になります。オフのときは毎問ランダムです。同時に鳴らす場合は低い音を固定します。")
        }
    }
}

// MARK: - B: 階名

struct ScaleDegreeSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Section {
            ForEach(ScaleDegree.allCases) { degree in
                Toggle(isOn: store.membership(\.scaleDegrees, degree)) {
                    HStack(spacing: 12) {
                        Text("\(degree.rawValue)")
                            .font(.body.monospaced().weight(.semibold))
                            .frame(minWidth: 24, alignment: .leading)
                        Text(degree.solfege)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("出題する音(長調)")
        } footer: {
            Text("答えは “one” 〜 “seven” で読み上げます。")
        }
    }
}

// MARK: - C: ディグリー

struct DiatonicSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Section {
            ForEach(ScaleDegree.allCases) { degree in
                let quality = degree.diatonicQuality(seventh: store.settings.diatonicSevenths)
                Toggle(isOn: store.membership(\.diatonicDegrees, degree)) {
                    HStack(spacing: 12) {
                        Text(degree.roman + quality.symbol)
                            .font(.body.monospaced().weight(.semibold))
                            .frame(minWidth: 88, alignment: .leading)
                        Text("キーCなら " + MajorKey(tonic: .c).noteName(of: degree) + quality.symbol)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Toggle("四和音(セブンス)にする", isOn: $store.settings.diatonicSevenths)
        } header: {
            Text("出題する和音(長調)")
        } footer: {
            Text("答えは “four”、“two minor”、“five seven” のように読み上げます。")
        }
    }
}

// MARK: - コード進行

struct ProgressionSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Section {
            Picker("出題方式", selection: $store.settings.progressionSource) {
                ForEach(ProgressionSource.allCases) { source in
                    Text(source.label).tag(source)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("出題方式")
        } footer: {
            Text(store.settings.progressionSource == .curated
                 ? "名前の付いた定番の進行から出題します。"
                 : "選んだ和音を並べて、進行をランダムに作ります。")
        }

        switch store.settings.progressionSource {
        case .curated:
            Section {
                Picker("答えの読み上げ", selection: $store.settings.progressionAnnounce) {
                    ForEach(ProgressionAnnounce.allCases) { style in
                        Text(style.label).tag(style)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("答えの読み上げ")
            } footer: {
                Text(store.settings.progressionAnnounce.example
                     + (store.settings.progressionAnnounce == .name
                        ? "。日本語の音声で読み上げます。画面には度数とコード名も表示されます。"
                        : "。画面には進行名も表示されます。"))
            }
            ForEach(ProgressionCategory.allCases) { category in
                Section(category.title) {
                    ForEach(ChordProgression.all.filter { $0.category == category }) { progression in
                        Toggle(isOn: store.membership(\.progressions, progression.id)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(progression.name)
                                Text(progression.symbol)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        case .random:
            Section {
                ForEach(ScaleDegree.allCases) { degree in
                    let chord = ProgressionChord(degree, degree.diatonicQuality(seventh: store.settings.progressionRandomSevenths))
                    Toggle(isOn: store.membership(\.progressionRandomDegrees, degree)) {
                        Text(chord.symbol)
                            .font(.body.monospaced().weight(.semibold))
                    }
                }
                Toggle("四和音(セブンス)にする", isOn: $store.settings.progressionRandomSevenths)
                Stepper("和音の数: \(store.settings.progressionRandomLength)", value: $store.settings.progressionRandomLength, in: 2...8)
            } header: {
                Text("進行に使う和音(長調)")
            } footer: {
                Text("同じ和音が続かないように並べます。")
            }
        }
    }
}

// MARK: - 鳴らし方

struct PlaybackSection: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        if store.settings.mode == .progression {
            Section {
                Stepper("進行を鳴らす回数: \(store.settings.progressionRepeatCount)回", value: $store.settings.progressionRepeatCount, in: 1...4)
                Toggle("答え合わせ再生", isOn: $store.settings.progressionAnswerReplay)
            } header: {
                Text("鳴らし方")
            } footer: {
                Text("答え合わせ再生: 答えの後にもう一度進行を鳴らし、和音に合わせて “one”…“five”… と度数を読み上げます。")
            }
        } else {
            standardSection
        }
    }

    private var standardSection: some View {
        Section("鳴らし方") {
            Stepper("鳴らす回数: \(store.settings.repeatCount)回", value: $store.settings.repeatCount, in: 1...5)
            if store.settings.usesChordVoicing {
                Picker("パターン", selection: $store.settings.pattern) {
                    ForEach(PlayPattern.allCases) { pattern in
                        Text(pattern.label).tag(pattern)
                    }
                }
                Toggle("転回形をランダムにする", isOn: $store.settings.randomInversion)
                Toggle("ルートをベースで鳴らす", isOn: $store.settings.includeBass)
            }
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
            if store.settings.mode == .progression {
                SliderRow(title: "1和音の長さ", value: $store.settings.progressionChordDuration, range: 0.5...2.0, step: 0.1, format: seconds)
            } else {
                SliderRow(title: "\(unit)の長さ", value: $store.settings.chordDuration, range: 0.8...3.0, step: 0.1, format: seconds)
            }
            SliderRow(title: gapTitle, value: $store.settings.gapBetweenRepeats, range: 0.0...3.0, step: 0.1, format: seconds)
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
            Text("「\(gapTitle)」は、同じ\(repeatedThing)を繰り返すときの無音の長さです。1問あたり 約\(Int(store.settings.estimatedSecondsPerQuestion.rounded()))秒")
        }
    }

    /// 和音を鳴らすモードは「和音」、それ以外は「音」と表示する。
    private var unit: String { store.settings.usesChordVoicing ? "和音" : "音" }
    private var gapTitle: String {
        if store.settings.mode == .progression { return "進行と進行の間" }
        return store.settings.usesChordVoicing ? "和音と和音の間" : "繰り返しの間"
    }
    private var repeatedThing: String { store.settings.mode == .progression ? "進行" : unit }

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
