import Foundation

/// 1 回の鳴らし方。
enum StrikeStyle {
    case block        // 同時に鳴らす
    case arpeggio     // 下から順に素早く鳴らす(分散和音)
    case melodicUp    // 下の音 → 上の音(旋律的な上行。前の音は止める)
    case melodicDown  // 上の音 → 下の音(旋律的な下行。前の音は止める)
}

/// 3 回(repeatCount 回)鳴らすときのパターン。
enum PlayPattern: String, CaseIterable, Codable, Identifiable {
    case allBlock
    case blockArpeggioBlock
    case arpeggioThenBlock

    var id: String { rawValue }

    var label: String {
        switch self {
        case .allBlock: return "すべて和音"
        case .blockArpeggioBlock: return "和音→分散→和音"
        case .arpeggioThenBlock: return "分散→和音→和音"
        }
    }

    func style(at index: Int, of count: Int) -> StrikeStyle {
        switch self {
        case .allBlock:
            return .block
        case .blockArpeggioBlock:
            return (count >= 2 && index == count / 2) ? .arpeggio : .block
        case .arpeggioThenBlock:
            return index == 0 ? .arpeggio : .block
        }
    }
}

/// 答えの読み上げ方(コードモード用)。
enum AnnounceStyle: String, CaseIterable, Codable, Identifiable {
    case qualityOnly
    case rootAndQuality

    var id: String { rawValue }

    var label: String {
        switch self {
        case .qualityOnly: return "種類のみ"
        case .rootAndQuality: return "ルート+種類"
        }
    }

    var example: String {
        switch self {
        case .qualityOnly: return "例: “minor seven”"
        case .rootAndQuality: return "例: “D minor seven”"
        }
    }
}

struct TrainingSettings: Codable, Equatable {
    /// キーを示す和音進行の 1 和音の長さと、その後の間(秒)。
    static let contextChordDuration = 0.75
    static let contextGap = 0.8
    /// コード進行モードでキーを示す主和音の長さ(秒)。
    static let tonicChordDuration = 1.5

    var mode: TrainingMode = .chordQuality

    // コードモードの出題範囲
    var qualities: Set<ChordQuality> = [.major, .minor]
    var roots: Set<PitchClass> = [.c]
    var announce: AnnounceStyle = .rootAndQuality

    // 音程モード
    var intervals: Set<IntervalKind> = [.majorThird, .perfectFifth, .octave]
    var intervalDirections: Set<IntervalDirection> = [.ascending]
    /// 最初に鳴らす音を固定するか(上行・同時は低い音、下行は高い音が固定される)。
    var intervalFixFirstNote: Bool = false
    var intervalFirstNote: PitchClass = .c

    // 階名モード
    var scaleDegrees: Set<ScaleDegree> = [.one, .three, .five]

    // ディグリーモード
    var diatonicDegrees: Set<ScaleDegree> = [.one, .four, .five]
    var diatonicSevenths: Bool = false

    // コード進行モード
    var progressionSource: ProgressionSource = .curated
    var progressions: Set<String> = ["threeChords", "axis", "komuro", "fifties"]
    /// 定番進行の答えの読み上げ方。ランダム生成の進行は名前がないので常に度数を英語で読む。
    var progressionAnnounce: ProgressionAnnounce = .name
    var progressionRandomDegrees: Set<ScaleDegree> = [.one, .four, .five, .six]
    var progressionRandomSevenths: Bool = false
    var progressionRandomLength: Int = 4
    var progressionChordDuration: Double = 1.0
    var progressionRepeatCount: Int = 2
    /// 答えの後に、和音に合わせて度数を読み上げながらもう一度鳴らす。
    var progressionAnswerReplay: Bool = true

    // 鳴らし方
    var repeatCount: Int = 3
    var pattern: PlayPattern = .blockArpeggioBlock
    var randomInversion: Bool = true
    var includeBass: Bool = true
    var replayAfterAnswer: Bool = false

    // タイミング(秒)
    var chordDuration: Double = 1.6
    var gapBetweenRepeats: Double = 0.4
    var thinkTime: Double = 2.5
    var gapAfterAnswer: Double = 2.0

    /// 0 は無制限。
    var questionCount: Int = 20

    // 音声
    var speechRate: Double = 0.45
    var chordVolume: Double = 0.8
    var voiceVolume: Double = 1.0

    var isValid: Bool { validationMessage == nil }

    /// 出題できない設定のときの説明。
    var validationMessage: String? {
        switch mode {
        case .chordQuality:
            return qualities.isEmpty || roots.isEmpty ? "コードの種類とルートを1つ以上選んでください" : nil
        case .interval:
            return intervals.isEmpty || intervalDirections.isEmpty ? "音程と鳴らし方を1つ以上選んでください" : nil
        case .scaleDegree:
            return scaleDegrees.isEmpty ? "出題する音を1つ以上選んでください" : nil
        case .diatonicChord:
            return diatonicDegrees.isEmpty ? "出題する和音を1つ以上選んでください" : nil
        case .progression:
            switch progressionSource {
            case .curated:
                return progressions.isEmpty ? "出題する進行を1つ以上選んでください" : nil
            case .random:
                return progressionRandomDegrees.count < 2 ? "進行に使う和音を2つ以上選んでください" : nil
            }
        }
    }

    /// 出題する進行の平均の和音数(所要時間の目安用)。
    var averageProgressionLength: Double {
        switch progressionSource {
        case .random:
            return Double(progressionRandomLength)
        case .curated:
            let lengths = progressions.compactMap { ChordProgression.find($0)?.chords.count }
            return lengths.isEmpty ? 4 : Double(lengths.reduce(0, +)) / Double(lengths.count)
        }
    }

    /// 和音・音程などの和音パターン(転回・ベース)を使うモードか。
    var usesChordVoicing: Bool { mode == .chordQuality || mode == .diatonicChord }

    /// 1 問あたりのおおよその秒数(読み上げは 1 秒として概算)。
    var estimatedSecondsPerQuestion: Double {
        if mode == .progression {
            let length = averageProgressionLength
            let play = length * progressionChordDuration
            let target = Double(progressionRepeatCount) * play + Double(max(progressionRepeatCount - 1, 0)) * gapBetweenRepeats
            let degreesSpeech = 0.6 * length
            let speech: Double
            if progressionSource == .random {
                speech = degreesSpeech
            } else {
                switch progressionAnnounce {
                case .name: speech = 1.5
                case .nameAndDegrees: speech = 1.9 + degreesSpeech
                case .degrees: speech = degreesSpeech
                }
            }
            let replay = progressionAnswerReplay ? 0.5 + length * max(progressionChordDuration, 1.0) : 0
            return Self.tonicChordDuration + Self.contextGap + target + thinkTime + speech + replay + gapAfterAnswer
        }
        var noteLength = chordDuration
        if mode == .interval && intervalDirections != [.harmonic] {
            noteLength += ChordSynth.melodicStep
        }
        let context = mode.usesKeyContext ? 4 * Self.contextChordDuration + Self.contextGap : 0
        let target = Double(repeatCount) * noteLength + Double(max(repeatCount - 1, 0)) * gapBetweenRepeats
        let replay = replayAfterAnswer ? 0.3 + noteLength : 0
        return context + target + thinkTime + 1.0 + replay + gapAfterAnswer
    }

    /// 保存データに無いキーは既定値で補う(将来項目を増やしても設定が消えないように)。
    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = TrainingSettings()
        mode = try c.decodeIfPresent(TrainingMode.self, forKey: .mode) ?? d.mode
        qualities = try c.decodeIfPresent(Set<ChordQuality>.self, forKey: .qualities) ?? d.qualities
        roots = try c.decodeIfPresent(Set<PitchClass>.self, forKey: .roots) ?? d.roots
        announce = try c.decodeIfPresent(AnnounceStyle.self, forKey: .announce) ?? d.announce
        intervals = try c.decodeIfPresent(Set<IntervalKind>.self, forKey: .intervals) ?? d.intervals
        intervalDirections = try c.decodeIfPresent(Set<IntervalDirection>.self, forKey: .intervalDirections) ?? d.intervalDirections
        intervalFixFirstNote = try c.decodeIfPresent(Bool.self, forKey: .intervalFixFirstNote) ?? d.intervalFixFirstNote
        intervalFirstNote = try c.decodeIfPresent(PitchClass.self, forKey: .intervalFirstNote) ?? d.intervalFirstNote
        scaleDegrees = try c.decodeIfPresent(Set<ScaleDegree>.self, forKey: .scaleDegrees) ?? d.scaleDegrees
        diatonicDegrees = try c.decodeIfPresent(Set<ScaleDegree>.self, forKey: .diatonicDegrees) ?? d.diatonicDegrees
        diatonicSevenths = try c.decodeIfPresent(Bool.self, forKey: .diatonicSevenths) ?? d.diatonicSevenths
        progressionSource = try c.decodeIfPresent(ProgressionSource.self, forKey: .progressionSource) ?? d.progressionSource
        progressions = try c.decodeIfPresent(Set<String>.self, forKey: .progressions) ?? d.progressions
        progressionAnnounce = try c.decodeIfPresent(ProgressionAnnounce.self, forKey: .progressionAnnounce) ?? d.progressionAnnounce
        progressionRandomDegrees = try c.decodeIfPresent(Set<ScaleDegree>.self, forKey: .progressionRandomDegrees) ?? d.progressionRandomDegrees
        progressionRandomSevenths = try c.decodeIfPresent(Bool.self, forKey: .progressionRandomSevenths) ?? d.progressionRandomSevenths
        progressionRandomLength = try c.decodeIfPresent(Int.self, forKey: .progressionRandomLength) ?? d.progressionRandomLength
        progressionChordDuration = try c.decodeIfPresent(Double.self, forKey: .progressionChordDuration) ?? d.progressionChordDuration
        progressionRepeatCount = try c.decodeIfPresent(Int.self, forKey: .progressionRepeatCount) ?? d.progressionRepeatCount
        progressionAnswerReplay = try c.decodeIfPresent(Bool.self, forKey: .progressionAnswerReplay) ?? d.progressionAnswerReplay
        repeatCount = try c.decodeIfPresent(Int.self, forKey: .repeatCount) ?? d.repeatCount
        pattern = try c.decodeIfPresent(PlayPattern.self, forKey: .pattern) ?? d.pattern
        randomInversion = try c.decodeIfPresent(Bool.self, forKey: .randomInversion) ?? d.randomInversion
        includeBass = try c.decodeIfPresent(Bool.self, forKey: .includeBass) ?? d.includeBass
        replayAfterAnswer = try c.decodeIfPresent(Bool.self, forKey: .replayAfterAnswer) ?? d.replayAfterAnswer
        chordDuration = try c.decodeIfPresent(Double.self, forKey: .chordDuration) ?? d.chordDuration
        gapBetweenRepeats = try c.decodeIfPresent(Double.self, forKey: .gapBetweenRepeats) ?? d.gapBetweenRepeats
        thinkTime = try c.decodeIfPresent(Double.self, forKey: .thinkTime) ?? d.thinkTime
        gapAfterAnswer = try c.decodeIfPresent(Double.self, forKey: .gapAfterAnswer) ?? d.gapAfterAnswer
        questionCount = try c.decodeIfPresent(Int.self, forKey: .questionCount) ?? d.questionCount
        speechRate = try c.decodeIfPresent(Double.self, forKey: .speechRate) ?? d.speechRate
        chordVolume = try c.decodeIfPresent(Double.self, forKey: .chordVolume) ?? d.chordVolume
        voiceVolume = try c.decodeIfPresent(Double.self, forKey: .voiceVolume) ?? d.voiceVolume
    }
}

/// 段階的な練習ステップ。モードごとに用意する。
struct Preset: Identifiable {
    let id: String
    let mode: TrainingMode
    let title: String
    let detail: String
    private let configure: (inout TrainingSettings) -> Void

    init(id: String, mode: TrainingMode, title: String, detail: String, configure: @escaping (inout TrainingSettings) -> Void) {
        self.id = id
        self.mode = mode
        self.title = title
        self.detail = detail
        self.configure = configure
    }

    func apply(to settings: inout TrainingSettings) {
        settings.mode = mode
        configure(&settings)
    }

    /// 現在の設定がこのステップのとおりか。
    func matches(_ settings: TrainingSettings) -> Bool {
        var applied = settings
        apply(to: &applied)
        return applied == settings
    }

    static func presets(for mode: TrainingMode) -> [Preset] {
        all.filter { $0.mode == mode }
    }

    private static let allRoots = Set(PitchClass.allCases)
    private static let basicTriads: Set<ChordQuality> = [.major, .minor, .diminished, .augmented, .sus4]
    private static let basicSevenths: Set<ChordQuality> = [.dominant7, .major7, .minor7, .halfDiminished7, .diminished7]

    /// コードモード。答えはどのステップでも「ルート+種類」で読み上げる。
    private static func chord(_ id: String, _ title: String, _ detail: String, _ qualities: Set<ChordQuality>, _ roots: Set<PitchClass>) -> Preset {
        Preset(id: id, mode: .chordQuality, title: title, detail: detail) {
            $0.qualities = qualities
            $0.roots = roots
            $0.announce = .rootAndQuality
        }
    }

    private static func interval(_ id: String, _ title: String, _ detail: String, _ intervals: Set<IntervalKind>, _ directions: Set<IntervalDirection>) -> Preset {
        Preset(id: id, mode: .interval, title: title, detail: detail) {
            $0.intervals = intervals
            $0.intervalDirections = directions
        }
    }

    private static func degree(_ id: String, _ title: String, _ detail: String, _ degrees: Set<ScaleDegree>) -> Preset {
        Preset(id: id, mode: .scaleDegree, title: title, detail: detail) {
            $0.scaleDegrees = degrees
        }
    }

    private static func diatonic(_ id: String, _ title: String, _ detail: String, _ degrees: Set<ScaleDegree>, sevenths: Bool) -> Preset {
        Preset(id: id, mode: .diatonicChord, title: title, detail: detail) {
            $0.diatonicDegrees = degrees
            $0.diatonicSevenths = sevenths
        }
    }

    private static func curatedProgressions(_ id: String, _ title: String, _ detail: String, _ ids: Set<String>) -> Preset {
        Preset(id: id, mode: .progression, title: title, detail: detail) {
            $0.progressionSource = .curated
            $0.progressions = ids
        }
    }

    private static func randomProgressions(_ id: String, _ title: String, _ detail: String, _ degrees: Set<ScaleDegree>, sevenths: Bool) -> Preset {
        Preset(id: id, mode: .progression, title: title, detail: detail) {
            $0.progressionSource = .random
            $0.progressionRandomDegrees = degrees
            $0.progressionRandomSevenths = sevenths
            $0.progressionRandomLength = 4
        }
    }

    static let all: [Preset] = [
        chord("step1", "Step 1: メジャー / マイナー", "ルートC固定。明るい・暗いの聞き分け",
              [.major, .minor], [.c]),
        chord("step2", "Step 2: 基本の三和音", "M / m / dim / aug / sus4(ルートC固定)",
              basicTriads, [.c]),
        chord("step3", "Step 3: 三和音・全キー", "ルートがランダムでも種類を聞き分ける",
              basicTriads, allRoots),
        chord("step4", "Step 4: セブンス・全キー", "7 / M7 / m7 / m7♭5 / dim7",
              basicSevenths, allRoots),
        chord("step5", "Step 5: ルート当て(M / m)", "全キー。種類は簡単にして、ルートの聞き分けに集中",
              [.major, .minor], allRoots),
        chord("step6", "Step 6: ルート当て(三和音+セブンス)", "全キー。総仕上げ",
              basicTriads.union(basicSevenths), allRoots),

        interval("interval1", "Step 1: 長3度・完全5度・オクターブ", "上行のみ",
                 [.majorThird, .perfectFifth, .octave], [.ascending]),
        interval("interval2", "Step 2: 3度・4度・5度・6度", "上行のみ",
                 [.minorThird, .majorThird, .perfectFourth, .perfectFifth, .minorSixth, .majorSixth], [.ascending]),
        interval("interval3", "Step 3: すべての音程(上行)", "短2度〜オクターブ",
                 Set(IntervalKind.allCases), [.ascending]),
        interval("interval4", "Step 4: すべての音程(上行・下行・同時)", "総仕上げ",
                 Set(IntervalKind.allCases), Set(IntervalDirection.allCases)),

        degree("degree1", "Step 1: 1・3・5(ド・ミ・ソ)", "主和音の音から",
               [.one, .three, .five]),
        degree("degree2", "Step 2: 1〜5(ド〜ソ)", "隣り合う音の聞き分け",
               [.one, .two, .three, .four, .five]),
        degree("degree3", "Step 3: 長音階の7音すべて", "総仕上げ",
               Set(ScaleDegree.allCases)),

        diatonic("diatonic1", "Step 1: I・IV・V", "基本の3和音",
                 [.one, .four, .five], sevenths: false),
        diatonic("diatonic2", "Step 2: I・IV・V・VIm", "定番進行で使う4和音",
                 [.one, .four, .five, .six], sevenths: false),
        diatonic("diatonic3", "Step 3: 7つの三和音すべて", "IIm・IIIm・VIIdim も加える",
                 Set(ScaleDegree.allCases), sevenths: false),
        diatonic("diatonic4", "Step 4: 7つの四和音すべて", "IM7・IIm7・V7 など",
                 Set(ScaleDegree.allCases), sevenths: true),

        curatedProgressions("progression1", "Step 1: ポップスの定番", "スリーコード・アクシス・小室・50年代",
                            ["threeChords", "axis", "komuro", "fifties"]),
        curatedProgressions("progression2", "Step 2: ポップスの定番すべて", "王道・循環・ツーファイブワン・カノンなど",
                            ChordProgression.ids(in: .pop)),
        curatedProgressions("progression7", "Step 3: ロック・ブルース", "ロックンロール・ポップパンク・Creep・Hey Joe・ブルースなど",
                            ChordProgression.ids(in: .rock)),
        curatedProgressions("progression3", "Step 4: シティポップ・渋谷系", "丸サ・1625・パッシングディミニッシュなど",
                            ChordProgression.ids(in: .cityPop)),
        curatedProgressions("progression4", "Step 5: ジャズ", "ツーファイブ・裏コード・枯葉・リズムチェンジ・コンファメーション",
                            ChordProgression.ids(in: .jazz)),
        randomProgressions("progression5", "Step 6: ランダム(I・IV・V・VIm)", "4和音の進行をランダムに作る",
                           [.one, .four, .five, .six], sevenths: false),
        randomProgressions("progression6", "Step 7: ランダム(7つの四和音)", "総仕上げ",
                           Set(ScaleDegree.allCases), sevenths: true),
    ]
}
