import Foundation

/// 1 回の鳴らし方。
enum StrikeStyle {
    case block     // 同時に鳴らす
    case arpeggio  // 下から順に鳴らす(分散和音)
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

/// 答えの読み上げ方。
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
    // 出題範囲
    var qualities: Set<ChordQuality> = [.major, .minor]
    var roots: Set<PitchClass> = [.c]
    var announce: AnnounceStyle = .rootAndQuality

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

    var isValid: Bool { !qualities.isEmpty && !roots.isEmpty }

    /// 1 問あたりのおおよその秒数(読み上げは 1 秒として概算)。
    var estimatedSecondsPerQuestion: Double {
        let chords = Double(repeatCount) * chordDuration + Double(max(repeatCount - 1, 0)) * gapBetweenRepeats
        let replay = replayAfterAnswer ? 0.3 + chordDuration : 0
        return chords + thinkTime + 1.0 + replay + gapAfterAnswer
    }

    /// 保存データに無いキーは既定値で補う(将来項目を増やしても設定が消えないように)。
    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = TrainingSettings()
        qualities = try c.decodeIfPresent(Set<ChordQuality>.self, forKey: .qualities) ?? d.qualities
        roots = try c.decodeIfPresent(Set<PitchClass>.self, forKey: .roots) ?? d.roots
        announce = try c.decodeIfPresent(AnnounceStyle.self, forKey: .announce) ?? d.announce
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

/// 段階的な練習ステップ。種類の聞き分け → 全キー → ルート当て の順に進む想定。
struct Preset: Identifiable {
    let id: String
    let title: String
    let detail: String
    let qualities: Set<ChordQuality>
    let roots: Set<PitchClass>
    let announce: AnnounceStyle

    func apply(to settings: inout TrainingSettings) {
        settings.qualities = qualities
        settings.roots = roots
        settings.announce = announce
    }

    func matches(_ settings: TrainingSettings) -> Bool {
        settings.qualities == qualities && settings.roots == roots && settings.announce == announce
    }

    private static let allRoots = Set(PitchClass.allCases)
    private static let basicTriads: Set<ChordQuality> = [.major, .minor, .diminished, .augmented, .sus4]
    private static let basicSevenths: Set<ChordQuality> = [.dominant7, .major7, .minor7, .halfDiminished7, .diminished7]

    static let all: [Preset] = [
        Preset(id: "step1", title: "Step 1: メジャー / マイナー",
               detail: "ルートC固定。明るい・暗いの聞き分け",
               qualities: [.major, .minor], roots: [.c], announce: .qualityOnly),
        Preset(id: "step2", title: "Step 2: 基本の三和音",
               detail: "M / m / dim / aug / sus4(ルートC固定)",
               qualities: basicTriads, roots: [.c], announce: .qualityOnly),
        Preset(id: "step3", title: "Step 3: 三和音・全キー",
               detail: "ルートがランダムでも種類を聞き分ける",
               qualities: basicTriads, roots: allRoots, announce: .qualityOnly),
        Preset(id: "step4", title: "Step 4: セブンス・全キー",
               detail: "7 / M7 / m7 / m7♭5 / dim7",
               qualities: basicSevenths, roots: allRoots, announce: .qualityOnly),
        Preset(id: "step5", title: "Step 5: ルート当て(M / m)",
               detail: "全キー。ルート名も読み上げる",
               qualities: [.major, .minor], roots: allRoots, announce: .rootAndQuality),
        Preset(id: "step6", title: "Step 6: ルート当て(三和音+セブンス)",
               detail: "総仕上げ",
               qualities: basicTriads.union(basicSevenths), roots: allRoots, announce: .rootAndQuality),
    ]
}
