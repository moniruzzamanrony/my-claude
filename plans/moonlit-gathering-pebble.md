# Plan: real-time Bangla/English voice → text in `ConversationService` (mic → Silero VAD → whisper.cpp)

## Context
The VSE shell can already connect the microphone (`/accessibility`, and `/start` → `accessibility.connectAll()`), but nothing listens to it. The user wants `ConversationService` (`src/main/java/com/techvius/vse/service/ConversationService.java`, currently empty) to capture voice from the microphone, use VAD to detect when they start/stop speaking, transcribe each spoken phrase with whisper.cpp, and print the text — continuously, as a real-time conversation loop.

Decisions (from the user):
- **Whisper:** `whisper-jni` (in-process JNI bindings to whisper.cpp; no Homebrew install; CPU only).
- **Languages:** Bangla **and** English, **auto-detected per phrase** (whisper `language = "auto"`).
- **Model:** multilingual `ggml-large-v3-turbo.bin` (~1.6 GB) — needed for usable Bangla.
- **VAD:** Silero VAD (ONNX, ~2 MB) via ONNX Runtime.
- **Trigger:** `/start` begins listening, `/stop` ends it.

"Real-time" here = phrase by phrase: text appears after you stop speaking (VAD end-of-speech + whisper on the phrase). With large-v3-turbo on the CPU, expect roughly a few seconds per phrase; the status bar shows `Transcribing` meanwhile and capture keeps running, so nothing you say is lost. Word-by-word streaming is out of scope. If it's too slow, the quantized `ggml-large-v3-turbo-q5_0.bin` (~550 MB, same model, faster on CPU, small accuracy cost) is a one-line config change.

## Architecture
```
MicrophoneCheck (open 16 kHz mono 16-bit line, already)        ┌─ capture thread "vse-voice-capture"
   └─ ConversationService.start() ── reads 512-sample frames ──┤  SileroVad.probability(frame)
                                                                │  SpeechSegmenter → utterance float[]
                                                                └─ queue → transcriber thread "vse-whisper"
                                                                        WhisperTranscriber.transcribe(float[])
                                                                        → publish TranscriptEvent
VoiceConsole (@EventListener, cli) ── prints "You › …" above the prompt, refreshes status bar
```
The service layer publishes Spring events instead of depending on the CLI (keeps `service`/`voice` independent of `cli`).

## Changes

### Dependencies — `pom.xml`
- `io.github.givimad:whisper-jni:1.7.1` (bundles macOS arm64 natives; API: `WhisperJNI.loadLibrary()`, `new WhisperJNI().init(Path)`, `full(ctx, params, float[], n)`, `fullNSegments`, `fullGetSegmentText`, `ctx.close()`).
- `com.microsoft.onnxruntime:onnxruntime` (latest 1.x on Central at implementation time; includes osx-arm64).
- Native access is already enabled (`Enable-Native-Access: ALL-UNNAMED` in the jar manifest, `--enable-native-access` for `spring-boot:run`), so the JNI loads won't warn.

### Config — `src/main/resources/application.yml` + `voice/VoiceProperties.java`
`@ConfigurationProperties("vse.voice")` record, enabled with `@EnableConfigurationProperties` on it or the app class:
```yaml
vse:
  voice:
    models-dir: ${user.home}/.vse/models
    whisper-model-url: https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin
    # faster on CPU, ~550 MB: .../resolve/main/ggml-large-v3-turbo-q5_0.bin
    vad-model-url: https://raw.githubusercontent.com/snakers4/silero-vad/v5.1.2/src/silero_vad/data/silero_vad.onnx  # pin a tag; verify it exists
    language: auto            # auto-detect Bangla/English per phrase; or "bn" / "en" to force one
    threads: 0                # 0 = all cores minus 2 (leave room for capture + shell)
    vad-threshold: 0.5        # speech starts above this; ends below threshold-0.15 (Silero's default)
    min-silence-ms: 600       # silence that ends a phrase (Silero default 100 ms is too eager for sentences)
    min-speech-ms: 250        # ignore clicks/coughs
    pre-roll-ms: 300          # audio kept before speech start, so first syllable isn't cut
    max-utterance-s: 28       # force-cut long speech (whisper window is 30 s)
```

### New package `com.techvius.vse.voice`
- **`ModelStore`** — `Path ensure(String url)`: returns `models-dir/<file name>`; if missing, downloads with `java.net.http.HttpClient` (follow redirects — HF returns 302 to a CDN) to a temp file, then atomic move. Reports progress through a callback (`/start` prints "Downloading ggml-base.en.bin… 42%"). Only on first `/start`.
- **`SileroVad`** (`AutoCloseable`) — one `OrtSession` from the ONNX file. `float probability(float[] frame512)`:
  inputs `input` float32 `[1, 576]` (= 64 context samples from the previous call + 512 new), `state` float32 `[2, 1, 128]` (zeros at start), `sr` int64 scalar 16000; outputs (positional) `output` → probability, `stateN` → next state; keep last 64 samples as context. `reset()` zeroes state + context.
- **`SpeechSegmenter`** — pure Java, no I/O (unit-testable). `Optional<float[]> accept(float[] frame, float probability)`: keeps a pre-roll ring buffer; starts a phrase when p ≥ threshold; ends it after `min-silence-ms` of p < threshold−0.15; drops phrases shorter than `min-speech-ms`; force-emits at `max-utterance-s`. `reset()`.
- **`WhisperTranscriber`** (`AutoCloseable`) — loads the library once (`WhisperJNI.setLibraryLogger(null)` to silence loader output), `init(modelPath)` once (large-v3-turbo load takes a few seconds → done at the first `/start`, with an "Loading speech model…" message), then `String transcribe(float[] samples)` with `WhisperFullParams` tuned for speed/quiet: `language` from config (`"auto"` → whisper detects Bangla/English per phrase; **do not** set `detectLanguage=true` — in whisper.cpp that means "detect only, don't transcribe"), `translate=false` (keep Bangla as Bangla), `printProgress=false`, `printTimestamps=false`, `printRealtime=false`, `noContext=true`, greedy sampling (`new WhisperFullParams(WhisperSamplingStrategy.GREEDY)` — confirm enum name), `nThreads` from config. Joins segment texts, trims, drops whisper's non-speech outputs like `[BLANK_AUDIO]`, `(silence)`, `[music]`. If whisper-jni exposes the detected language id, include it in the event (`You (bn) › …`); otherwise omit. Not thread-safe → only called from the single transcriber thread.
- **`VoiceState`** enum: `IDLE, LISTENING, HEARING, TRANSCRIBING` (label + used by the status bar).
- **Events (records):** `TranscriptEvent(String text, Duration audioLength)`, `VoiceStateEvent(VoiceState state)`, `VoiceErrorEvent(String message)`.

### `service/ConversationService.java` (the user's file)
`@Service`, `DisposableBean`. Injects `MicrophoneCheck`, `ModelStore`, `VoiceProperties`, `ApplicationEventPublisher`.
- `void start(Consumer<String> progress)` — throws a clear exception if the mic isn't connected; ensures both models (download on first run); lazily creates `WhisperTranscriber` + `SileroVad` (kept loaded across start/stop; model load is the slow part); `line.start()`; starts the capture thread and a single-thread transcriber executor with a small bounded queue (drop oldest + warn if whisper falls behind).
- Capture loop: `line.read(buf, 0, 1024)` → 512 little-endian shorts → floats in [-1, 1] → `vad.probability` → `segmenter.accept` → publish `HEARING`/`LISTENING` state changes; finished phrase → queue → transcribe → publish `TRANSCRIBING`, then `TranscriptEvent` (if non-empty). Read ≤ 0 or line closed (mic disconnected via `/accessibility`) → stop and publish `VoiceErrorEvent("Microphone disconnected")`.
- `void stop()` — stop the capture thread, `line.stop(); line.flush()`, discard any half-captured phrase, let a phrase already being transcribed finish, publish `IDLE`. `boolean isListening()`, `VoiceState state()`.
- `destroy()` → `stop()` and close the transcriber + VAD (frees native memory).

### Small changes to existing code
- **`accessibility/MicrophoneCheck.java`** — add `Optional<TargetDataLine> line()` returning the open line while connected (already opened in the right 16 kHz / 16-bit / mono format by `connect()`, so no second open).
- **`cli/ConsoleOut.java`** — add `attach(LineReader)` / `detach()`; when a reader is attached and `isReading()`, print via `reader.printAbove(...)` so background output (transcripts) appears above the prompt without breaking what the user is typing; add `transcript(String)` style (`🗣` avoided for width; e.g. cyan `You ›` + text).
- **`cli/InteractiveShell.java`** — `consoleOut.attach(reader)` after the reader is built; `detach()` in `finally`.
- **New `cli/VoiceConsole.java`** — `@EventListener`s: `TranscriptEvent` → `consoleOut.transcript(text)`; `VoiceStateEvent` → `statusBar.requestRefresh()`; `VoiceErrorEvent` → `consoleOut.error(...)`.
- **`cli/LiveStatusBar.java`** — render `◆ Voice ● Listening / Hearing / Transcribing` (from `ConversationService.state()`); make the existing poll-safe refresh public as `requestRefresh()` (uses the reader-widget path when reading).
- **`cli/command/StartCommand.java`** — after `accessibility.connectAll()`: `conversation.start(progress -> out.info(progress))`; on success set `RUNNING` and print "Listening… speak and your words will appear here"; on failure print the error and leave status `STOPPED` (currently it sets RUNNING before connecting — reorder).
- **`cli/command/StopCommand.java`** — `conversation.stop()` before `accessibility.disconnectAll()`.

### Test — `src/test/java/com/techvius/vse/voice/SpeechSegmenterTest.java`
Feed synthetic frames/probabilities: silence → no phrase; speech 1 s + silence 700 ms → one phrase with pre-roll; speech 150 ms → dropped; 30 s continuous speech → force-cut at max. (No models/network needed.)

## Risks / unknowns to check first (implementation step 1: a spike)
1. **whisper-jni on Apple Silicon** is built but "not tested on macOS arm64" by its maintainers, and it bundles an older whisper.cpp — confirm it loads **ggml-large-v3-turbo** (v3 128-mel format, 4 decoder layers). Spike: load library + model, transcribe a generated English clip and (if a Bangla `say` voice exists, `say -v '?' | grep bn`) a Bangla clip, and time it. If it fails or is unusably slow on the M5 CPU, stop and come back to the user (fallbacks: the q5_0 model, or Homebrew `whisper-server` on the GPU).
2. **Bangla quality**: auto-detect can misjudge very short phrases (one or two words) — acceptable; forcing `language: bn` is the fix if it happens a lot. Bengali script prints fine in modern terminals.
3. **whisper.cpp native log lines** (model loading) may print to stderr and clutter the shell; check during the spike. Mitigation if needed: load the model at `/start` before the prompt resumes, or redirect via whisper-jni's logger if it exposes one.
4. **Silero model version/IO names** (`input`/`state`/`sr` → `output`/`stateN`, 576-sample input with 64-sample context) — verify with `session.getInputNames()` in the spike.
5. **Microphone permission**: first `/start` triggers the macOS permission prompt for the terminal app; if denied the line delivers silence → no speech detected (mention in the start message).
6. **Postgres** is currently out of connections (10 leftover `spring-boot:run` sessions); unrelated, but the app won't start with DB schema init on — close those sessions or run with `-Dspring.ai.vectorstore.pgvector.initialize-schema=false` for testing.

## Verification
1. `./mvnw clean install` — compiles; `SpeechSegmenterTest` + existing context test pass (context test must not need models: `ConversationService` loads nothing until `start()`).
2. Spike/offline check (no mic): `say -o /tmp/…/hello.aiff "Hello, this is a test of the virtual software engineer"` → `afconvert -f WAVE -d LEI16@16000 -c 1` → a throwaway main (scratchpad) runs SileroVad + SpeechSegmenter + WhisperTranscriber over the WAV with 1 s of silence padding → prints one phrase ≈ the spoken sentence; repeat with a Bangla clip if a Bangla voice is available; note the time per phrase.
3. Real run in a terminal: `./mvnw -q spring-boot:run` → `/start` → first run downloads models (~1.6 GB, progress shown) and loads the speech model, macOS asks for mic permission → status bar shows `Voice ● Listening`; speak an English sentence, then a Bangla one → `Hearing` while speaking, `Transcribing`, then `You › <sentence>` appears above the prompt in the right script (Latin / Bengali) while typing still works; `/stop` → `Voice` idle, mic released (orange indicator off); `/accessibility` → Disconnect while listening → "Microphone disconnected" error, no crash; `exit` → clean shutdown.
