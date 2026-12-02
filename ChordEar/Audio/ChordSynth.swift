import Foundation

/// 和音・単音・音程の音声を生成する。
/// 同梱のピアノ音源を使い、読み込めなかった場合だけ倍音合成の簡易音色で代用する。
enum ChordSynth {
    static let arpeggioStep = 0.12  // 分散和音の 1 音ごとのずれ(秒)
    static let melodicStep = 0.7    // 旋律的音程(上行・下行)の 1 音ごとのずれ(秒)

    /// 音をモノラルの Float 配列として生成する。ピークは 0.7 に正規化する。
    /// 旋律的音程(melodicUp / melodicDown)は、最後の音が duration だけ鳴るよう全体が長くなる。
    static func render(midiNotes: [Int], style: StrikeStyle, duration: Double, sampleRate: Double) -> [Float] {
        let notes = midiNotes.sorted()
        let isMelodic = style == .melodicUp || style == .melodicDown
        let step: Double
        switch style {
        case .block: step = 0
        case .arpeggio: step = arpeggioStep
        case .melodicUp, .melodicDown: step = melodicStep
        }
        let extra = isMelodic ? step * Double(max(notes.count - 1, 0)) : 0
        let total = max(Int((duration + extra) * sampleRate), 1)
        var out = [Float](repeating: 0, count: total)
        let releaseLength = min(Int(0.12 * sampleRate), total)
        // 旋律的音程では、次の音が鳴ったら前の音を止める(少しだけ重ねる)
        let melodicNoteLength = Int((step + 0.08) * sampleRate)
        let melodicFade = Int(0.08 * sampleRate)
        let piano = PianoSampleBank.shared

        out.withUnsafeMutableBufferPointer { buffer in
            for (index, note) in notes.enumerated() {
                // 鳴らす順番(下行は上の音から)
                let order = style == .melodicDown ? notes.count - 1 - index : index
                let start = Int(Double(order) * step * sampleRate)
                guard start < total else { continue }
                let isLastPlayed = order == notes.count - 1
                var length = total - start
                var fade = 0
                if isMelodic && !isLastPlayed {
                    length = min(length, melodicNoteLength)
                    fade = melodicFade
                }
                // 最低音(ベース)は少し控えめにする
                let noteGain = (index == 0 && notes.count > 3) ? 0.75 : 1.0

                if let piano {
                    piano.addNote(note, gain: Float(noteGain), into: buffer, start: start, length: length,
                                  outputSampleRate: sampleRate, fadeOutLength: fade)
                } else {
                    addSynthesizedNote(note, gain: noteGain, into: buffer, start: start, length: length,
                                       sampleRate: sampleRate, fadeOutLength: fade)
                }
            }

            // 最後はフェードアウトしてプチノイズを防ぐ
            for n in 0..<releaseLength {
                let i = total - releaseLength + n
                buffer[i] *= Float(1.0 - Double(n) / Double(releaseLength))
            }
        }

        normalize(&out, peak: 0.7)
        return out
    }

    /// 倍音を重ねたピアノ風の簡易音色(音源を読み込めなかった場合の代替)。
    private static func addSynthesizedNote(_ note: Int, gain noteGain: Double, into buffer: UnsafeMutableBufferPointer<Float>,
                                           start: Int, length: Int, sampleRate: Double, fadeOutLength: Int) {
        let attackLength = Int(0.005 * sampleRate)
        let fadeStart = length - min(fadeOutLength, length)
        let f0 = 440.0 * pow(2.0, Double(note - 69) / 12.0)
        let decayBase = 1.1 + f0 / 500.0  // 高い音ほど早く減衰

        for harmonic in 1...8 {
            let h = Double(harmonic)
            let inharmonicity = 0.0003
            let frequency = f0 * h * (1 + inharmonicity * h * h).squareRoot()
            if frequency > sampleRate * 0.45 { break }

            let amplitude = noteGain / pow(h, 1.4) * (harmonic == 2 ? 0.8 : 1.0)
            let decayPerSample = exp(-decayBase * (1 + 0.6 * (h - 1)) / sampleRate)
            let phaseStep = 2.0 * Double.pi * frequency / sampleRate

            var envelope = amplitude
            var phase = 0.0
            for n in 0..<length {
                let attack = n < attackLength ? Double(n) / Double(attackLength) : 1.0
                let release = n >= fadeStart ? Double(length - n) / Double(length - fadeStart) : 1.0
                buffer[start + n] += Float(envelope * attack * release * sin(phase))
                phase += phaseStep
                if phase > 2.0 * Double.pi { phase -= 2.0 * Double.pi }
                envelope *= decayPerSample
            }
        }
    }

    static func normalize(_ samples: inout [Float], peak target: Float) {
        let peak = samples.reduce(Float(0)) { max($0, abs($1)) }
        guard peak > 0 else { return }
        let gain = target / peak
        for i in samples.indices { samples[i] *= gain }
    }
}
