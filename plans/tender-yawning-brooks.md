# Recognise colleagues by voice (`colleague_voice`, pgvector)

## Context
VSE treats everyone who talks to it as one anonymous "User". You want it to know *who* is speaking:
- Each voice gets a voice embedding, stored in a pgvector table `colleague_voice(org_id, name, embedding)`.
- When VSE hears a voice it doesn't know, it asks the person's name during the conversation and saves it.
- From then on, it recognises that person.

Ollama has no speaker-recognition model, so this adds a small ONNX model next to the Silero VAD.

Decided with you:
- The model is **bundled** in the app.
- VSE asks the name **after answering** the request.
- It stores **several samples per person**, up to 5.

## The voice model: WeSpeaker ResNet34-LM
- **File:** `voxceleb_resnet34_LM.onnx`, 26.5 MB, from https://huggingface.co/Wespeaker/wespeaker-voxceleb-resnet34-LM
  (`resolve/main/voxceleb_resnet34_LM.onnx`).
- **Licence:** CC-BY-4.0, so `prerequisite.md` gets the attribution.
- **Bundling:** save it as `src/main/resources/models/speaker_resnet34_lm.onnx` and record its SHA-256 in the loader,
  like `silero_vad.onnx`.
- **Interface:** input `feats [batch, frames, 80]`, output `embs [batch, 256]` (not normalised; we compute cosine
  similarity).
- **Features, computed in Java** (from WeSpeaker `infer_onnx.py`):
  - samples × 32768, then Kaldi fbank with 80 mel bins, 25 ms frames every 10 ms, no dither, Hamming window, no energy;
  - Kaldi defaults: remove DC, pre-emphasis 0.97, FFT 512, power spectrum, low frequency 20 Hz, log;
  - then subtract the mean over time.

## Code
- **`model/speaker/SpeakerModel.java`** (new `@Component`, modelled on `model/vad/VoiceActivityModel.java`):
  - `load()` / `unload()` / `isLoaded()`. `Brain.wakeUp` loads it next to the VAD, and `Brain.sleep` unloads it.
  - `Optional<float[]> embed(float[] samples16k)`: fbank, then ONNX, then an L2-normalised 256-vector. It returns empty
    for less than 1 s of speech, which is too short to tell voices apart.
  - The fbank is a private nested helper in the same class (no extra class).
- **`HearingService.transcribeLoop`:** after `brain.hear`, compute `speaker.embed(phrase)` (a few tens of ms) and put
  it on the event: **`HearingEvent(text, audio, took, float[] voice)`**, where `voice` may be null.
- **`VoiceEventListener`:** the turn keeps the voices of its phrases. When it sends the turn, it passes the voice of
  the longest phrase.
- **`agent/Input`:** becomes **`Input(uuid, text, float[] voice)`**. `Input.of(text)` (typed in the shell) has voice
  null; `Input.of(text, voice)` is for heard speech.
- **`persistence/colleague/ColleagueVoice.java`** (new entity extending `BaseModel`, table `colleague_voice`): `org_id`
  (`@ManyToOne Organization`), `name`, `embedding` (`@JdbcTypeCode(SqlTypes.VECTOR) @Array(length = 256)
  float[]`).
  - Add the `org.hibernate.orm:hibernate-vector` dependency, so `ddl-auto: update` creates the `vector(256)` column.
  - If Hibernate can't create it, fall back to a native `CREATE TABLE IF NOT EXISTS` on first use.
- **`ColleagueVoiceRepository`** (Spring Data):
  - a native nearest-match query in the organization:
    `select … order by embedding <=> cast(:voice as vector) limit 1`, with similarity `1 - distance`;
  - `countByOrganizationAndNameIgnoreCase`.
- **`ColleagueVoiceService`** (new `@Service`):
  - `Optional<String> identify(Organization, float[] voice)` returns the closest name when its similarity is at least
    `vse.voice.speaker-threshold`.
  - `remember(Organization, name, float[] voice)` saves a sample when that person has fewer than 5.
- **`VseOrchestrator`:**
  - **Every turn with a voice** is looked up with `identify` (the employee's organization).
    - **Known:** memory lines become `"Rony: …"` instead of `"User: …"`, and the prompt says
      "You're talking with Rony." It also adds a sample (`remember`) while that person has fewer than 5.
    - **Unknown, first time this session:** after the answer VSE says something like "By the way, I don't think
      we've met. What's your name?" It keeps that voice as `askingName`, and the asked voices are remembered for the
      session so it doesn't nag.
  - **The next turn, while `askingName` is set:**
    - It goes straight to `brain.askJson` with the schema `{name}`. The motive detector is skipped.
    - **Name found:** `remember(org, name, askingName voice)`, plus this reply's voice if it's the same person
      (similarity ≥ threshold). VSE says "Nice to meet you, Rony."
    - **No name** (they ignored it, or asked something else): VSE drops the question and handles the turn as usual.
  - **No employee or no voice** (typed input): nothing changes.
  - Names come from the employee's organization (`employee.getOrganization()`).
- **Config:** `vse.voice.speaker-threshold`, default set from the calibration below; the starting estimate is about
  0.5. Docs go in `prerequisite.md`, plus the CC-BY attribution.

## Verification
- `./mvnw test`: the existing tests still compile and pass. `HearingEvent`/`Input` callers are updated. No new tests,
  per your rule.
- **Calibration and accuracy:** run `SpeakerModel.embed` on the 151 recordings of your voice in `~/.vse/recordings`
  for the same-speaker similarities. For other speakers, use the same sentences spoken by 3 or 4 different
  `lfm3-omni` voices. Pick the threshold between the two distributions, and report both, the false-match rate and
  the time per embedding.
- **Database:** check that the table is created as `vector(256)`. Then, rolled back: `remember` 2 people, and check
  that `identify` returns the right name for new samples and nothing for a third voice.
- **Conversation flow**, with a real Brain and voices from recordings:
  - an unknown voice → answer, then "What's your name?";
  - the reply "I'm Rony" → saved, then "Nice to meet you, Rony.";
  - the next phrase in the same voice → recognised as Rony;
  - a phrase in a TTS voice → unknown, asked once.
- **Not testable here:** several real people talking to it live.
