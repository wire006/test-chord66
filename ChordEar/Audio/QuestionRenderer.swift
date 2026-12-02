import AVFoundation

/// 1 問ぶんの音声。
/// partA = (キーを示す和音進行)+ 問題の音 × 3 + 考える時間、partB = 答えの読み上げ + 次の問題までの間。
/// 2 つに分けておくと、partA の再生完了 = 「答えを言い始めた」タイミングとして画面表示に使える。
struct RenderedQuestion {
    let question: Question
    let partA: AVAudioPCMBuffer
    let partB: AVAudioPCMBuffer
}

final class QuestionRenderer {
    let sampleRate: Double
    let format: AVAudioFormat
    private let speech: SpeechRenderer

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        self.format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        self.speech = SpeechRenderer(sampleRate: sampleRate)
    }

    func render(_ question: Question, settings: TrainingSettings) async -> RenderedQuestion? {
        let voice = await speech.samples(for: question.answer.spoken, rate: settings.speechRate)
        let sampleRate = self.sampleRate

        let (a, b) = await Task.detached(priority: .userInitiated) {
            Self.compose(question: question, settings: settings, voice: voice, sampleRate: sampleRate)
        }.value

        guard let partA = makeBuffer(a), let partB = makeBuffer(b) else { return nil }
        return RenderedQuestion(question: question, partA: partA, partB: partB)
    }

    private static func compose(question: Question, settings: TrainingSettings, voice: [Float], sampleRate: Double) -> ([Float], [Float]) {
        let chordGain = Float(settings.chordVolume)
        let voiceGain = Float(settings.voiceVolume)
        let contextGain = chordGain * 0.85  // キーを示す和音は問題の音より少し控えめに

        var cache: [StrikeStyle: [Float]] = [:]
        func target(_ style: StrikeStyle) -> [Float] {
            if let cached = cache[style] { return cached }
            let rendered = ChordSynth.render(midiNotes: question.notes, style: style, duration: settings.chordDuration, sampleRate: sampleRate)
                .map { $0 * chordGain }
            cache[style] = rendered
            return rendered
        }
        func silence(_ seconds: Double) -> [Float] {
            [Float](repeating: 0, count: max(Int(seconds * sampleRate), 0))
        }

        var partA: [Float] = []
        if !question.context.isEmpty {
            for chordNotes in question.context {
                partA += ChordSynth.render(midiNotes: chordNotes, style: .block,
                                           duration: TrainingSettings.contextChordDuration, sampleRate: sampleRate)
                    .map { $0 * contextGain }
            }
            partA += silence(TrainingSettings.contextGap)
        }
        for (i, style) in question.strikes.enumerated() {
            partA += target(style)
            if i < question.strikes.count - 1 { partA += silence(settings.gapBetweenRepeats) }
        }
        partA += silence(settings.thinkTime)

        var partB: [Float] = voice.map { $0 * voiceGain }
        if settings.replayAfterAnswer {
            partB += silence(0.3)
            partB += target(question.strikes.last ?? .block)
        }
        partB += silence(settings.gapAfterAnswer)
        if partB.isEmpty { partB = silence(0.1) }

        return (partA, partB)
    }

    private func makeBuffer(_ samples: [Float]) -> AVAudioPCMBuffer? {
        guard !samples.isEmpty,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        samples.withUnsafeBufferPointer { source in
            channel.update(from: source.baseAddress!, count: samples.count)
        }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        return buffer
    }
}
