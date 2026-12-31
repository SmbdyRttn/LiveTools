# Configuration regression checklist

Run from the repository root on a machine with Racket, the required packages
and Internet access. Back up `public/chat/config.json` before testing changes.
Use a single production server on port 8766 and the separate signed test
server on port 8767 only for its own tests.

## Browser and public webhooks

- [x] Start `racket server.scm`; open `/chat` and `/settings`. Confirm no
  Scheme parser or runtime errors in the browser console.
- [x] Open two overlay windows. Deliver real messages from the subscribed
  KICK channel and verify both receive them; check text, colours, platform
  and user badges, and mixed text/emotes.
- [x] Close one overlay; continue sending messages and check the remaining
  overlay and subscriber cleanup in the server log.
- [x] Run `curl.exe -N http://127.0.0.1:8766/events` in another terminal.
  Saving valid settings should emit `event: config-updated` with `data: {}`;
  ordinary chat messages should continue as default SSE messages.
- [x] If using ngrok, confirm the configured public webhook URL works and
  that GET /settings, POST /settings, GET /chat and GET /events are rejected
  by the public tunnel. Test against a harmless configuration or use an
  invalid empty JSON object for a POST check; do not submit real credentials.

## Direction, limit, animations and timers

- [x] Set direction bottom, limit 10, lifetime 0, and send distinct messages
  A, B, C. Switch to top without refreshing: visible order C, B, A; DOM
  order A, B, C. Send D: D appears at the top.
- [x] Switch back to bottom: visually A, B, C, D; send E: E appears at the
  bottom. No message should be recreated, lost or duplicated.
- [x] With five active messages, change the limit to 2 without sending
  another message. A, B and C should exit; D and E should remain. Raise
  the limit and verify removed messages do not reappear.
- [x] Repeat limit reduction with direction top, and while messages are
  already exiting. The oldest active messages must be removed.
- [x] Test each animation (none, fade, slide, scale) for both entrance and
  removal. Set exit timeout 0 and confirm it can be saved; use a timeout at
  least equal to animation duration when testing visible exits.
- [x] Test expiration with a positive lifetime, then disable it with zero.
  Existing scheduled timers must not restart when settings are saved.
- [x] Set auto-scroll false, save, reload the settings page and confirm the
  checkbox remains unchecked. Enable it and repeat. Test actual scrolling
  with enough content to overflow the overlay.

## Backgrounds and validation

- [x] Add and remove paths; confirm previews and removal buttons correspond
  to the intended items. Save and reload settings to verify persistence.
- [x] Confirm linear sequences cycle, random sequences select valid images,
  and no backgrounds results in the default CSS style.
- [x] With seven images in linear mode, send four messages so the next
  background index is 4. Reduce the list to one image and save while the
  overlay is connected. The next message must appear using that image,
  without refreshing or raising an index error.
- [x] Clear all backgrounds, save, send a message, then add one background
  and save again. Verify subsequent messages display the new image.
- [x] Change only the message limit during a linear cycle; verify it does
  not reset the background sequence. Change the list or sequence and
  verify the next message starts at the first image.
- [x] Confirm zero lifetime and zero exit timeout save successfully.
  Attempt negative durations or lifetime, zero limit or animation
  duration, and fractional numeric values. The UI must reject them.
- [x] Send invalid settings directly to the local POST endpoint: missing
  body, malformed JSON, empty object, unknown property and invalid values.
  Expect HTTP 400, no file changes and no config notification.
- [x] Stop and restart the server. Confirm saved settings and all nine
  properties persist; test a new incoming message after restart.

Restore the backed-up configuration when finished. Restart or reload the
overlay after restoring it manually. Record the results before publishing.

## Launcher, session controls and message layout

- [ ] Copy `launch.example.json` to `launch.json`, configure both executable
  paths, and run the launcher from source and as a compiled executable.
- [ ] Confirm one production server and one ngrok process start.
- [ ] From settings, reset the overlay; all connected overlays clear
  immediately and their live background indices return to zero. Saved settings
  remain unchanged and new messages display normally.
- [ ] Use Restart Session on the homepage; Racket restarts, ngrok remains
  running, settings persist and connected overlays reconnect.
- [ ] Use End Session; the launcher terminates both managed processes.
- [ ] Confirm session management endpoints are not publicly accessible through
  the ngrok tunnel.
- [ ] Verify short and long messages, uninterrupted strings and emotes.
  Badges and username remain above the message body and taller boxes fit the
  complete text in both display directions.
## v0.2.0 platform rendering (pre-release)

- [ ] On a fresh launch or hard refresh, the overlay starts empty and the
  browser console reports no loading or unbound-procedure errors.
- [ ] Send live KICK messages with plain text, user badges, colours, multiple
  emotes and long text; confirm appearance matches the v0.1.1 baseline.
- [ ] Open two overlays and confirm both receive and render the same messages.
- [ ] Test unsupported-platform fallback temporarily by appending this call
  to the end of `public/chat/script.scm`, then hard-refreshing the overlay:

  ```scheme
  (add-message! "TEST"
                "TestUser"
                "<b>Plain text</b> [emote:5756666:Test]"
                "#00FF00"
                '())
  ```

  Confirm the text is literal, no KICK badges or emote images are rendered,
  and the username colour is applied. Remove the temporary call and refresh
  again. No test message should remain in the release source.
- [ ] Re-run the previous settings, reset, restart, animation, background
  and layout regressions against this release candidate.
- [ ] Confirm only the KICK webhook route is accessible through ngrok.
