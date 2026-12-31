# LiveTools

Live streaming tools written in Scheme, using Racket on the server and
[BiwaScheme Interop](https://github.com/SmbdyRttn/Biwascheme-Interop) in the
browser. The current working component is an OBS-compatible KICK chat overlay.

**Version:** 0.2.0 — development pre-release.

## Features

- KICK chat messages received through signed webhooks and relayed through
  Server-Sent Events (SSE).
- Normalized chat messages, username colours, platform/user badges and emotes.
- Platform-aware overlay rendering, with a reusable badge builder, isolated
  KICK emote handling and a plain-text fallback for unsupported platforms.
- Subscriber cleanup and duplicate webhook message suppression.
- Local browser-based settings with validated JSON persistence and live updates
  across connected overlays.
- Configurable message limits, order, automatic scrolling, entrance/exit
  animations, timed expiration and custom backgrounds.
- Badges and username above a separate message-content block, with automatically
  expanding message boxes for longer text.
- Launcher-managed server and ngrok processes, with session restart and
  termination from the homepage and overlay reset from the settings page.
- Reusable Scheme base and browser utility modules, using BiwaScheme Interop
  0.8.3-interop.4.

## Requirements

- [Racket](https://racket-lang.org/) (full distribution), including `racket`
  and `raco`.
- The Racket packages [crypto](https://pkgs.racket-lang.org/package/crypto),
  [gregor](https://pkgs.racket-lang.org/package/gregor) and
  [predicates](https://pkgs.racket-lang.org/package/predicates).
- An available OpenSSL/libcrypto installation supported by Racket's crypto
  library.
- Internet access: the server fetches KICK's public key at startup; the browser
  loads the Interop runtime and KICK emote images.
- For live KICK messages: a KICK developer application and a publicly reachable
  HTTPS webhook URL, such as one provided by an authenticated ngrok agent.

Install the additional Racket packages:

```powershell
raco pkg install --auto crypto gregor predicates
```

## Setup and launch

Run commands from the repository root. The following examples use PowerShell
on Windows.

### Configure the launcher

Copy the provided example:

```powershell
Copy-Item launch.example.json launch.json
```

Edit `launch.json` to contain the full executable paths for your installation:

```json
{
  "racket_path": "C:/Program Files/Racket/Racket.exe",
  "ngrok_path": "C:/Users/YOUR_USERNAME/AppData/Local/Microsoft/WindowsApps/ngrok.exe"
}
```

The ngrok example is a Windows execution-alias location; use the actual path
on your machine. PowerShell's `Get-Command ngrok` can help locate it. Forward
slashes in JSON avoid escaping Windows path separators.

`launch.json` is intentionally gitignored. Do not commit your local paths.
The launcher reads this file at startup, so changing paths does not require
recompilation.

### Run or compile the launcher

Make sure ngrok has been installed and authenticated first.

Run from source:

```powershell
racket launch.scm
```

Or compile the launcher and execute it:

```powershell
raco exe launch.scm
.\launch.exe
```

The launcher starts both `server.scm` and ngrok. The compiled executable still
requires the supplied source/configuration files and the configured Racket
and ngrok executables. Run it from the repository root.

Use a single production instance. Do not start a second server or ngrok
process manually while the launcher is managing them.

### Run manually instead

For local development without the launcher:

```powershell
racket server.scm
```

For live webhook delivery, start ngrok separately in another terminal:

```powershell
ngrok http 8766 --traffic-policy-file ngrok-policy.yml
```

The server listens on loopback port 8766. Its log is written to `server.log`:

```powershell
Get-Content server.log -Wait
```

The launcher is required for the restart control to relaunch Racket and for
ending the session to stop both managed processes. A standalone server can
terminate, but does not supervise ngrok or relaunch itself.

## Local interface

| URL or endpoint | Purpose |
| --- | --- |
| `http://127.0.0.1:8766/` | Homepage; restart/end session |
| `http://127.0.0.1:8766/chat` | Chat overlay / OBS Browser Source |
| `http://127.0.0.1:8766/settings` | Chat settings; reset overlay and end session |
| `http://127.0.0.1:8766/events` | SSE message and control relay |
| `GET /chat/config.json` | Current overlay configuration |
| `POST /settings` | Validate and persist configuration |
| `POST /chat/reset` | Broadcast an overlay reset |
| `POST /restart` | Request a managed server restart |
| `GET /quit` | End the server session |
| `POST /webhooks/kick` | KICK webhook receiver |

### Session controls

- **Reset Overlay:** clear all connected overlays and reset their live background
  index; saved settings are not modified.
- **Restart Session:** restart the Racket server through the launcher while
  leaving the running ngrok process in place. Connected overlays can reconnect.
- **End Session:** end the server, allowing the launcher to stop ngrok and exit.

To observe incoming events directly:

```powershell
curl.exe -N http://127.0.0.1:8766/events
```

The stream starts with a connection comment. Ordinary chat messages are sent as
default SSE messages. Successful settings updates emit `config-updated`;
overlay resets emit `overlay-reset`.

No synthetic message publisher runs in the production server.

## Platform support

KICK remains the only supported live chat provider in v0.2.0. The server
normalizes messages with a platform identifier, and the overlay passes that
identifier to the browser platform layer. Unsupported platform identifiers
render plain text without KICK-specific badges or emotes. This is a rendering
fallback, not a new message source or webhook endpoint.

The browser platform entry point is `public/scheme/platform.scm`, which loads
the shared badge module and KICK-specific rendering module. Server providers
remain under `providers/`. Rumble and other integrations are future work.

## Connecting KICK

1. Create your own developer app in KICK and enable webhooks. Enable the
   event-subscription scope if applicable to your authorization flow.
2. Start the launcher (or the server and ngrok manually) using the supplied
   traffic policy.
3. Set the app's webhook URL to your ngrok HTTPS forwarding URL followed by
   `/webhooks/kick`. Update the webhook URL if the forwarding address changes.
4. Obtain an app access token using your own client ID and secret. Find your
   channel's broadcaster user ID, then register a webhook subscription for
   `chat.message.sent`, version 1, for that broadcaster. Check existing
   subscriptions before creating another one.

See the [KICK developer documentation](https://docs.kick.com/) and
[ngrok agent endpoint documentation](https://ngrok.com/docs/gateway/endpoints/http)
for account setup and API details.

The server verifies webhook signatures over the original request bytes, checks
the signed timestamp and suppresses recently seen message IDs. Do not disable
these checks when testing delivery.

**Keep the management interface local.** The supplied ngrok traffic policy
allows only POST requests to the KICK webhook path; the homepage, settings,
overlay, SSE and session controls must not be publicly exposed. These local
management routes are not authenticated. Never start an unrestricted tunnel
or commit a client secret, access token, private key or ngrok authentication
token.

Open the overlay in a browser or add its URL to an OBS Browser Source. Send a
message to the subscribed channel and inspect the log or ngrok request
inspector if delivery fails.

## Overlay configuration

Open `/settings` to configure the overlay. Saving valid settings updates
`public/chat/config.json` and notifies connected overlays without refreshing
the page. Invalid requests return HTTP 400 without modifying the file or
notifying clients.

| Key | Meaning |
| --- | --- |
| `messageLimit` | Positive whole number; maximum active messages. Exiting messages are not counted. |
| `messageDirection` | `"top"` or `"bottom"`: where new messages appear. |
| `messageAutoScroll` | `true` or `false`: scroll to the newest message. |
| `messageAnimationName` | `"none"`, `"fade"`, `"slide"` or `"scale"`; entrance and exit animation. |
| `messageAnimationDuration` | Positive whole-number animation duration in milliseconds. |
| `messageExitTimeout` | Non-negative whole-number delay in milliseconds before removing an exiting message. |
| `messageLifetime` | Lifetime in milliseconds; `0` disables expiration. The server also accepts `false`. |
| `messageBackgroundSequence` | `"linear"` or `"random"`. |
| `messageBackgrounds` | Array of background image URLs; use `[]` for the default CSS background. |

Files under `public/chat/backgrounds/` can be referenced using a URL such as
`"/chat/backgrounds/01.svg"`. The included configuration uses seven sample
SVGs. Serve images through LiveTools or use accessible image URLs; a browser
cannot load arbitrary local `file://` paths from an HTTP page.

Linear mode cycles in order. Random mode starts with the first image and
independently chooses the next image after each message, so consecutive
messages may use the same background. Changing the list or sequence mode
resets the live index. To avoid cutting off an exit animation, keep the exit
timeout at least as long as the animation duration.

Customize `public/chat/styles.css` for typography, spacing, message dimensions
and background styling.

## Tests

Run the compilation checks and automated chat-bus regression tests:

```powershell
raco make server.scm launch.scm
raco test test/chat-bus-test.scm
```

The chat-bus suite contains five tests covering JSON serialization,
broadcasting, explicit unsubscription, exception cleanup, terminated workers
and custodian shutdown.

For signed webhook testing, run the separate test server from the repository
root:

```powershell
racket test/test.scm
```

It uses port 8767, an ephemeral RSA key pair and `test/kick-test.json`.
Execute the generated curl commands from the repository root in another
terminal while the test server is running. Do not edit the fixture after
generating signatures.

- Fresh request: HTTP 200 and one publication.
- Duplicate of the fresh request within the accepted time window: HTTP 200
  without another publication.
- Expired request: HTTP 403.
- Altered request body or signature: rejected.

The test server is separate from production; observe its publications in its
own terminal. Never tunnel port 8767 to the internet.

Use the [configuration regression checklist](test/CONFIGURATION-CHECKLIST.md)
for configuration, multi-overlay, animation, background, session control
and persistence checks.

## Project structure

```text
LiveTools/
  launch.scm
  launch.example.json
  server.scm
  server/                  Chat model, message bus, HTTP responses
  providers/               KICK provider and future provider scaffolding
  private/                 Internal Scheme utilities
  public/
    home.css
    chat/                  Overlay, default configuration, backgrounds and badges
    settings/              Configuration UI
    scheme/                Reusable Scheme and browser utility modules
      platform.scm         Browser platform module loader
      platform/
        badge.scm           Shared badge building and platform dispatch
        providers/
          kick.scm          KICK emote rendering
  test/                    Automated tests and manual regression checklist
  ngrok-policy.yml
  VERSION
  CHANGELOG.md
  LICENSE
```

The other provider drafts and root entry points are development scaffolding,
not supported features. `SSE-FIX.md` is retained as a historical engineering
note.

Browser-side Scheme sources under `public/` must use LF line endings. In
VS Code, select **LF** rather than **CRLF** in the bottom-right status bar
before saving these files. The Git attributes rule applies only to these
client scripts; server-side Racket modules do not require this restriction.

## License

See [LICENSE](LICENSE) for redistribution, copyright and disclaimer terms.
Third-party dependencies and platform marks retain their respective terms.
