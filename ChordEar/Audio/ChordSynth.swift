import Foundation

/// 和音の音声を生成する。
/// 同梱のピアノ音源を使い、読み込めなかった場合だけ倍音合成の簡易音色で代用する。
enum ChordSynth {
    static let arpeggioStep = 0.12  // 分散和音の 1 音ごとのずれ(秒)

    /// 和音をモノラルの Float 配列として生成する。ピークは 0.7 に正規化する。
    static func render(midiNotes: [Int], style: StrikeStyle, duration: Double, sampleRate: Double) -> [Float] {
        let total = max(Int(duration * sampleRate), 1)
        var out = [Float](repeating: 0, count: total)
        let notes = midiNotes.sorted()
        let releaseLength = min(Int(0.12 * sampleRate), total)
        let piano = PianoSampleBank.shared

        out.withUnsafeMutableBufferPointer { buffer in
            for (index, note) in notes.enumerated() {
                let start = style == .arpeggio ? Int(Double(index) * arpeggioStep * sampleRate) : 0
                guard start < total else { continue }
                let length = total - start
                // 最低音(ベース)は少し控えめにする
                let noteGain = (index == 0 && notes.count > 3) ? 0.75 : 1.0

                if let piano {
                    piano.addNote(note, gain: Float(noteGain), into: buffer, start: start, length: length, outputSampleRate: sampleRate)
                } else {
                    addSynthesizedNote(note, gain: noteGain, into: buffer, start: start, length: length, sampleRate: sampleRate)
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
    private static func addSynthesizedNote(_ note: Int, gain noteGain: Double, into buffer: UnsafeMutableBufferPointer<Float>, start: Int, length: Int, sampleRate: Double) {
        let attackLength = Int(0.005 * sampleRate)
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
                buffer[start + n] += Float(envelope * attack * sin(phase))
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
