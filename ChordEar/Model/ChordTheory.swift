import Foundation

/// 12 種類のルート音(ピッチクラス)。
enum PitchClass: Int, CaseIterable, Codable, Identifiable, Comparable {
    case c, cSharp, d, eFlat, e, f, fSharp, g, aFlat, a, bFlat, b

    var id: Int { rawValue }

    static func < (lhs: PitchClass, rhs: PitchClass) -> Bool { lhs.rawValue < rhs.rawValue }

    /// 画面表示用の表記(ポピュラー音楽で一般的な表記に合わせる)。
    var symbol: String {
        switch self {
        case .c: return "C"
        case .cSharp: return "C♯"
        case .d: return "D"
        case .eFlat: return "E♭"
        case .e: return "E"
        case .f: return "F"
        case .fSharp: return "F♯"
        case .g: return "G"
        case .aFlat: return "A♭"
        case .a: return "A"
        case .bFlat: return "B♭"
        case .b: return "B"
        }
    }

    /// 英語読み上げ用テキスト。
    /// "A" は冠詞として「ア」と読まれやすいため "Ay" と綴っている。
    var spoken: String {
        switch self {
        case .c: return "C"
        case .cSharp: return "C sharp"
        case .d: return "D"
        case .eFlat: return "E flat"
        case .e: return "E"
        case .f: return "F"
        case .fSharp: return "F sharp"
        case .g: return "G"
        case .aFlat: return "Ay flat"
        case .a: return "Ay"
        case .bFlat: return "B flat"
        case .b: return "B"
        }
    }
}

enum QualityGroup: String, CaseIterable, Identifiable {
    case triad, seventh, tension

    var id: String { rawValue }

    var title: String {
        switch self {
        case .triad: return "三和音"
        case .seventh: return "四和音(セブンス・シックス)"
        case .tension: return "テンション"
        }
    }
}

/// コードの種類。
enum ChordQuality: String, CaseIterable, Codable, Identifiable, Comparable {
    case major, minor, diminished, augmented, sus2, sus4
    case sixth, minorSixth, dominant7, major7, minor7, halfDiminished7, diminished7, minorMajor7, sevenSus4
    case add9, dominant9

    var id: String { rawValue }

    static func < (lhs: ChordQuality, rhs: ChordQuality) -> Bool {
        let all = ChordQuality.allCases
        return all.firstIndex(of: lhs)! < all.firstIndex(of: rhs)!
    }

    /// ルートからの半音数。
    var intervals: [Int] {
        switch self {
        case .major: return [0, 4, 7]
        case .minor: return [0, 3, 7]
        case .diminished: return [0, 3, 6]
        case .augmented: return [0, 4, 8]
        case .sus2: return [0, 2, 7]
        case .sus4: return [0, 5, 7]
        case .sixth: return [0, 4, 7, 9]
        case .minorSixth: return [0, 3, 7, 9]
        case .dominant7: return [0, 4, 7, 10]
        case .major7: return [0, 4, 7, 11]
        case .minor7: return [0, 3, 7, 10]
        case .halfDiminished7: return [0, 3, 6, 10]
        case .diminished7: return [0, 3, 6, 9]
        case .minorMajor7: return [0, 3, 7, 11]
        case .sevenSus4: return [0, 5, 7, 10]
        case .add9: return [0, 4, 7, 14]
        case .dominant9: return [0, 4, 7, 10, 14]
        }
    }

    /// コードネームの接尾辞(C + symbol)。
    var symbol: String {
        switch self {
        case .major: return ""
        case .minor: return "m"
        case .diminished: return "dim"
        case .augmented: return "aug"
        case .sus2: return "sus2"
        case .sus4: return "sus4"
        case .sixth: return "6"
        case .minorSixth: return "m6"
        case .dominant7: return "7"
        case .major7: return "M7"
        case .minor7: return "m7"
        case .halfDiminished7: return "m7♭5"
        case .diminished7: return "dim7"
        case .minorMajor7: return "mM7"
        case .sevenSus4: return "7sus4"
        case .add9: return "add9"
        case .dominant9: return "9"
        }
    }

    /// 画面表示用の日本語名。
    var japaneseName: String {
        switch self {
        case .major: return "メジャー"
        case .minor: return "マイナー"
        case .diminished: return "ディミニッシュ"
        case .augmented: return "オーギュメント"
        case .sus2: return "サスツー"
        case .sus4: return "サスフォー"
        case .sixth: return "シックス"
        case .minorSixth: return "マイナーシックス"
        case .dominant7: return "セブンス"
        case .major7: return "メジャーセブンス"
        case .minor7: return "マイナーセブンス"
        case .halfDiminished7: return "マイナーセブンス・フラットファイブ"
        case .diminished7: return "ディミニッシュセブンス"
        case .minorMajor7: return "マイナーメジャーセブンス"
        case .sevenSus4: return "セブンス・サスフォー"
        case .add9: return "アドナインス"
        case .dominant9: return "ナインス"
        }
    }

    /// 英語読み上げ用テキスト。"sus" は綴り読みされないよう "suss" にしている。
    var spoken: String {
        switch self {
        case .major: return "major"
        case .minor: return "minor"
        case .diminished: return "diminished"
        case .augmented: return "augmented"
        case .sus2: return "suss two"
        case .sus4: return "suss four"
        case .sixth: return "six"
        case .minorSixth: return "minor six"
        case .dominant7: return "seven"
        case .major7: return "major seven"
        case .minor7: return "minor seven"
        case .halfDiminished7: return "minor seven flat five"
        case .diminished7: return "diminished seven"
        case .minorMajor7: return "minor major seven"
        case .sevenSus4: return "seven suss four"
        case .add9: return "add nine"
        case .dominant9: return "nine"
        }
    }

    var group: QualityGroup {
        switch self {
        case .major, .minor, .diminished, .augmented, .sus2, .sus4:
            return .triad
        case .sixth, .minorSixth, .dominant7, .major7, .minor7, .halfDiminished7, .diminished7, .minorMajor7, .sevenSus4:
            return .seventh
        case .add9, .dominant9:
            return .tension
        }
    }
}

struct Chord: Hashable {
    let root: PitchClass
    let quality: ChordQuality

    /// 例: "Dm7", "F♯", "B♭M7"
    var symbol: String { root.symbol + quality.symbol }

    /// 読み上げテキスト。includeRoot が false のときは種類だけを言う。
    func spokenText(includeRoot: Bool) -> String {
        includeRoot ? "\(root.spoken) \(quality.spoken)" : quality.spoken
    }
}

/// 鍵盤上の具体的な音(MIDI ノート番号)の並べ方。
enum Voicing {
    /// 上声部の最高音の上限(E5)。
    private static let upperLimit = 76

    /// - Parameters:
    ///   - inversion: 上声部の転回数(0 = 基本形)
    ///   - includeBass: ルートを 1 オクターブ下のベースとして加えるか
    static func midiNotes(for chord: Chord, inversion: Int, includeBass: Bool) -> [Int] {
        let rootMidi = 48 + chord.root.rawValue // C3〜B3
        var upper = chord.quality.intervals.map { rootMidi + $0 }.sorted()
        guard !upper.isEmpty else { return [] }

        let count = inversion % upper.count
        for _ in 0..<count {
            let lowest = upper.removeFirst()
            upper.append(lowest + 12)
            upper.sort()
        }
        while let top = upper.last, top > upperLimit {
            upper = upper.map { $0 - 12 }
        }

        if includeBass {
            return [rootMidi - 12] + upper
        }
        return upper
    }

    /// ランダム転回で選びうる転回数(三和音なら 0〜2、四和音以上は 0〜3)。
    static func inversionChoices(for quality: ChordQuality) -> Int {
        min(quality.intervals.count, 4)
    }
}
