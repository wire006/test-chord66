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
        var voice = await speech.samples(for: question.answer.spoken, rate: settings.speechRate,
                                         language: question.answer.language)
        // 進行名+度数: 日本語の進行名に続けて、少し間をあけて度数を英語で
        if let followUp = question.answer.followUp {
            voice += [Float](repeating: 0, count: Int(0.35 * self.sampleRate))
            voice += await speech.samples(for: followUp, rate: settings.speechRate)
        }
        // 答え合わせ再生用に、進行の各和音の度数も読み上げ音声にしておく
        var stepVoices: [[Float]] = []
        if settings.mode == .progression && settings.progressionAnswerReplay {
            for text in question.stepSpoken {
                stepVoices.append(await speech.samples(for: text, rate: settings.speechRate))
            }
        }
        let sampleRate = self.sampleRate

        let finalVoice = voice
        let (a, b) = await Task.detached(priority: .userInitiated) { [stepVoices] in
            Self.compose(question: question, settings: settings, voice: finalVoice, stepVoices: stepVoices, sampleRate: sampleRate)
        }.value

        guard let partA = makeBuffer(a), let partB = makeBuffer(b) else { return nil }
        return RenderedQuestion(question: question, partA: partA, partB: partB)
    }

    private static func compose(question: Question, settings: TrainingSettings, voice: [Float], stepVoices: [[Float]], sampleRate: Double) -> ([Float], [Float]) {
        let chordGain = Float(settings.chordVolume)
        let voiceGain = Float(settings.voiceVolume)
        let contextGain = chordGain * 0.85  // キーを示す和音は問題の音より少し控えめに
        let isProgression = settings.mode == .progression
        let unitDuration = isProgression ? settings.progressionChordDuration : settings.chordDuration

        // 問題の音(コード進行なら和音を順に並べたもの)
        var cache: [StrikeStyle: [Float]] = [:]
        func target(_ style: StrikeStyle) -> [Float] {
            if let cached = cache[style] { return cached }
            var rendered: [Float] = []
            for notes in question.chords {
                rendered += ChordSynth.render(midiNotes: notes, style: style, duration: unitDuration, sampleRate: sampleRate)
                    .map { $0 * chordGain }
            }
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
                                           duration: question.contextChordDuration, sampleRate: sampleRate)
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
        if isProgression {
            if settings.progressionAnswerReplay && stepVoices.count == question.chords.count {
                partB += silence(0.5)
                partB += answerReplay(chords: question.chords, stepVoices: stepVoices, unitDuration: unitDuration,
                                      chordGain: chordGain * 0.6, voiceGain: voiceGain, sampleRate: sampleRate)
            }
        } else if settings.replayAfterAnswer {
            partB += silence(0.3)
            partB += target(question.strikes.last ?? .block)
        }
        partB += silence(settings.gapAfterAnswer)
        if partB.isEmpty { partB = silence(0.1) }

        return (partA, partB)
    }

    /// 答え合わせ再生: 進行をもう一度鳴らし、各和音の頭で度数を読み上げる。
    /// 読み上げが和音より長いときは、その和音を長めに鳴らして次の読み上げと重ならないようにする。
    private static func answerReplay(chords: [[Int]], stepVoices: [[Float]], unitDuration: Double,
                                     chordGain: Float, voiceGain: Float, sampleRate: Double) -> [Float] {
        let voiceOffset = Int(0.05 * sampleRate)
        var output: [Float] = []
        for (notes, stepVoice) in zip(chords, stepVoices) {
            let voiceSeconds = Double(stepVoice.count + voiceOffset) / sampleRate
            let slot = max(unitDuration, voiceSeconds + 0.15)
            var segment = ChordSynth.render(midiNotes: notes, style: .block, duration: slot, sampleRate: sampleRate)
                .map { $0 * chordGain }
            if segment.count < voiceOffset + stepVoice.count {
                segment += [Float](repeating: 0, count: voiceOffset + stepVoice.count - segment.count)
            }
            for (i, sample) in stepVoice.enumerated() {
                segment[voiceOffset + i] += sample * voiceGain
            }
            output += segment
        }
        // 和音と声が重なって音割れしないように抑える
        for i in output.indices {
            output[i] = max(-1, min(1, output[i]))
        }
        return output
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
