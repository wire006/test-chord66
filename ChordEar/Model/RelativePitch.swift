import Foundation

/// 練習の種類。
enum TrainingMode: String, CaseIterable, Codable, Identifiable {
    case chordQuality   // コードの種類(とルート)
    case interval       // A: 2 音の音程
    case scaleDegree    // B: キーの中での 1 音の位置(階名)
    case diatonicChord  // C: キーの中での和音の位置(ディグリー)
    case progression    // コード進行(度数で答える)

    var id: String { rawValue }

    var label: String {
        switch self {
        case .chordQuality: return "コード"
        case .interval: return "音程"
        case .scaleDegree: return "階名"
        case .diatonicChord: return "ディグリー"
        case .progression: return "コード進行"
        }
    }

    /// モード切り替えボタン用の短い名前。
    var shortLabel: String {
        switch self {
        case .chordQuality: return "コード"
        case .interval: return "音程"
        case .scaleDegree: return "階名"
        case .diatonicChord: return "度数"
        case .progression: return "進行"
        }
    }

    var explanation: String {
        switch self {
        case .chordQuality:
            return "鳴った和音のコード名を答えます。"
        case .interval:
            return "2つの音の距離(音程)を答えます。"
        case .scaleDegree:
            return "キーを示す和音(I–IV–V–I)の後に鳴る1音が、音階の何番目かを答えます。キーは毎問変わります。"
        case .diatonicChord:
            return "キーを示す和音(I–IV–V–I)の後に鳴る和音が、キーの中で何度の和音かを答えます。キーは毎問変わります。"
        case .progression:
            return "キーの主和音(I)の後に鳴るコード進行を、度数で答えます(例: “one, five, six minor, four”)。キーは毎問変わります。"
        }
    }

    /// キーを示す和音を毎問鳴らすか。
    var usesKeyContext: Bool { self == .scaleDegree || self == .diatonicChord || self == .progression }
}

/// 2 音の音程(半音数 1〜12)。
enum IntervalKind: Int, CaseIterable, Codable, Identifiable, Comparable {
    case minorSecond = 1, majorSecond, minorThird, majorThird, perfectFourth, tritone
    case perfectFifth, minorSixth, majorSixth, minorSeventh, majorSeventh, octave

    var id: Int { rawValue }
    var semitones: Int { rawValue }

    static func < (lhs: IntervalKind, rhs: IntervalKind) -> Bool { lhs.rawValue < rhs.rawValue }

    var symbol: String {
        ["m2", "M2", "m3", "M3", "P4", "TT", "P5", "m6", "M6", "m7", "M7", "P8"][rawValue - 1]
    }

    var japaneseName: String {
        ["短2度", "長2度", "短3度", "長3度", "完全4度", "増4度", "完全5度", "短6度", "長6度", "短7度", "長7度", "完全8度"][rawValue - 1]
    }

    var spoken: String {
        ["minor second", "major second", "minor third", "major third", "perfect fourth", "tritone",
         "perfect fifth", "minor sixth", "major sixth", "minor seventh", "major seventh", "octave"][rawValue - 1]
    }
}

/// 音程の鳴らし方。
enum IntervalDirection: String, CaseIterable, Codable, Identifiable, Comparable {
    case ascending, descending, harmonic

    var id: String { rawValue }

    static func < (lhs: IntervalDirection, rhs: IntervalDirection) -> Bool {
        let all = IntervalDirection.allCases
        return all.firstIndex(of: lhs)! < all.firstIndex(of: rhs)!
    }

    var label: String {
        switch self {
        case .ascending: return "上行"
        case .descending: return "下行"
        case .harmonic: return "同時"
        }
    }

    var strike: StrikeStyle {
        switch self {
        case .ascending: return .melodicUp
        case .descending: return .melodicDown
        case .harmonic: return .block
        }
    }
}

/// 長音階の何番目の音か(1〜7)。
enum ScaleDegree: Int, CaseIterable, Codable, Identifiable, Comparable {
    case one = 1, two, three, four, five, six, seven

    var id: Int { rawValue }

    static func < (lhs: ScaleDegree, rhs: ScaleDegree) -> Bool { lhs.rawValue < rhs.rawValue }

    /// 主音からの半音数。
    var semitones: Int { [0, 2, 4, 5, 7, 9, 11][rawValue - 1] }

    /// 読み上げ用の英語の数字。
    var spokenNumber: String {
        ["one", "two", "three", "four", "five", "six", "seven"][rawValue - 1]
    }

    /// 移動ドの階名(画面表示用)。
    var solfege: String { ["ド", "レ", "ミ", "ファ", "ソ", "ラ", "シ"][rawValue - 1] }

    var roman: String { ["I", "II", "III", "IV", "V", "VI", "VII"][rawValue - 1] }

    /// 長調のダイアトニックコードの種類。
    func diatonicQuality(seventh: Bool) -> ChordQuality {
        let triads: [ChordQuality] = [.major, .minor, .minor, .major, .major, .minor, .diminished]
        let sevenths: [ChordQuality] = [.major7, .minor7, .minor7, .major7, .dominant7, .minor7, .halfDiminished7]
        return (seventh ? sevenths : triads)[rawValue - 1]
    }
}

/// 長調のキー。
struct MajorKey: Hashable {
    let tonic: PitchClass

    /// キー名(調号の少ない表記)。
    var name: String {
        ["C", "D♭", "D", "E♭", "E", "F", "F♯", "G", "A♭", "A", "B♭", "B"][tonic.rawValue]
    }

    /// 主音の MIDI ノート番号(F♯3〜F4)。
    var tonicMidi: Int { 54 + (tonic.rawValue - 6 + 12) % 12 }

    /// キーを示す I–IV–V–I(ベース+3 声。声部がなめらかにつながる配置)。
    var cadence: [[Int]] {
        let t = tonicMidi
        return [
            [t - 12, t, t + 4, t + 7],      // I
            [t - 7, t, t + 5, t + 9],       // IV
            [t - 5, t - 1, t + 2, t + 7],   // V
            [t - 12, t, t + 4, t + 7],      // I
        ]
    }

    func pitchClass(of degree: ScaleDegree) -> PitchClass {
        PitchClass(rawValue: (tonic.rawValue + degree.semitones) % 12)!
    }

    /// 主和音(ベース+3 声)。
    var tonicChord: [Int] {
        let t = tonicMidi
        return [t - 12, t, t + 4, t + 7]
    }

    /// 音階上の音の正しい綴り(例: キー A♭ の 4 → "D♭"、キー F♯ の 7 → "E♯")。
    /// alteration で半音下げた・上げた音(キー C の ♭7 → "B♭")も綴れる。
    func noteName(of degree: ScaleDegree, alteration: Int = 0) -> String {
        let letters = ["C", "D", "E", "F", "G", "A", "B"]
        let naturalPitchClasses = [0, 2, 4, 5, 7, 9, 11]
        let keyLetterIndex = [0, 1, 1, 2, 2, 3, 3, 4, 5, 5, 6, 6][tonic.rawValue]

        let letter = (keyLetterIndex + degree.rawValue - 1) % 7
        let pitchClass = (tonic.rawValue + degree.semitones + alteration + 12) % 12
        var offset = (pitchClass - naturalPitchClasses[letter] + 12) % 12
        if offset > 6 { offset -= 12 }
        let accidental: String
        switch offset {
        case -2: accidental = "𝄫"
        case -1: accidental = "♭"
        case 1: accidental = "♯"
        case 2: accidental = "𝄪"
        default: accidental = ""
        }
        return letters[letter] + accidental
    }
}
