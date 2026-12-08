import AVFoundation

/// AVSpeechSynthesizer の読み上げ音声を PCM サンプルとして取り出す。
/// 和音と同じ AVAudioEngine のタイムラインに載せるため、直接再生(speak)ではなく write を使う。
/// これにより画面ロック中でも、和音と答えが途切れずに順番通り再生される。
actor SpeechRenderer {
    private let sampleRate: Double
    private let synthesizer = AVSpeechSynthesizer()
    private var cache: [String: [Float]] = [:]
    /// 言語ごとに選んだ音声("en-US" / "ja-JP")。
    private var voices: [String: AVSpeechSynthesisVoice?] = [:]

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
    }

    func samples(for text: String, rate: Double, language: String = "en-US") async -> [Float] {
        let key = "\(language)|\(rate)|\(text)"
        if let cached = cache[key] { return cached }

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice(for: language)
        utterance.rate = Float(rate)

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return [] }
        let collector = SpeechCollector(outputFormat: format)
        let synthesizer = self.synthesizer

        var result: [Float] = await withCheckedContinuation { continuation in
            collector.onFinish = { continuation.resume(returning: $0) }
            synthesizer.write(utterance) { buffer in
                collector.receive(buffer)
            }
            // 万一完了通知が来なくても止まらないようにする
            DispatchQueue.global().asyncAfter(deadline: .now() + 6) {
                collector.finish()
            }
        }

        ChordSynth.normalize(&result, peak: 0.8)
        if !result.isEmpty { cache[key] = result }
        return result
    }

    private func voice(for language: String) -> AVSpeechSynthesisVoice? {
        if let cached = voices[language] { return cached }
        let voice = Self.bestVoice(language: language)
        voices[language] = voice
        return voice
    }

    /// 端末にある指定言語の音声のうち最も高品質なものを選ぶ。
    /// (設定 > アクセシビリティ > 読み上げコンテンツ > 声 から高品質な音声を追加すると自動で使われる)
    private static func bestVoice(language: String) -> AVSpeechSynthesisVoice? {
        let candidates = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == language }
        let best = candidates.max { $0.quality.rawValue < $1.quality.rawValue }
        return best ?? AVSpeechSynthesisVoice(language: language)
    }
}

/// write のコールバック(任意のスレッド)で届くバッファを、出力形式に変換しながら集める。
private final class SpeechCollector {
    var onFinish: (([Float]) -> Void)?

    private let lock = NSLock()
    private let outputFormat: AVAudioFormat
    private var converter: AVAudioConverter?
    private var samples: [Float] = []
    private var finished = false

    init(outputFormat: AVAudioFormat) {
        self.outputFormat = outputFormat
    }

    func receive(_ buffer: AVAudioBuffer) {
        guard let pcm = buffer as? AVAudioPCMBuffer else { return }
        if pcm.frameLength == 0 {
            finish()
            return
        }
        lock.lock()
        defer { lock.unlock() }
        guard !finished else { return }
        convert(pcm)
    }

    func finish() {
        lock.lock()
        guard !finished else {
            lock.unlock()
            return
        }
        finished = true
        convert(nil)  // 変換器内に残ったサンプルを吐き出す
        let result = samples
        let callback = onFinish
        onFinish = nil
        lock.unlock()
        callback?(result)
    }

    /// input が nil のときは入力終了として変換器をフラッシュする。lock 取得済みで呼ぶこと。
    private func convert(_ input: AVAudioPCMBuffer?) {
        if converter == nil {
            guard let input else { return }
            converter = AVAudioConverter(from: input.format, to: outputFormat)
        }
        guard let converter else { return }

        var pending = input
        let isEnd = input == nil
        while true {
            guard let output = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: 4096) else { return }
            var error: NSError?
            let status = converter.convert(to: output, error: &error) { _, inputStatus in
                if let buffer = pending {
                    pending = nil
                    inputStatus.pointee = .haveData
                    return buffer
                }
                inputStatus.pointee = isEnd ? .endOfStream : .noDataNow
                return nil
            }
            if output.frameLength > 0, let channel = output.floatChannelData?[0] {
                samples.append(contentsOf: UnsafeBufferPointer(start: channel, count: Int(output.frameLength)))
            }
            switch status {
            case .haveData:
                if output.frameLength == 0 && pending == nil { return }
                continue
            default:
                return
            }
        }
    }
}
