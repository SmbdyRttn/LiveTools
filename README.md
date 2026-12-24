# LiveTools

Live streaming tools written in Scheme, using [Racket](https://docs.racket-lang.org/scheme/scheme.html) on the server and
[BiwaScheme Interop](https://github.com/SmbdyRttn/Biwascheme-Interop) in the
browser. The current working component is an OBS-compatible KICK chat overlay.

## Features

- KICK chat messages received through signed webhooks and relayed through
  Server-Sent Events (SSE).
- Normalized chat messages, username colours, platform/user badges and emotes.
- Subscriber cleanup and duplicate webhook message suppression.
- Configurable message limits, order, scrolling, entrance/exit animation,
  timed expiration and cycling or randomized custom backgrounds.
- Transparent overlay for use as an OBS browser source.

## Requirements

- [Racket](https://racket-lang.org/) (full distribution).
- The Racket packages [crypto](https://pkgs.racket-lang.org/package/crypto),
  [gregor](https://pkgs.racket-lang.org/package/gregor) and
  [predicates](https://pkgs.racket-lang.org/package/predicates); an available
  OpenSSL/libcrypto installation supported by Racket's crypto library.
- Internet access: the server fetches KICK's public key at startup, and the
  overlay loads BiwaScheme Interop and KICK emote images in the browser.
- For live KICK delivery: a KICK developer application and a publicly reachable
  HTTPS webhook URL (for example, through ngrok).

Install the additional Racket packages:

```powershell
raco pkg install --auto crypto gregor predicates
```

## Running the server

Open a terminal in the repository root and run:

```powershell
racket server.scm
```

The server listens on loopback, port `8766`. Its log is written to
`server.log` in the working directory. In a separate PowerShell terminal:

```powershell
Get-Content server.log -Wait
```

| URL | Purpose |
| --- | --- |
| `http://127.0.0.1:8766/` | Homepage |
| `http://127.0.0.1:8766/chat` | Chat overlay / OBS browser source |
| `http://127.0.0.1:8766/events` | SSE chat relay |
| `POST /webhooks/kick` | KICK webhook receiver |

To inspect SSE directly:

```powershell
curl.exe -N http://127.0.0.1:8766/events
```

The connection starts with a comment and remains open for new chat messages.
No synthetic publisher runs in the production server.

## Connecting KICK

1. Create your own developer app in KICK and enable webhooks. Enable the
   event-subscription scope if applicable to your authorization flow.
2. With the production server running, start an authenticated ngrok agent from
   the repository root:

   ```powershell
   ngrok http 8766 --traffic-policy-file ngrok-policy.yml
   ```

   The supplied traffic policy is intended to allow only POST requests to
   `/webhooks/kick`. Keep the overlay and event relay local; do not expose them
   by launching an unrestricted tunnel.
3. Set the app's webhook URL to your ngrok HTTPS forwarding URL followed by
   `/webhooks/kick`. Update it if the forwarding URL changes.
4. Obtain an app access token using your own client ID and secret. Find your
   channel's broadcaster user ID, then register a webhook subscription for
   `chat.message.sent`, version 1, for that broadcaster. Check existing
   subscriptions before creating another one.

See the [KICK developer documentation](https://docs.kick.com/) and
[ngrok agent endpoint documentation](https://ngrok.com/docs/gateway/endpoints/http)
for account setup and API details.

The server verifies each webhook's signature over the original request bytes,
checks the signed timestamp and suppresses recently seen message IDs. Do not
disable these checks to test production delivery. Never commit a client secret,
access token, signing key or ngrok authentication token.

Open the overlay in your browser or use its URL as an OBS Browser Source. Send
a message to the subscribed channel and inspect the log or the ngrok request
inspector if delivery fails.

## Overlay configuration

Edit `public/chat/config.json` and reload the overlay to apply changes.

| Key | Meaning |
| --- | --- |
| `messageLimit` | Maximum number of active messages; exiting messages are not counted. |
| `messageDirection` | `"top"` or `"bottom"`: where new messages appear. |
| `messageAutoScroll` | `true` or `false`: scroll to the newest message. |
| `messageAnimationName` | `"none"`, `"fade"`, `"slide"` or `"scale"`; used for both entrance and exit. |
| `messageAnimationDuration` | Animation duration in milliseconds. |
| `messageExitTimeout` | Delay in milliseconds before removing an animated exiting message. |
| `messageLifetime` | Positive duration in milliseconds, or `false` to disable timed expiration. |
| `messageBackgroundSequence` | `"linear"` or `"random"`. |
| `messageBackgrounds` | Array of background image URLs; use `[]` for the default CSS background. |

Files under `public/chat/backgrounds/` can be referenced by a URL such as
`"/chat/backgrounds/01.svg"`. The included configuration uses seven sample SVGs.
Linear mode cycles through the list in order. Random mode starts with the
first image and independently picks the next image after each message;
consecutive messages may use the same background. To avoid cutting off an exit
animation, keep the exit timeout at least as long as the animation duration.

Customize `public/chat/styles.css` for typography, spacing and the default
message style.

## Tests

Run the automated chat-bus regression tests from the repository root:

```powershell
raco test tests/chat-bus-test.scm
```

The suite covers JSON serialization, broadcasting, explicit unsubscription,
exception cleanup, killed response threads and custodian shutdown.

For manual signed-webhook testing, start the separate test server:

```powershell
racket tests/test.scm
```

This server uses port `8767`, an ephemeral RSA key pair and
`tests/kick-test.json`. It prints two signed curl commands. Run them from the
repository root in another terminal, with the same test server still running.
Do not edit the fixture after generating the signatures.

- Fresh request: expect HTTP 200 and one publication.
- Repeat that same fresh request within the accepted timestamp window: expect
  HTTP 200 without a second publication.
- Expired request: expect HTTP 403.
- An altered body or signature should be rejected.

The test server is separate from production; its publications are observed in
its own terminal, not the production overlay. Restart it to obtain fresh
signatures if needed. Never tunnel port 8767 to the internet.

## Project structure

```text
LiveTools/
  server.scm                  Production server and HTTP routing
  server/                     Chat model, message bus, HTTP responses
  providers/                  KICK provider and future provider scaffolding
  private/                    Internal Scheme utilities
  public/                     Homepage CSS and overlay assets
    chat/
      index.htm
      script.scm
      config.json
      styles.css
      backgrounds/
      badges/
  tests/
    chat-bus-test.scm
    test.scm
    kick-test.json
  ngrok-policy.yml
  popup.example.json          Example only; popup support is not implemented
```

The application is in development. The other entry points, provider drafts
and popup/projector directories are scaffolding, not supported features;
the unused BiwaScheme provider helper is also unfinished. Run the explicit
test commands above rather than treating every Scheme file as a runnable
application or automated test. `SSE-FIX.md` is an earlier engineering note,
retained for historical context.

## Validation and licensing

This package preserves the supplied production source with the two latest
user-provided corrections, and changes the manual test paths for its new
location. Archive contents, static references and configuration/fixture
formats were inspected; the Racket runtime and live KICK integration were
not executed during packaging.

No project license has been selected in this package. Choose an appropriate
license before distributing or accepting reuse under an open-source license.
Third-party dependencies and platform marks retain their respective terms.
