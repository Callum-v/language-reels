import SwiftUI
import AVFoundation
import UIKit
import IncentivesCore
import IncentivesUI

/// One full-screen reel: looping video (or text-only timer), compact header, side controls, transcript.
/// The player model is owned by FeedView's `ReelPlayerPool`, which keeps only a few AVPlayers alive.
struct ReelView: View {
    let clip: Clip
    let isActive: Bool
    let model: ReelPlayerModel
    /// Shown once most of the reel has played.
    var win: String?

    @Environment(ProgressStore.self) private var progress
    @Environment(IncentivesStore.self) private var incentives

    var body: some View {
        ZStack {
            background
                .contentShape(Rectangle())
                .onTapGesture {
                    Haptics.soft()
                    model.togglePause()
                }

            if model.isBuffering && isActive && !model.isPaused {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.3)
                    .allowsHitTesting(false)
            }

            Image(systemName: "play.fill")
                .font(.system(size: 34))
                .foregroundStyle(.white)
                .frame(width: 92, height: 92)
                .glass(cornerRadius: 46)
                .scaleEffect(model.isPaused && isActive ? 1 : 0.7)
                .opacity(model.isPaused && isActive ? 1 : 0)
                .animation(.snappy(duration: 0.25), value: model.isPaused)
                .allowsHitTesting(false)

            // Scrims only at the top and bottom edges so faces in the middle stay clear.
            VStack(spacing: 0) {
                LinearGradient(colors: [Color.black.opacity(0.55), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 140)
                Spacer(minLength: 0)
                LinearGradient(colors: [.clear, Color.black.opacity(0.75)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 320)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 12) {
                header
                Spacer()
                HStack {
                    Spacer()
                    sideButtons
                }
                TranscriptOverlay(clip: clip, currentTime: model.currentTime, onSheetChange: { open in
                    if open {
                        model.suspendForSheet()
                    } else if isActive {
                        model.resumeAfterSheet()
                    }
                }, note: isActive && model.heardOut ? win : nil)
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, 58)
            .padding(.bottom, 12)
        }
        .overlay(alignment: .bottom) { progressBar }
        .clipped()
        .onAppear {
            installFinishHandler()
            if isActive { activate() }
        }
        .onDisappear {
            // The pool tears players down; here we only stop and bank watch time.
            if !isActive { model.pause() }
            flushWatchedSeconds()
        }
        .onChange(of: isActive) { _, active in
            if active {
                activate()
            } else {
                model.pause()
                flushWatchedSeconds()
            }
        }
        .onChange(of: ObjectIdentifier(model)) { _, _ in
            // The pool handed this slot a fresh model (the old one was pruned): rewire it.
            installFinishHandler()
            if isActive { activate() }
        }
        .onChange(of: clip) { _, _ in
            // Manifest reload changed this clip (e.g. new video URL): rebuild the player.
            installFinishHandler()
            if isActive { activate() }
        }
    }

    private func installFinishHandler() {
        let id = clip.id
        model.onLoopFinished = { [progress, incentives] in
            flushWatchedSeconds()
            progress.award(.clipWatched(id))
            incentives.record(.clipFinished(clipID: id))
        }
    }

    /// Start (or restart) this reel from the top.
    private func activate() {
        model.prepare(clip: clip)
        model.beginActivation()
        model.seek(to: 0)
        model.play()
    }

    /// Report seconds actually watched since the last flush.
    private func flushWatchedSeconds() {
        let seconds = model.takeWatchedSeconds()
        guard seconds >= 1 else { return }
        incentives.record(.clipWatched(clipID: clip.id, seconds: seconds))
    }

    // MARK: Pieces

    @ViewBuilder private var background: some View {
        if let player = model.player {
            if model.isLandscape {
                // Landscape source: blurred fill behind, whole frame visible above the subtitles.
                ZStack {
                    ReelPlayerLayerView(player: player, gravity: .resizeAspectFill, blurred: true)
                    ReelPlayerLayerView(player: player, gravity: .resizeAspect, blurred: false)
                        .padding(.top, 90)
                        .padding(.bottom, 220)
                }
                .background(Color.black)
                .ignoresSafeArea()
            } else {
                ReelPlayerLayerView(player: player, gravity: .resizeAspectFill, blurred: false)
                    .ignoresSafeArea()
            }
        } else if clip.playableURL != nil {
            // Video clip whose player isn't ready yet (or failed to load).
            Color.black
                .overlay {
                    if model.loadFailed {
                        VStack(spacing: 8) {
                            Image(systemName: "wifi.exclamationmark").font(.system(size: 32))
                            Text("Video couldn't load").font(.caption)
                        }
                        .foregroundStyle(.white.opacity(0.6))
                        .offset(y: -120)
                    }
                }
                .ignoresSafeArea()
        } else {
            LinearGradient(colors: Self.gradient(for: clip.id),
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay(alignment: .center) {
                    VStack(spacing: 8) {
                        Image(systemName: "text.bubble")
                            .font(.system(size: 40))
                        Text("Text-only clip")
                            .font(.caption)
                        ProgressView(value: min(model.currentTime / max(clip.duration, 0.1), 1))
                            .frame(width: 140)
                            .tint(.white)
                    }
                    .foregroundStyle(.white.opacity(0.6))
                    .offset(y: -120)
                }
                .ignoresSafeArea()
        }
    }

    private var progressBar: some View {
        GeometryReader { geo in
            let total = model.mediaDuration > 0 ? model.mediaDuration : clip.duration
            let fraction = min(max(model.currentTime / max(total, 0.1), 0), 1)
            ZStack(alignment: .leading) {
                Rectangle().fill(.white.opacity(0.15))
                Rectangle().fill(Theme.gradientAccent)
                    .frame(width: geo.size.width * fraction)
            }
        }
        .frame(height: 3)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Compact top line: level, short title and the CC attribution. Kept small so faces stay visible.
    private var header: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    if let level = clip.level {
                        Text("HSK \(level)")
                            .font(.caption2.bold())
                            .foregroundStyle(Theme.gold)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Capsule().fill(Color.black.opacity(0.45)))
                    }
                    Text(clip.titleZh.map { "\($0) · \(clip.title)" } ?? clip.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                if let source = clip.source, source.name != nil || source.license != nil {
                    let text = [source.name, source.license].compactMap { $0 }.joined(separator: " · ")
                    if let url = source.url {
                        Link(destination: url) {
                            Label(text, systemImage: "link")
                                .font(.caption2)
                                .lineLimit(1)
                        }
                        .foregroundStyle(.white.opacity(0.7))
                    } else {
                        Text(text).font(.caption2).lineLimit(1)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
            }
            .shadow(color: .black.opacity(0.6), radius: 3)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 2)
    }

    private var sideButtons: some View {
        VStack(spacing: 18) {
            sideButton(symbol: "gobackward", label: "Replay") {
                let start = clip.segment(at: model.currentTime)?.start ?? 0
                SoundHaptics.shared.play(.tap)
                model.seek(to: start)
                model.play()
            }
            sideButton(symbol: "tortoise.fill", label: model.isSlow ? "0.75×" : "1×",
                       highlighted: model.isSlow) {
                SoundHaptics.shared.play(.tap)
                model.toggleSlow()
            }
        }
    }

    private func sideButton(symbol: String, label: String, highlighted: Bool = false,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(highlighted ? Color.white : Theme.textPrimary)
                    .frame(width: 48, height: 48)
                    .background {
                        if highlighted {
                            Circle().fill(Theme.gradientAccent)
                        } else {
                            Circle().fill(.ultraThinMaterial)
                                .overlay(Circle().stroke(Theme.stroke, lineWidth: 1))
                        }
                    }
                Text(label)
                    .font(Theme.caption.bold())
                    .foregroundStyle(Theme.textPrimary)
            }
            .shadow(color: .black.opacity(0.4), radius: 2)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }

    static func gradient(for id: String) -> [Color] {
        let seed = id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        let hue = Double(seed % 360) / 360
        return [Color(hue: hue, saturation: 0.65, brightness: 0.45),
                Color(hue: (hue + 0.12).truncatingRemainder(dividingBy: 1), saturation: 0.7, brightness: 0.2)]
    }
}

// MARK: - Player pool

/// Owns one ReelPlayerModel per feed slot (the feed repeats clips, so slots are keyed by
/// `FeedItem.id`, e.g. "clip-1#2"), but keeps AVPlayers alive only for the reels around the
/// visible one (previous, current, next). Models far from the visible reel are dropped
/// entirely so an endless feed doesn't grow without bound.
@MainActor
final class ReelPlayerPool {
    private var models: [String: ReelPlayerModel] = [:]

    func model(for key: String) -> ReelPlayerModel {
        if let m = models[key] { return m }
        let m = ReelPlayerModel()
        models[key] = m
        return m
    }

    /// Prepare (buffer) players for `window`; release every other player, and forget
    /// models whose keys aren't in `keepModels` at all.
    func retain(window: [(key: String, clip: Clip)], keepModels: Set<String>) {
        let keep = Set(window.map(\.key))
        for (key, m) in models where !keep.contains(key) {
            if m.player != nil { m.teardown() }
            if !keepModels.contains(key) { models[key] = nil }
        }
        for slot in window { model(for: slot.key).prepare(clip: slot.clip) }
    }

    func pauseAll() {
        for m in models.values { m.pause() }
    }
}

// MARK: - Player model

@Observable @MainActor
final class ReelPlayerModel {
    var currentTime: Double = 0
    var isPaused = false
    var isSlow = false
    var isLandscape = false
    var isBuffering = false
    var loadFailed = false
    /// Real media duration once loaded (0 until then).
    var mediaDuration: Double = 0
    private(set) var player: AVQueuePlayer?

    @ObservationIgnored var onLoopFinished: (() -> Void)?
    @ObservationIgnored private var looper: AVPlayerLooper?
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var kvo: [NSKeyValueObservation] = []
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var duration: Double = 0
    @ObservationIgnored private var lastTime: Double = 0
    @ObservationIgnored private var isPlaying = false
    @ObservationIgnored private var preparedKey: String?
    @ObservationIgnored private var finishReported = false
    @ObservationIgnored private var watchedSeconds: Double = 0
    /// Media seconds actually played since this reel last became active.
    @ObservationIgnored private var watchedThisActivation: Double = 0
    @ObservationIgnored private var lastLoopCount = 0
    @ObservationIgnored private var resumeAfterSheetPending = false

    private var rate: Float { isSlow ? 0.75 : 1.0 }

    func prepare(clip: Clip) {
        let key = clip.id + "|" + (clip.playableURL?.absoluteString ?? "")
        guard preparedKey != key else { return }
        teardown()
        preparedKey = key
        duration = clip.duration
        guard let url = clip.playableURL else { return }

        let asset = AVURLAsset(url: url)
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = 4

        // Real duration + orientation from the media itself.
        Task { [weak self] in
            let seconds = (try? await asset.load(.duration))?.seconds ?? 0
            var landscape = false
            if let track = try? await asset.loadTracks(withMediaType: .video).first,
               let (size, transform) = try? await track.load(.naturalSize, .preferredTransform) {
                let r = CGRect(origin: .zero, size: size).applying(transform)
                landscape = abs(r.width) > abs(r.height) * 1.05
            }
            guard let self, self.preparedKey == key else { return }
            if seconds.isFinite, seconds > 0 {
                self.duration = seconds
                self.mediaDuration = seconds
            }
            self.isLandscape = landscape
        }

        let queue = AVQueuePlayer()
        queue.actionAtItemEnd = .advance
        let looper = AVPlayerLooper(player: queue, templateItem: item)
        self.looper = looper
        queue.defaultRate = rate
        timeObserver = queue.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.05, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            let seconds = time.seconds
            MainActor.assumeIsolated {
                guard let self else { return }
                self.handle(time: seconds)
            }
        }
        // A completed loop is the only signal that a reel was watched to the end.
        kvo.append(looper.observe(\.loopCount, options: [.new]) { [weak self] looper, _ in
            let count = looper.loopCount
            Task { @MainActor [weak self] in self?.handleLoop(count: count) }
        })
        kvo.append(looper.observe(\.status, options: [.new]) { [weak self] looper, _ in
            let failed = looper.status == .failed
            Task { @MainActor [weak self] in
                guard let self, self.preparedKey == key else { return }
                self.loadFailed = failed
            }
        })
        kvo.append(queue.observe(\.timeControlStatus, options: [.new]) { [weak self] p, _ in
            let waiting = p.timeControlStatus == .waitingToPlayAtSpecifiedRate
            Task { @MainActor [weak self] in
                guard let self, self.preparedKey == key else { return }
                self.isBuffering = waiting
            }
        })
        player = queue
    }

    func play() {
        isPaused = false
        isPlaying = true
        if let player {
            player.defaultRate = rate
            player.play()
            player.rate = rate
        } else {
            startTimer()
        }
    }

    func pause() {
        isPlaying = false
        player?.pause()
        stopTimer()
    }

    func togglePause() {
        if isPlaying {
            pause()
            isPaused = true
        } else {
            play()
        }
    }

    func toggleSlow() {
        isSlow.toggle()
        if let player {
            player.defaultRate = rate
            if isPlaying { player.rate = rate }
        }
    }

    func seek(to seconds: Double) {
        currentTime = seconds
        lastTime = seconds
        player?.seek(to: CMTime(seconds: seconds, preferredTimescale: 600),
                     toleranceBefore: .zero, toleranceAfter: .zero)
    }

    /// Call when this reel becomes the active one: allows one fresh finish report.
    func beginActivation() {
        finishReported = false
        resumeAfterSheetPending = false
        watchedThisActivation = 0
        lastLoopCount = looper?.loopCount ?? 0
    }

    /// Nearly all of it has played.
    var heardOut: Bool { currentTime >= 0 && duration > 0 && watchedThisActivation >= duration * 0.85 }

    /// How long it was on screen this time, and its length. Counting starts again.
    func takeView() -> (seconds: Double, length: Double) {
        defer { watchedThisActivation = 0 }
        return (watchedThisActivation, duration)
    }

    func takeWatchedSeconds() -> Double {
        defer { watchedSeconds = 0 }
        return watchedSeconds
    }

    /// Pause while a sheet covers the reel; remembers whether to resume.
    func suspendForSheet() {
        resumeAfterSheetPending = isPlaying
        if isPlaying { pause() }
    }

    func resumeAfterSheet() {
        guard resumeAfterSheetPending else { return }
        resumeAfterSheetPending = false
        play()
    }

    /// Reports a finish only while this reel is playing and most of it was actually watched.
    private func reportFinishIfEarned() {
        guard !finishReported, isPlaying else { return }
        guard duration <= 0 || watchedThisActivation >= duration * 0.6 else { return }
        finishReported = true
        onLoopFinished?()
    }

    private func handleLoop(count: Int) {
        guard count > lastLoopCount else { return }
        lastLoopCount = count
        reportFinishIfEarned()
    }

    func teardown() {
        stopTimer()
        kvo.forEach { $0.invalidate() }
        kvo = []
        if let timeObserver, let player { player.removeTimeObserver(timeObserver) }
        timeObserver = nil
        player?.pause()
        looper?.disableLooping()
        looper = nil
        player?.removeAllItems()
        player = nil
        preparedKey = nil
        isPlaying = false
        isBuffering = false
        loadFailed = false
        currentTime = 0
        lastTime = 0
        lastLoopCount = 0
    }

    private func handle(time: Double) {
        guard time.isFinite else { return }
        if isPlaying {
            let delta = time - lastTime
            if delta > 0, delta < 1 {
                watchedSeconds += delta
                watchedThisActivation += delta
            }
        }
        lastTime = time
        currentTime = time
    }

    // Text-only mode: a timer drives currentTime over the clip duration.
    private func startTimer() {
        stopTimer()
        let interval = 0.05
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let step = interval * Double(self.rate)
                var next = self.currentTime + step
                self.watchedSeconds += step
                self.watchedThisActivation += step
                if self.duration > 0, next >= self.duration {
                    next = 0
                    self.reportFinishIfEarned()
                }
                self.currentTime = next
                self.lastTime = next
            }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

// MARK: - AVPlayerLayer host

struct ReelPlayerLayerView: UIViewRepresentable {
    let player: AVPlayer
    var gravity: AVLayerVideoGravity = .resizeAspectFill
    var blurred = false

    final class PlayerUIView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
        let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .dark))

        override init(frame: CGRect) {
            super.init(frame: frame)
            blurView.frame = bounds
            blurView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            blurView.isHidden = true
            addSubview(blurView)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    }

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.backgroundColor = .black
        view.playerLayer.videoGravity = gravity
        view.playerLayer.player = player
        view.blurView.isHidden = !blurred
        return view
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
        if uiView.playerLayer.videoGravity != gravity {
            uiView.playerLayer.videoGravity = gravity
        }
        uiView.blurView.isHidden = !blurred
    }
}
