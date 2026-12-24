# SSE disconnect cleanup

This package is based on the supplied server(1).zip.

## Changes

- `server.scm`: remove the raw Scheme hash diagnostic from the SSE stream;
  flush the initial SSE comment before waiting for messages; keep the existing
  JSON event format and loop; remove the invalid `(length queue)` diagnostic.
  An asynchronous channel is not a list. The subscriber count is logged by the
  chat bus at the point where a registry entry is actually removed.
- `server/chat-bus.scm`: associate each queue with its owning response thread,
  preserve explicit unsubscription, and remove dead workers before publication
  or registration. This avoids depending solely on `dynamic-wind` when a worker
  is forcibly terminated by the web server. No new background threads and no
  changes to the three existing public chat-bus functions.
- `tests/chat-bus-test.scm`: regression coverage for serialization, normal
  delivery and unsubscribe, exception unwinding, forced thread termination,
  and custodian shutdown followed by reconnection.
- Removed compiled DrRacket caches from the delivery; unrelated sources and
  assets are unchanged.

The uploaded server contained an invalid cleanup diagnostic, so its absent
output did not prove that the queue remained registered. Racket's documented
thread/custodian semantics also expose a separate lifetime defect in the old
queue-only registry. The cleanup fallback removes dead entries on the next
publish or subscribe, rather than creating a watcher for every connection.
With the current five-second test publisher, pruning should be visible on the
next publication once the response worker has terminated. In a completely idle
bus a dead entry is retained until the next publish or subscribe.

## Local verification

From the extracted directory, with the existing Racket dependencies installed:

```powershell
raco test tests/chat-bus-test.scm
racket server.scm
```

In another terminal:

```powershell
curl.exe -N -v http://127.0.0.1:8766/events
```

Confirm that the stream starts with a comment, then receives consecutive
`data:` events containing valid JSON followed by a blank line.

Open two chat windows. Both should receive messages. Close one and confirm
that remaining subscribers drops to one after the worker terminates and the
next publication occurs. The other window must continue receiving messages.
Close it and confirm that the count drops to zero. Reopen a window and verify
that the stream still receives messages.

Racket may still log the underlying TCP connection abort on disconnect. That
log is not in itself evidence that queue cleanup failed; it is deliberately
not suppressed by the application.

## Validation status

The patch and archive were checked structurally, but the execution environment
did not have Racket installed and its configured package repository could not
supply the runtime. The regression suite and Windows disconnect integration
test are therefore supplied for local execution, not reported as passed.
