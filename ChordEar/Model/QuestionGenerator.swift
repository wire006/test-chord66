import Foundation

struct Question: Identifiable {
    let id = UUID()
    /// 1 始まりの問題番号。
    let number: Int
    let chord: Chord
    /// 上声部の転回数(1 問の中では 3 回とも同じ響きにする)。
    let inversion: Int
}

/// 選択されたコードからランダムに出題する。
/// 種類の聞き分けを優先するため、まず「種類」を均等に選び、次に「ルート」を選ぶ。
struct QuestionGenerator {
    private let qualities: [ChordQuality]
    private let roots: [PitchClass]
    private let randomInversion: Bool
    private var last: Chord?

    init(settings: TrainingSettings) {
        qualities = settings.qualities.sorted()
        roots = settings.roots.sorted()
        randomInversion = settings.randomInversion
    }

    mutating func next(number: Int) -> Question {
        var rng = SystemRandomNumberGenerator()
        return next(number: number, using: &rng)
    }

    mutating func next<R: RandomNumberGenerator>(number: Int, using rng: inout R) -> Question {
        precondition(!qualities.isEmpty && !roots.isEmpty, "出題するコードが選択されていません")

        let combinations = qualities.count * roots.count
        var chord = randomChord(using: &rng)
        // 同じコードが連続しないようにする(組み合わせが 1 つしか無い場合を除く)
        var attempts = 0
        while combinations > 1, chord == last, attempts < 20 {
            chord = randomChord(using: &rng)
            attempts += 1
        }
        last = chord

        let inversion = randomInversion
            ? Int.random(in: 0..<Voicing.inversionChoices(for: chord.quality), using: &rng)
            : 0
        return Question(number: number, chord: chord, inversion: inversion)
    }

    private func randomChord<R: RandomNumberGenerator>(using rng: inout R) -> Chord {
        Chord(root: roots.randomElement(using: &rng)!, quality: qualities.randomElement(using: &rng)!)
    }
}
