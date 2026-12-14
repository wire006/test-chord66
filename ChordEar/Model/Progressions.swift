import Foundation

/// コード進行の中の 1 和音。キーに対する度数で表す。
struct ProgressionChord: Hashable {
    let degree: ScaleDegree
    /// 長音階の音からの変化(-1 = ♭、+1 = ♯)。キーの外の和音(♭VII7 など)に使う。
    let alteration: Int
    let quality: ChordQuality

    init(_ degree: ScaleDegree, _ quality: ChordQuality = .major, alteration: Int = 0) {
        self.degree = degree
        self.quality = quality
        self.alteration = alteration
    }

    /// 主音からの半音数。
    var semitones: Int { (degree.semitones + alteration + 12) % 12 }

    private var accidental: String { alteration < 0 ? "♭" : alteration > 0 ? "♯" : "" }

    /// 例: "IVM7", "♭VII7", "VIm", "I"
    var symbol: String { accidental + degree.roman + quality.symbol }

    /// 例: "four major seven", "flat seven seven", "six minor", "one"
    var spoken: String {
        let prefix = alteration < 0 ? "flat " : alteration > 0 ? "sharp " : ""
        let number = prefix + degree.spokenNumber
        return quality == .major ? number : "\(number) \(quality.spoken)"
    }

    func chord(in key: MajorKey) -> Chord {
        Chord(root: PitchClass(rawValue: (key.tonic.rawValue + semitones) % 12)!, quality: quality)
    }

    /// キーの中での実際のコード名(例: キー C の ♭VII7 → "B♭7")。
    func name(in key: MajorKey) -> String {
        key.noteName(of: degree, alteration: alteration) + quality.symbol
    }
}

enum ProgressionCategory: String, CaseIterable, Identifiable {
    case pop, rock, cityPop, jazz

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pop: return "ポップスの定番"
        case .rock: return "ロック・ブルース"
        case .cityPop: return "シティポップ・渋谷系"
        case .jazz: return "ジャズ"
        }
    }
}

/// 進行の出題方式。
enum ProgressionSource: String, CaseIterable, Codable, Identifiable {
    case curated  // 定番進行のリストから
    case random   // 選んだ和音からランダムに作る

    var id: String { rawValue }

    var label: String {
        switch self {
        case .curated: return "定番進行"
        case .random: return "ランダム"
        }
    }
}

/// コード進行モードの答えの読み上げ方(定番進行のとき)。
enum ProgressionAnnounce: String, CaseIterable, Codable, Identifiable {
    case name            // 進行名を日本語で(例: 「アクシス進行」)
    case nameAndDegrees  // 進行名(日本語)に続けて度数(英語)
    case degrees         // 度数を英語で(例: “one, five, six minor, four”)

    var id: String { rawValue }

    var label: String {
        switch self {
        case .name: return "進行名"
        case .nameAndDegrees: return "進行名+度数"
        case .degrees: return "度数"
        }
    }

    var example: String {
        switch self {
        case .name: return "例: 「アクシス進行」(日本語)"
        case .nameAndDegrees: return "例: 「アクシス進行」→ “one, five, six minor, four”(日本語→英語)"
        case .degrees: return "例: “one, five, six minor, four”(英語)"
        }
    }
}

/// 名前の付いた定番のコード進行(長調)。
struct ChordProgression: Identifiable {
    let id: String
    let name: String
    let category: ProgressionCategory
    let chords: [ProgressionChord]
    /// 読み上げ用の名前。表示名と読み方が違うときだけ指定する(括弧や記号を読ませないため)。
    var reading: String? = nil

    /// 答えとして日本語で読み上げる進行名。
    var spokenName: String { reading ?? name }

    /// 例: "I – V – VIm – IV"
    var symbol: String { chords.map(\.symbol).joined(separator: " – ") }

    static func find(_ id: String) -> ChordProgression? {
        all.first { $0.id == id }
    }

    static func ids(in category: ProgressionCategory) -> Set<String> {
        Set(all.filter { $0.category == category }.map(\.id))
    }

    private typealias C = ProgressionChord

    static let all: [ChordProgression] = [
        // ポップスの定番(三和音)
        ChordProgression(id: "threeChords", name: "スリーコード", category: .pop,
                         chords: [C(.one), C(.four), C(.five), C(.one)]),
        ChordProgression(id: "axis", name: "アクシス進行", category: .pop,
                         chords: [C(.one), C(.five), C(.six, .minor), C(.four)]),
        ChordProgression(id: "komuro", name: "小室進行", category: .pop,
                         chords: [C(.six, .minor), C(.four), C(.five), C(.one)]),
        ChordProgression(id: "fifties", name: "50年代進行", category: .pop,
                         chords: [C(.one), C(.six, .minor), C(.four), C(.five)],
                         reading: "ごじゅうねんだい進行"),
        ChordProgression(id: "royal", name: "王道進行", category: .pop,
                         chords: [C(.four), C(.five), C(.three, .minor), C(.six, .minor)]),
        ChordProgression(id: "circle", name: "循環進行", category: .pop,
                         chords: [C(.one), C(.six, .minor), C(.two, .minor), C(.five)]),
        ChordProgression(id: "twoFiveOne", name: "ツーファイブワン", category: .pop,
                         chords: [C(.two, .minor), C(.five), C(.one)]),
        ChordProgression(id: "canon", name: "カノン進行", category: .pop,
                         chords: [C(.one), C(.five), C(.six, .minor), C(.three, .minor),
                                  C(.four), C(.one), C(.four), C(.five)]),
        ChordProgression(id: "circleSecondary", name: "循環進行(セカンダリードミナント)", category: .pop,
                         chords: [C(.one), C(.six, .dominant7), C(.two, .minor), C(.five, .dominant7)],
                         reading: "循環進行、セカンダリードミナント"),

        // ロック・ブルース
        ChordProgression(id: "creep", name: "Creep 進行", category: .rock,
                         chords: [C(.one), C(.three), C(.four), C(.four, .minor)],
                         reading: "クリープ進行"),
        ChordProgression(id: "andalusian", name: "アンダルシア進行", category: .rock,
                         chords: [C(.six, .minor), C(.five), C(.four), C(.three)]),
        ChordProgression(id: "mixolydian", name: "I – ♭VII – IV – I(ミクソリディアン)", category: .rock,
                         chords: [C(.one), C(.seven, alteration: -1), C(.four), C(.one)],
                         reading: "ワン、フラットセブン、フォー、ワン"),
        ChordProgression(id: "rockAndRoll", name: "ロックンロール進行(I – IV – V – IV)", category: .rock,
                         chords: [C(.one), C(.four), C(.five), C(.four)],
                         reading: "ロックンロール進行"),
        ChordProgression(id: "popPunk", name: "ポップパンク進行", category: .rock,
                         chords: [C(.six, .minor), C(.four), C(.one), C(.five)]),
        ChordProgression(id: "bluesRock", name: "I – ♭III – IV – I(ブルースロック)", category: .rock,
                         chords: [C(.one), C(.three, alteration: -1), C(.four), C(.one)],
                         reading: "ワン、フラットスリー、フォー、ワン"),
        ChordProgression(id: "heyJoe", name: "Hey Joe 進行", category: .rock,
                         chords: [C(.six, alteration: -1), C(.three, alteration: -1), C(.seven, alteration: -1),
                                  C(.four), C(.one)],
                         reading: "ヘイジョー進行"),
        ChordProgression(id: "blues", name: "ブルース進行(12小節)", category: .rock,
                         chords: [C(.one, .dominant7), C(.one, .dominant7), C(.one, .dominant7), C(.one, .dominant7),
                                  C(.four, .dominant7), C(.four, .dominant7), C(.one, .dominant7), C(.one, .dominant7),
                                  C(.five, .dominant7), C(.four, .dominant7), C(.one, .dominant7), C(.five, .dominant7)],
                         reading: "ブルース進行"),
        ChordProgression(id: "bluesQuickChange", name: "ブルース進行(クイックチェンジ)", category: .rock,
                         chords: [C(.one, .dominant7), C(.four, .dominant7), C(.one, .dominant7), C(.one, .dominant7),
                                  C(.four, .dominant7), C(.four, .dominant7), C(.one, .dominant7), C(.one, .dominant7),
                                  C(.five, .dominant7), C(.four, .dominant7), C(.one, .dominant7), C(.five, .dominant7)],
                         reading: "ブルース進行、クイックチェンジ"),

        // シティポップ・渋谷系(セブンス・借用和音)
        ChordProgression(id: "marusa", name: "丸サ進行(Just The Two Of Us 進行)", category: .cityPop,
                         chords: [C(.four, .major7), C(.three, .dominant7), C(.six, .minor7),
                                  C(.five, .minor7), C(.one, .dominant7)],
                         reading: "まるさ進行"),
        ChordProgression(id: "royal7", name: "王道進行(セブンス)", category: .cityPop,
                         chords: [C(.four, .major7), C(.five, .dominant7), C(.three, .minor7), C(.six, .minor7)],
                         reading: "王道進行、セブンス"),
        ChordProgression(id: "subdominantMinor", name: "サブドミナントマイナー", category: .cityPop,
                         chords: [C(.four, .major7), C(.four, .minor7), C(.three, .minor7), C(.six, .minor7)]),
        ChordProgression(id: "oneSixTwoFive", name: "イチロクニーゴー(1625)", category: .cityPop,
                         chords: [C(.one, .major7), C(.six, .minor7), C(.two, .minor7), C(.five, .dominant7)],
                         reading: "イチロクニーゴー"),
        ChordProgression(id: "threeSixTwoFive", name: "サンロクニーゴー(3625)", category: .cityPop,
                         chords: [C(.three, .minor7), C(.six, .minor7), C(.two, .minor7), C(.five, .dominant7)],
                         reading: "サンロクニーゴー"),
        ChordProgression(id: "passingDim", name: "パッシングディミニッシュ", category: .cityPop,
                         chords: [C(.one, .major7), C(.one, .diminished7, alteration: 1), C(.two, .minor7), C(.five, .dominant7)]),
        ChordProgression(id: "subdominantMinorCadence", name: "サブドミナントマイナー終止", category: .cityPop,
                         chords: [C(.four, .major7), C(.four, .minor7), C(.one, .major7)]),
        ChordProgression(id: "flatSixFlatSeven", name: "♭VI – ♭VII – I(借用和音)", category: .cityPop,
                         chords: [C(.six, .major7, alteration: -1), C(.seven, .dominant7, alteration: -1), C(.one, .major7)],
                         reading: "フラットシックス、フラットセブン、ワン"),

        // ジャズ
        ChordProgression(id: "twoFiveOne7", name: "ツーファイブワン(セブンス)", category: .jazz,
                         chords: [C(.two, .minor7), C(.five, .dominant7), C(.one, .major7)],
                         reading: "ツーファイブワン、セブンス"),
        ChordProgression(id: "minorTwoFive", name: "マイナーツーファイブ(VIm へ)", category: .jazz,
                         chords: [C(.seven, .halfDiminished7), C(.three, .dominant7), C(.six, .minor7)],
                         reading: "マイナーツーファイブ"),
        ChordProgression(id: "tritoneSub", name: "裏コード(トライトーン代理)", category: .jazz,
                         chords: [C(.two, .minor7), C(.two, .dominant7, alteration: -1), C(.one, .major7)],
                         reading: "裏コード"),
        ChordProgression(id: "autumnLeaves", name: "枯葉進行", category: .jazz,
                         chords: [C(.two, .minor7), C(.five, .dominant7), C(.one, .major7), C(.four, .major7),
                                  C(.seven, .halfDiminished7), C(.three, .dominant7), C(.six, .minor7)],
                         reading: "かれは進行"),
        ChordProgression(id: "rhythmChanges", name: "リズムチェンジ(A セクション)", category: .jazz,
                         chords: [C(.one, .major7), C(.six, .minor7), C(.two, .minor7), C(.five, .dominant7),
                                  C(.three, .minor7), C(.six, .dominant7), C(.two, .minor7), C(.five, .dominant7)],
                         reading: "リズムチェンジ、エーセクション"),
        ChordProgression(id: "confirmationA", name: "コンファメーション進行(前半)", category: .jazz,
                         chords: [C(.one, .major7), C(.seven, .halfDiminished7), C(.three, .dominant7), C(.six, .minor7),
                                  C(.two, .dominant7), C(.five, .minor7), C(.one, .dominant7), C(.four, .major7)],
                         reading: "コンファメーション進行、前半"),
        ChordProgression(id: "confirmationB", name: "コンファメーション進行(後半)", category: .jazz,
                         chords: [C(.four, .major7), C(.four, .minor7), C(.seven, .dominant7, alteration: -1), C(.three, .minor7),
                                  C(.six, .dominant7), C(.two, .minor7), C(.five, .dominant7), C(.one, .major7)],
                         reading: "コンファメーション進行、後半"),
    ]
}

/// コード進行のボイシング。ベースはルート、上声部は前の和音からの動きが最も小さい形を選ぶ。
enum VoiceLeading {
    private static let upperRange = 50...77  // D3〜F5

    static func voice(_ chords: [Chord]) -> [[Int]] {
        var result: [[Int]] = []
        var previous: [Int]?
        for chord in chords {
            let candidates = upperCandidates(for: chord)
            guard !candidates.isEmpty else { continue }
            let upper: [Int]
            if let previous {
                upper = candidates.min { cost($0, previous) < cost($1, previous) }!
            } else {
                // 最初の和音は真ん中あたり(E4 付近)に置く
                upper = candidates.min { abs(center($0) - 64) < abs(center($1) - 64) }!
            }
            previous = upper
            let bass = 36 + chord.root.rawValue  // C2〜B2
            result.append([bass] + upper)
        }
        return result
    }

    /// 構成音を密集配置した、すべての転回形・オクターブの候補。
    private static func upperCandidates(for chord: Chord) -> [[Int]] {
        var pitchClasses: [Int] = []
        for interval in chord.quality.intervals {
            let pc = (chord.root.rawValue + interval) % 12
            if !pitchClasses.contains(pc) { pitchClasses.append(pc) }
        }
        var candidates: [[Int]] = []
        for lowest in upperRange where pitchClasses.contains(lowest % 12) {
            let offsets = pitchClasses.map { ($0 - lowest % 12 + 12) % 12 }.sorted()
            let notes = offsets.map { lowest + $0 }
            if let top = notes.last, top <= upperRange.upperBound {
                candidates.append(notes)
            }
        }
        return candidates
    }

    /// 2 つの和音の各音が、相手の最も近い音からどれだけ離れているかの合計。
    private static func cost(_ a: [Int], _ b: [Int]) -> Int {
        let ab = a.reduce(0) { sum, x in sum + b.map { abs($0 - x) }.min()! }
        let ba = b.reduce(0) { sum, x in sum + a.map { abs($0 - x) }.min()! }
        return ab + ba
    }

    private static func center(_ notes: [Int]) -> Int {
        notes.reduce(0, +) / max(notes.count, 1)
    }
}
