import AVFoundation

/// 同梱のピアノ音源(Salamander Grand Piano / CC-BY 3.0 / Alexander Holm)を読み込んで保持する。
///
/// 音源は短 3 度(3 半音)おきに収録されているので、鳴らしたい音に最も近いサンプルを選び、
/// 再生速度を変えて(最大 ±1 半音)音程を合わせる。
final class PianoSampleBank {
    struct Sample {
        let midiNote: Int
        let sampleRate: Double
        let data: [Float]
    }

    /// 初回アクセス時に読み込む(スレッドセーフ)。読み込めなかった場合は nil。
    static let shared: PianoSampleBank? = PianoSampleBank()

    private let samples: [Sample]  // midiNote 昇順

    /// ファイル名(piano_<名前>.wav)と MIDI ノート番号の対応。
    private static let files: [(name: String, midi: Int)] = [
        ("C2", 36), ("Ds2", 39), ("Fs2", 42), ("A2", 45),
        ("C3", 48), ("Ds3", 51), ("Fs3", 54), ("A3", 57),
        ("C4", 60), ("Ds4", 63), ("Fs4", 66), ("A4", 69),
        ("C5", 72), ("Ds5", 75), ("Fs5", 78),
    ]

    private init?() {
        var loaded: [Sample] = []
        for file in Self.files {
            let resource = "piano_\(file.name)"
            guard let url = Bundle.main.url(forResource: resource, withExtension: "wav")
                    ?? Bundle.main.url(forResource: resource, withExtension: "wav", subdirectory: "Piano"),
                  let sample = Self.load(url: url, midiNote: file.midi) else {
                print("PianoSampleBank: \(resource).wav を読み込めませんでした")
                continue
            }
            loaded.append(sample)
        }
        guard !loaded.isEmpty else { return nil }
        samples = loaded.sorted { $0.midiNote < $1.midiNote }
    }

    private static func load(url: URL, midiNote: Int) -> Sample? {
        guard let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil,
              let channels = buffer.floatChannelData else { return nil }

        let frames = Int(buffer.frameLength)
        let channelCount = Int(buffer.format.channelCount)
        var data = [Float](repeating: 0, count: frames)
        for c in 0..<channelCount {
            let channel = channels[c]
            for i in 0..<frames { data[i] += channel[i] / Float(channelCount) }
        }
        return Sample(midiNote: midiNote, sampleRate: buffer.format.sampleRate, data: data)
    }

    /// 指定した音に最も近いサンプル。
    func nearestSample(to midiNote: Int) -> Sample {
        samples.min { abs($0.midiNote - midiNote) < abs($1.midiNote - midiNote) }!
    }

    /// 1 音を output の start 位置から length サンプル分、加算で書き込む。
    /// fadeOutLength > 0 のときは、最後のそのサンプル数で音を消す(鍵盤から指を離した状態)。
    func addNote(_ midiNote: Int, gain: Float, into output: UnsafeMutableBufferPointer<Float>, start: Int, length: Int, outputSampleRate: Double, fadeOutLength: Int = 0) {
        let sample = nearestSample(to: midiNote)
        let pitchRatio = pow(2.0, Double(midiNote - sample.midiNote) / 12.0)
        let step = pitchRatio * sample.sampleRate / outputSampleRate
        let count = sample.data.count

        let fadeStart = length - min(fadeOutLength, length)

        sample.data.withUnsafeBufferPointer { source in
            var position = 0.0
            for n in 0..<length {
                let index = Int(position)
                if index + 1 >= count { break }
                let fraction = Float(position - Double(index))
                var value = source[index] + (source[index + 1] - source[index]) * fraction
                if n >= fadeStart {
                    value *= Float(length - n) / Float(length - fadeStart)
                }
                output[start + n] += value * gain
                position += step
            }
        }
    }
}
