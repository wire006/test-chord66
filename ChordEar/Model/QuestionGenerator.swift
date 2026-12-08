import Foundation

/// 答え。読み上げと画面表示に使う。
struct Answer {
    /// 読み上げテキスト。例: "D minor seven", "five", "perfect fifth", "アクシス進行"
    let spoken: String
    /// 大きく表示する答え。例: "Dm7", "V", "5", "完全5度", "アクシス進行"
    let title: String
    /// 補足。例: "マイナーセブンス", "キーC: G", "P5・上行(C→G)"
    let detail: String
    /// 読み上げの言語。進行名を日本語で読むときだけ "ja-JP"。
    var language: String = "en-US"
    /// spoken に続けて英語で読み上げるテキスト(進行名+度数のときの度数)。不要なら nil。
    var followUp: String? = nil
}

struct Question: Identifiable {
    let id = UUID()
    /// 1 始まりの問題番号。
    let number: Int
    /// 問題の前に 1 回だけ鳴らす和音の列(キーを示す I–IV–V–I など)。不要なら空。
    let context: [[Int]]
    var contextChordDuration: Double = TrainingSettings.contextChordDuration
    /// 問題として鳴らす和音の列(MIDI ノート番号)。コード進行以外は 1 要素。
    let chords: [[Int]]
    /// 各回の鳴らし方(要素数 = 鳴らす回数)。
    let strikes: [StrikeStyle]
    let answer: Answer
    /// 同じ問題が連続しないよう比べるためのキー。
    let identity: String
    /// コード進行の各和音の読み上げ(答え合わせ再生用)。コード進行以外は空。
    var stepSpoken: [String] = []
}

/// 選択された範囲からランダムに出題する。
struct QuestionGenerator {
    private let settings: TrainingSettings
    private var lastIdentity: String?
    private var lastKey: PitchClass?

    init(settings: TrainingSettings) {
        self.settings = settings
    }

    mutating func next(number: Int) -> Question {
        var rng = SystemRandomNumberGenerator()
        return next(number: number, using: &rng)
    }

    mutating func next<R: RandomNumberGenerator>(number: Int, using rng: inout R) -> Question {
        var question = make(number: number, using: &rng)
        // 同じ問題が連続しないようにする(選択肢が 1 つしか無い場合を除く)
        var attempts = 0
        while variety > 1, question.identity == lastIdentity, attempts < 20 {
            question = make(number: number, using: &rng)
            attempts += 1
        }
        lastIdentity = question.identity
        return question
    }

    /// 出題の選択肢の数。
    private var variety: Int {
        switch settings.mode {
        case .chordQuality: return settings.qualities.count * settings.roots.count
        case .interval: return settings.intervals.count * settings.intervalDirections.count
        case .scaleDegree: return settings.scaleDegrees.count
        case .diatonicChord: return settings.diatonicDegrees.count
        case .progression:
            return settings.progressionSource == .curated ? settings.progressions.count : 100
        }
    }

    private var repeats: Int { max(settings.repeatCount, 1) }

    private mutating func make<R: RandomNumberGenerator>(number: Int, using rng: inout R) -> Question {
        switch settings.mode {
        case .chordQuality: return makeChord(number: number, using: &rng)
        case .interval: return makeInterval(number: number, using: &rng)
        case .scaleDegree: return makeScaleDegree(number: number, using: &rng)
        case .diatonicChord: return makeDiatonicChord(number: number, using: &rng)
        case .progression: return makeProgression(number: number, using: &rng)
        }
    }

    // MARK: - コード

    /// 種類の聞き分けを優先するため、まず「種類」を均等に選び、次に「ルート」を選ぶ。
    private func makeChord<R: RandomNumberGenerator>(number: Int, using rng: inout R) -> Question {
        let quality = settings.qualities.sorted().randomElement(using: &rng)!
        let root = settings.roots.sorted().randomElement(using: &rng)!
        let chord = Chord(root: root, quality: quality)
        let answer = Answer(
            spoken: chord.spokenText(includeRoot: settings.announce == .rootAndQuality),
            title: chord.symbol,
            detail: quality.japaneseName
        )
        return Question(number: number, context: [], chords: [voicing(for: chord, using: &rng)],
                        strikes: patternStrikes, answer: answer, identity: chord.symbol)
    }

    // MARK: - A: 音程

    private func makeInterval<R: RandomNumberGenerator>(number: Int, using rng: inout R) -> Question {
        let kind = settings.intervals.sorted().randomElement(using: &rng)!
        let direction = settings.intervalDirections.sorted().randomElement(using: &rng)!
        let low: Int
        if settings.intervalFixFirstNote {
            let pitchClass = settings.intervalFirstNote.rawValue
            if direction == .descending {
                // 下行は最初に鳴る高い音を固定(D4〜C♯5)
                low = 62 + (pitchClass - 2 + 12) % 12 - kind.semitones
            } else {
                // 上行・同時は低い音を固定(G3〜F♯4)
                low = 55 + (pitchClass - 7 + 12) % 12
            }
        } else {
            low = Int.random(in: 50...(74 - kind.semitones), using: &rng)  // D3〜D5 に収める
        }
        let high = low + kind.semitones

        let lowName = PitchClass(rawValue: low % 12)!.symbol
        let highName = PitchClass(rawValue: high % 12)!.symbol
        let motion = direction == .descending ? "\(highName)→\(lowName)" : "\(lowName)→\(highName)"
        let answer = Answer(
            spoken: kind.spoken,
            title: kind.japaneseName,
            detail: "\(kind.symbol)・\(direction.label)(\(direction == .harmonic ? "\(lowName)+\(highName)" : motion))"
        )
        return Question(number: number, context: [], chords: [[low, high]],
                        strikes: Array(repeating: direction.strike, count: repeats),
                        answer: answer, identity: "\(kind.rawValue)-\(direction.rawValue)")
    }

    // MARK: - B: 階名

    private mutating func makeScaleDegree<R: RandomNumberGenerator>(number: Int, using rng: inout R) -> Question {
        let key = randomKey(using: &rng)
        let degree = settings.scaleDegrees.sorted().randomElement(using: &rng)!
        let note = key.tonicMidi + degree.semitones
        let answer = Answer(
            spoken: degree.spokenNumber,
            title: "\(degree.rawValue)",
            detail: "\(degree.solfege)(キー\(key.name): \(key.noteName(of: degree)))"
        )
        return Question(number: number, context: key.cadence, chords: [[note]],
                        strikes: Array(repeating: .block, count: repeats),
                        answer: answer, identity: "\(degree.rawValue)")
    }

    // MARK: - C: ディグリー

    private mutating func makeDiatonicChord<R: RandomNumberGenerator>(number: Int, using rng: inout R) -> Question {
        let key = randomKey(using: &rng)
        let degree = settings.diatonicDegrees.sorted().randomElement(using: &rng)!
        let quality = degree.diatonicQuality(seventh: settings.diatonicSevenths)
        let chord = Chord(root: key.pitchClass(of: degree), quality: quality)

        // 例: "one", "two minor", "five seven", "seven minor seven flat five"
        let spoken = quality == .major ? degree.spokenNumber : "\(degree.spokenNumber) \(quality.spoken)"
        let answer = Answer(
            spoken: spoken,
            title: degree.roman + quality.symbol,
            detail: "キー\(key.name): \(key.noteName(of: degree))\(quality.symbol)"
        )
        return Question(number: number, context: key.cadence, chords: [voicing(for: chord, using: &rng)],
                        strikes: patternStrikes, answer: answer, identity: degree.roman)
    }

    // MARK: - コード進行

    private mutating func makeProgression<R: RandomNumberGenerator>(number: Int, using rng: inout R) -> Question {
        let key = randomKey(using: &rng)
        let steps: [ProgressionChord]
        let named: ChordProgression?
        let identity: String

        switch settings.progressionSource {
        case .curated:
            let options = ChordProgression.all.filter { settings.progressions.contains($0.id) }
            let progression = options.randomElement(using: &rng)!
            steps = progression.chords
            named = progression
            identity = progression.id
        case .random:
            let degrees = settings.progressionRandomDegrees.sorted()
            var sequence: [ScaleDegree] = []
            for _ in 0..<max(settings.progressionRandomLength, 2) {
                var degree = degrees.randomElement(using: &rng)!
                var attempts = 0
                // 同じ和音が続かないようにする
                while degrees.count > 1, degree == sequence.last, attempts < 20 {
                    degree = degrees.randomElement(using: &rng)!
                    attempts += 1
                }
                sequence.append(degree)
            }
            steps = sequence.map { ProgressionChord($0, $0.diatonicQuality(seventh: settings.progressionRandomSevenths)) }
            named = nil
            identity = steps.map(\.symbol).joined(separator: "-")
        }

        let voiced = VoiceLeading.voice(steps.map { $0.chord(in: key) })
        let chordNames = steps.map { $0.name(in: key) }.joined(separator: " – ")
        let romans = steps.map(\.symbol).joined(separator: " – ")
        let degreesSpoken = steps.map(\.spoken).joined(separator: ", ")
        let answer: Answer
        if let named, settings.progressionAnnounce != .degrees {
            // 定番進行は進行名を日本語で読み上げる(設定により続けて度数を英語で)
            answer = Answer(spoken: named.spokenName,
                            title: named.name,
                            detail: "\(romans) / キー\(key.name): \(chordNames)",
                            language: "ja-JP",
                            followUp: settings.progressionAnnounce == .nameAndDegrees ? degreesSpoken : nil)
        } else {
            answer = Answer(spoken: degreesSpoken,
                            title: romans,
                            detail: (named.map { "\($0.name) / " } ?? "") + "キー\(key.name): \(chordNames)")
        }
        return Question(number: number,
                        context: [key.tonicChord],
                        contextChordDuration: TrainingSettings.tonicChordDuration,
                        chords: voiced,
                        strikes: Array(repeating: .block, count: max(settings.progressionRepeatCount, 1)),
                        answer: answer,
                        identity: identity,
                        stepSpoken: steps.map(\.spoken))
    }

    // MARK: - 共通

    /// 毎問キーを変える(直前と同じキーは避ける)。
    private mutating func randomKey<R: RandomNumberGenerator>(using rng: inout R) -> MajorKey {
        let candidates = PitchClass.allCases.filter { $0 != lastKey }
        let tonic = candidates.randomElement(using: &rng)!
        lastKey = tonic
        return MajorKey(tonic: tonic)
    }

    private func voicing<R: RandomNumberGenerator>(for chord: Chord, using rng: inout R) -> [Int] {
        let inversion = settings.randomInversion
            ? Int.random(in: 0..<Voicing.inversionChoices(for: chord.quality), using: &rng)
            : 0
        return Voicing.midiNotes(for: chord, inversion: inversion, includeBass: settings.includeBass)
    }

    private var patternStrikes: [StrikeStyle] {
        (0..<repeats).map { settings.pattern.style(at: $0, of: repeats) }
    }
}
