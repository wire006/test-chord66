import AVFoundation
import MediaPlayer

/// 出題の生成・再生・ロック画面操作をまとめて扱う。
///
/// 仕組み:
/// - AVAudioEngine の 1 つのプレーヤーに、問題ごとの音声バッファを先読みして(lookahead 問ぶん)連続で積む。
/// - 和音も読み上げもすべて同じバッファ列に入っているため、画面ロック中も途切れずに再生が続く
///   (Info.plist の UIBackgroundModes = audio が必要)。
/// - バッファの再生完了コールバックで「答えの表示」「次の問題へ進む」を判定する。
@MainActor
final class TrainingEngine: ObservableObject {
    enum State: Equatable {
        case idle
        case preparing
        case playing
        case paused
        case finished
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var currentQuestion: Question?
    @Published private(set) var answerRevealed = false
    @Published private(set) var totalCount: Int?  // nil = 無制限
    @Published private(set) var completedCount = 0
    @Published private(set) var errorMessage: String?

    var isActive: Bool { state == .preparing || state == .playing || state == .paused }

    private struct ScheduledItem {
        let rendered: RenderedQuestion
        var id: UUID { rendered.question.id }
    }

    private let sampleRate = 44_100.0
    private let lookahead = 2
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let renderer: QuestionRenderer

    private var settings = TrainingSettings()
    private var generator: QuestionGenerator?
    private var nextNumber = 1
    private var scheduled: [ScheduledItem] = []  // 再生順。先頭が現在の問題
    private var generation = 0                   // stop/skip 前のコールバックを無視するため
    private var sessionID = 0                    // start ごとに増やす
    private var fillingSession: Int?             // 先読み処理中のセッション
    private var needsRestart = false
    private var resumeAfterInterruption = false
    private var observers: [NSObjectProtocol] = []

    init() {
        renderer = QuestionRenderer(sampleRate: sampleRate)
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: renderer.format)
        observeSessionEvents()
        setUpRemoteCommands()
        // ピアノ音源を先に読み込んでおき、最初の問題がすぐ鳴るようにする
        Task.detached(priority: .utility) { _ = PianoSampleBank.shared }
    }

    // MARK: - 操作

    func start(with settings: TrainingSettings) {
        guard !isActive, settings.isValid else { return }
        errorMessage = nil
        self.settings = settings
        generator = QuestionGenerator(settings: settings)
        nextNumber = 1
        completedCount = 0
        totalCount = settings.questionCount > 0 ? settings.questionCount : nil
        scheduled.removeAll()
        currentQuestion = nil
        answerRevealed = false
        generation += 1
        sessionID += 1
        needsRestart = false

        do {
            try activateSession()
            if !engine.isRunning { try engine.start() }
        } catch {
            errorMessage = "オーディオを開始できませんでした: \(error.localizedDescription)"
            state = .idle
            return
        }
        state = .preparing
        updateNowPlaying()
        fillQueue()
    }

    func pause() {
        guard state == .playing else { return }
        player.pause()
        state = .paused
        updateNowPlaying()
    }

    func resume() {
        guard state == .paused else { return }
        do {
            try activateSession()
        } catch {
            errorMessage = "オーディオを再開できませんでした: \(error.localizedDescription)"
            return
        }
        if needsRestart || !engine.isRunning {
            restartCurrentQuestion()
        } else {
            player.play()
        }
        state = .playing
        updateNowPlaying()
    }

    func togglePlayPause() {
        switch state {
        case .playing: pause()
        case .paused: resume()
        default: break
        }
    }

    /// 現在の問題を飛ばして次へ。
    func skip() {
        guard state == .playing || state == .paused, !scheduled.isEmpty else { return }
        scheduled.removeFirst()
        completedCount += 1
        if scheduled.isEmpty && !hasMoreQuestions {
            finish()
            return
        }
        rescheduleAll(play: state == .playing)
        refreshCurrent()
        fillQueue()
    }

    func stop() {
        tearDown()
        state = .idle
    }

    // MARK: - キュー管理

    private var hasMoreQuestions: Bool {
        guard let totalCount else { return true }
        return nextNumber <= totalCount
    }

    private func fillQueue() {
        let session = sessionID
        guard fillingSession != session else { return }
        fillingSession = session
        Task {
            defer {
                if fillingSession == session { fillingSession = nil }
            }
            while isActive, session == sessionID, scheduled.count < lookahead, hasMoreQuestions, generator != nil {
                let question = generator!.next(number: nextNumber)
                nextNumber += 1
                let rendered = await renderer.render(question, settings: settings)
                // 生成中に停止・再スタートされた場合は破棄する
                guard isActive, session == sessionID else { return }
                guard let rendered else { continue }

                let item = ScheduledItem(rendered: rendered)
                scheduled.append(item)
                schedule(item)

                if scheduled.count == 1 {
                    refreshCurrent()
                }
                if state == .preparing {
                    player.play()
                    state = .playing
                    updateNowPlaying()
                } else if state == .playing && !player.isPlaying {
                    player.play()
                }
            }
            // 音声生成に失敗し続けて積む物が無くなった場合も、きちんと終了させる
            if isActive, session == sessionID, scheduled.isEmpty, !hasMoreQuestions {
                finish()
            }
        }
    }

    private func schedule(_ item: ScheduledItem) {
        let gen = generation
        let id = item.id
        player.scheduleBuffer(item.rendered.partA, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in self?.partAFinished(id: id, generation: gen) }
        }
        player.scheduleBuffer(item.rendered.partB, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in self?.partBFinished(id: id, generation: gen) }
        }
    }

    /// 和音と考える時間が終わった = 答えの読み上げが始まった。
    private func partAFinished(id: UUID, generation gen: Int) {
        guard gen == generation, scheduled.first?.id == id else { return }
        answerRevealed = true
        updateNowPlaying()
    }

    /// 1 問終了。
    private func partBFinished(id: UUID, generation gen: Int) {
        guard gen == generation, scheduled.first?.id == id else { return }
        scheduled.removeFirst()
        completedCount += 1
        if scheduled.isEmpty && !hasMoreQuestions {
            finish()
            return
        }
        refreshCurrent()
        fillQueue()
    }

    private func refreshCurrent() {
        currentQuestion = scheduled.first?.rendered.question
        answerRevealed = false
        updateNowPlaying()
    }

    /// プレーヤーを止めて、積んである問題を(現在の問題の頭から)積み直す。
    private func rescheduleAll(play: Bool = true) {
        generation += 1
        player.stop()
        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                errorMessage = "オーディオを再開できませんでした: \(error.localizedDescription)"
                return
            }
        }
        for item in scheduled { schedule(item) }
        if play { player.play() }
        needsRestart = false
    }

    private func restartCurrentQuestion() {
        rescheduleAll()
        answerRevealed = false
        updateNowPlaying()
    }

    private func finish() {
        tearDown()
        state = .finished
    }

    private func tearDown() {
        generation += 1
        player.stop()
        engine.stop()
        scheduled.removeAll()
        generator = nil
        currentQuestion = nil
        answerRevealed = false
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - オーディオセッション

    private func activateSession() throws {
        let session = AVAudioSession.sharedInstance()
        // .playback: マナーモードでも鳴り、画面ロック中も再生を続けられる
        try session.setCategory(.playback, mode: .default, options: [])
        try session.setActive(true)
    }

    private func observeSessionEvents() {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()

        // 電話・アラームなどによる中断
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: .main) { [weak self] note in
            let typeValue = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt ?? 0
            let optionsValue = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor in self?.handleInterruption(typeValue: typeValue, optionsValue: optionsValue) }
        })

        // イヤホンが外れたら一時停止(電車内で急にスピーカーから鳴らないように)
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: .main) { [weak self] note in
            let reasonValue = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ?? 0
            Task { @MainActor in
                if AVAudioSession.RouteChangeReason(rawValue: reasonValue) == .oldDeviceUnavailable {
                    self?.pause()
                }
            }
        })

        // 出力先の変更などでエンジンが止まった場合
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handleEngineConfigurationChange() }
        })
    }

    private func handleInterruption(typeValue: UInt, optionsValue: UInt) {
        guard let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
        switch type {
        case .began:
            needsRestart = true
            if state == .playing {
                player.pause()
                state = .paused
                resumeAfterInterruption = true
                updateNowPlaying()
            }
        case .ended:
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
            if resumeAfterInterruption && options.contains(.shouldResume) {
                resume()
            }
            resumeAfterInterruption = false
        @unknown default:
            break
        }
    }

    private func handleEngineConfigurationChange() {
        needsRestart = true
        if state == .playing {
            restartCurrentQuestion()
        }
    }

    // MARK: - ロック画面・イヤホン操作

    private func setUpRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skip() }
            return .success
        }
        center.previousTrackCommand.isEnabled = false
        center.changePlaybackPositionCommand.isEnabled = false
    }

    private func updateNowPlaying() {
        guard isActive else { return }
        var title = "準備中…"
        if let question = currentQuestion {
            let progress = totalCount.map { "第\(question.number)問 / \($0)" } ?? "第\(question.number)問"
            let answer = question.answer
            title = answerRevealed ? "\(progress)  \(answer.title)(\(answer.detail))" : progress
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: "コード耳トレ・\(settings.mode.label)",
            MPNowPlayingInfoPropertyPlaybackRate: state == .playing ? 1.0 : 0.0,
        ]
    }
}
