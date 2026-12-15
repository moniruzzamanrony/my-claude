# Speaker device: check the audio output and choose where VSE speaks (e.g. into a call)

## Context
Today `AudioPlayer` (`voice/AudioPlayer.java`) opens the system default output for every line, with no check
and no choice. You want the output handled like the microphone, so VSE can **speak in a call**: it checks that
an output exists, you choose which output VSE speaks through, and call participants hear it.

On this Mac, Java sees these outputs: `MacBook Pro Speakers`, `VA27AQSE` and `Microsoft Teams Audio`, all able
to play 16 kHz mono. To be heard in a call, VSE has to speak into a **virtual device** that the call app uses as
its microphone:
- **Any call app** (Zoom, Meet, Teams): install BlackHole (`brew install blackhole-2ch`), choose `BlackHole 2ch` as
  VSE's speaker, and choose `BlackHole 2ch` as the microphone in the call app.
- Limitation, stated up front: participants then hear **only VSE, not you**. Mixing your voice in needs a later step,
  for example VSE passing your microphone through to BlackHole. That is not part of this plan.

## Approach

### 1. `accessibility/SelectableDevice` (new interface)
A device that is one of several on this machine:
- `List<String> choices()`
- `Optional<String> selected()` (empty means the system default)
- `void select(String choiceOrNull)`

It's generic, so the microphone can implement it later.

### 2. `accessibility/SpeakerCheck` (new, `@Component @Order(2)`, built like `MicrophoneCheck`)
`implements AccessibilityCheck, SelectableDevice, DisposableBean`. Lombok `@RequiredArgsConstructor` with
`@Value("${vse.accessibility.speaker-device:}") private final String configuredDevice`. The running selection
starts from that setting.
- `name()` → "Speaker".
- `choices()`: names of the `AudioSystem.getMixerInfo()` mixers that support a 16 kHz mono 16-bit `SourceDataLine`.
  The "Port …" and "Default Audio Device" aliases are dropped.
- `available()`: the selected device (or the default one) supports that line. It never opens anything.
- `connect()`: opens a `SourceDataLine` on the selected mixer (or `AudioSystem.getSourceDataLine` for the default)
  at 16 kHz mono with a 0.5 s buffer, and **keeps it open** until `disconnect()`. Returns false when the device is
  missing or busy; `details()` then says why ("BlackHole 2ch not found; outputs: …").
- `details()`: "MacBook Pro Speakers · 16 kHz mono" when connected, otherwise the list of outputs.
- `Optional<SourceDataLine> line()` for `AudioPlayer`.

### 3. `AccessibilityService.connect(device, choice)` (new overload)
- Calls `select(choice)` on a `SelectableDevice`.
- Disconnects first if it is already connected.
- Connects, and publishes `DeviceStateEvent` (same as `connect(device)`).

### 4. `cli/command/AccessibilityCommand`
When you choose **Connect** on a `SelectableDevice`, it asks a third question with a radio list: "Speak through which
output?", offering "System default" plus `choices()`, with the current selection marked. Then it calls
`accessibility.connect(device, choice)`. "Connect all" keeps each device's current selection.

### 5. `voice/AudioPlayer`
- Writes into `SpeakerCheck.line()` instead of opening its own line. If no speaker is connected it throws
  `IllegalStateException("Speaker is not connected; connect it with /accessibility")`.
- Per line: `start()`, write in 100 ms chunks, `drain()`. `stop()` flushes and stops the shared line, and the next
  `play()` starts it again.
- If a voice's sample rate differs from the line's 16 kHz, it resamples linearly (small pure method). MMS is 16 kHz,
  so this is a safety net.

### 6. `service/SpeakingService.start`
Like `HearingService.start` with the microphone, it fails fast when the speaker isn't connected:
`IllegalStateException("Speaker is not connected; connect it with /accessibility")`. `StartCommand` already calls
`accessibility.connectAll()` first, so the Speaker connects automatically with the configured or default device.

### 7. Picked up automatically
The status bar, the banner and the `/accessibility` list render every `AccessibilityCheck`, so **Speaker ● Connected**
appears with no extra wiring, and device events already redraw the bar.

### 8. `application.yml`
```yaml
vse:
  accessibility:
    speaker-device:   # empty = system default. To speak in a call: "BlackHole 2ch" (and pick it as the call app's mic)
```
Plus a short comment on the BlackHole setup and the "they hear only VSE" limitation.

## Files
- new: `accessibility/SelectableDevice.java`, `accessibility/SpeakerCheck.java`
- edit: `accessibility/AccessibilityService.java`, `cli/command/AccessibilityCommand.java`, `voice/AudioPlayer.java`,
  `service/SpeakingService.java`, `application.yml`

## Verification
- Unit tests:
  - `AudioPlayerTest`: resampling (length, end values), PCM conversion clamps to [-1, 1].
  - `AccessibilityServiceTest`: `connect(device, choice)` selects, reconnects and publishes `DeviceStateEvent`.
  - `SpeakingServiceTest`: `start` throws when the speaker isn't connected.
- `./mvnw test`, which includes the Spring context test.
- Read-only check that `SpeakerCheck.choices()` lists this Mac's outputs (Speakers, VA27AQSE, Teams Audio).
- Manual, by you:
  1. `/accessibility` → Speaker → Connect → "MacBook Pro Speakers" → `/start`, speak, and hear it back.
  2. Install BlackHole, select it in `/accessibility` and as the call app's microphone, and check that a participant
     hears VSE.
