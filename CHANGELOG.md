# Changelog

⚠️ **Breaking changes** in [1.13.0](#1130), [1.12.0](#1120), [1.11.0](#1110), [1.10.0](#1100), [1.9.2](#192), [1.9.0](#190), [1.7.0](#170).

# 1.13.2 <a id="1132"></a>

## Fixes

- A `handle_message/3` that blocks on an incoming WebSocket message no longer keeps the raw frame
  and its decoding garbage in memory; it holds only the decoded message.

## Maintenance

- Tested on Elixir 1.20.5 / OTP 29.2.1 with gun 2.9, finch 0.25 and mint 1.12.

# 1.13.1 <a id="1131"></a>

## Features

- `GraphConn.version/2` and `version/1` on a client resolve an api's version without a request to
  the api; an api the versions lack is looked up again, as a call to it would be.
- `use GraphConn` now defines `version/1` on the client. A client that already defines its own
  `version/1` gets a compile warning and its clauses no longer match; rename it before upgrading.

# 1.13.0 <a id="1130"></a>

## Breaking

- `GraphRestCalls.get_versions/2` returns `{:error, {:unexpected_status, status}}` for a status
  other than 200 and 429, instead of `{:error, %Finch.Response{}}`.
- `ActionApi.Invoker.execute/5` refuses a `"timeout"` param that is not a positive integer or a
  string of one with `{:error, req_id, {:not_sent, {:invalid_timeout, timeout}}}`, instead of
  dropping a float timeout, raising on a string such as `"1.5"`, or sending a zero or negative one.

## Fixes

- An unusable `/api/version` answer (not JSON, not an object, no well-formed entry) no longer
  crashes the client and takes the host app down; it is retried. Malformed entries are skipped.
- `/api/version` answers are logged by status, content type and size, never by body.
- The `on_status_change` callback specs name every status passed: `GraphConn.status()` for the main
  connection, and `GraphConn.ws_status()`, `:ready` or any exit reason, for a WebSocket.
- `GraphConn.ActionApi.Invoker`'s default `on_status_change/2` no longer raises on a tuple status.

# 1.12.1 <a id="1121"></a>

## Fixes

- A client whose Graph answered `/api/version` without the `auth` api (as during a Graph restart)
  now goes back to `{:disconnected, {:missing_api, :auth}}` and looks the versions up again on
  the retry curve, instead of retrying authentication forever.
- An api missing from the versions a restarting Graph listed (`graph`, `action-ws`, ...) no
  longer stays missing: a call or WebSocket open that asks for it looks the versions up again, at
  most once per retry step, and opens that WebSocket once it appears, even if it was asked for
  before `:ready`. An api the Graph removes stays cached, so calls to it get the Graph's `404`.
- Action params, and the WebSocket frames that carry them, are no longer written to the log at any
  level: they can hold credentials.
- Unhandled or unexpected messages are logged by type and id only, and an authentication answer
  the client cannot use is logged by its field names only, so a token in it stays out of the log.
- `GraphConn.EventHandler`'s default `handle_event/1` ignores an event instead of raising on it.
- A crashing action handler is logged, and answered, by exception module and stacktrace arities
  only; a raised `RuntimeError`'s own message is kept. A result that cannot be encoded as JSON is
  answered with the encode error's module only (`** (Jason.EncodeError)`,
  `** (Protocol.UndefinedError)`), without its content.
- Action params that cannot be encoded as JSON fail at once with `{:not_sent, :unencodable_body}`
  instead of waiting out every ack timeout.
- REST requests are logged at debug without their query string.

# 1.12.0 <a id="1120"></a>

## Breaking

- `gun` is an optional dependency: a module using `GraphConn.EventHandler`,
  `GraphConn.ActionApi.Handler` or `GraphConn.ActionApi.Invoker` must add `{:gun, "~> 2.1"}` to its
  own deps, and fails to compile without it; `open_ws_connection/2`, or `execute/3` on a WebSocket
  api, raises without it.
- `GraphConn.EventHandler` no longer has the unused `default_execution_timeout/1` and
  `resend_response_timeout/0` callbacks, nor the default functions it defined for them: calling one
  is an undefined function, and implementing one with `@impl` gets a warning.
- A `503` error frame for a request fails it at once with the frame's error map
  (`%{"code" => 503, ...}`); it used to be resent (up to 3 times) and usually end in
  `{:ack_timeout, _}`.
- During a rolling upgrade with a distributed request registry, a 1.11 caller does not understand a
  `503` refusal sent by a 1.12 node: it times out and resends as before, and the message stays in
  its mailbox.

## Fix

- An action handler resends an unacked response every `resend_response_timeout/0` ms until it is
  acked; the interval used to double on each resend.
- An action invoker whose capabilities or applicabilities fetch fails logs a warning and retries on
  the backoff curve instead of crashing its connection, waiting at least the advertised
  `retry-after` on a `429`; `reconfigure/0` returns `{:error, reason}` and keeps what it had, with
  `{path, {:rate_limited, retry_after_ms}}` as the reason on a `429`.
- The token request goes to the configured `auth` url; it went to the main `url`.
- A response that arrives after `execute/5` gave up on it no longer answers the next identical
  `execute/5` from the same process.

## Deprecation

- `GraphConn.ActionApi.Invoker.RequestRegistry.rate_limited/4` is deprecated in favour of
  `refused/4` with `{:rate_limited, retry_after_ms}`, which sends the same message.

## Enhancement

- `GraphConn.Mock.fail_action_fetch/4` fails a client's next capabilities or applicabilities
  fetches, or answers them `429` with a `retry-after`, and
  `GraphConn.Test.MockServer.valid_isolated_invoker_credentials/0` gives a test its own invoker
  identity to arm it against.
- `GraphConn.Mock.fail_next_request_unavailable/2` answers a client's next requests with a `503`
  error frame instead of an ack, and `GraphConn.Mock.ignore_next_request/2` leaves them
  unanswered.

# 1.11.2

## Fix

- A pooled REST connection idle for more than 10 minutes is replaced instead of reused. Set
  `config :graph_conn, conn_max_idle_time: ms` to change it, or `:infinity` for the old behaviour.
- The action invoker acks a result before handing it to the caller, so a request registry that does
  not know the request no longer holds the ack back for up to 5s.
- `GraphConn.Test.MockServer` answers an invalid action-ws or events-ws frame to the sending socket
  only, instead of to every client sharing its role.

## Enhancement

- `GraphConn.ws_status/2` tells whether a client's WebSocket for an api is `:connected` or
  `:disconnected`.

# 1.11.1

## Fix

- The action invoker hands a result that is not a JSON-encoded string (an object, plain text, a
  number, or none) to the caller as-is instead of crashing.
- `GraphConn.Test.MockServer` starts at once on a port the previous run left in TIME_WAIT, instead
  of waiting 10s and logging a false "another suite is holding it" error.

## Enhancement

- `GraphConn.Mock.acknowledged?/1` tells whether any client sent the mock an `acknowledged` for a
  request.

# 1.11.0 <a id="1110"></a>

Adds the action-ws `hello`/`clientHello` exchange and frame limits, and re-tokens open WebSockets
on every token refresh.

## Breaking

- `plug_cowboy` is an optional dependency. `GraphConn.Test.MockServer` and its router and sockets
  compile only when the consumer declares `plug_cowboy` itself.
- A WebSocket the server closes with `1000` or `1001` stops as `{:shutdown, "server sent close
  request: <reason>"}`, which `on_status_change/3` receives in place of the bare string, and no
  longer logs as a crash.

## Enhancement

- action-ws sends a `clientHello` after the server's `hello`, from the client's `:client_hello`
  config (`client: [app:, version:]`, `settings: [redelivery:]`). A malformed `:client_hello`
  refuses to start the client.
- `GraphConn.max_frame_bytes/2` returns the frame limit the server's `hello` advertised
  (`1_000_000` when none).
- An action handler answers a result whose frame exceeds that limit with an `action_status` `59`
  error ("Response was too big (X MB, limit Y MB)") and never sends or resends the oversized frame.
- Every token refresh re-tokens the open WebSocket connections: `events-ws` and `graph-ws` are sent
  a `token` message, and `action-ws`, which has none, reconnects with the new token.
- The mock server sends `hello` on every action-ws connect (with a per-client limit via
  `GraphConn.Mock.put_hello_max_frame_bytes/2`), so a consumer test that expects a silent socket
  now receives it first. It enforces that limit on incoming frames (cowboy's `1_000_000` when none
  is set), and records `clientHello` (`GraphConn.Mock.client_hello/1`).
- The mock server answers a `token` message on events-ws and graph-ws
  (`GraphConn.Mock.token_updates/2`), and can rotate tokens (`GraphConn.Mock.rotate_tokens/2`) or
  delay an upgrade (`GraphConn.Mock.delay_ws_upgrade/2`).

## Fix

- An action handler whose `execute/3` crashes (including through a linked helper) answers with an
  `action_status` `54` error, and one that outlives its execution timeout with `13`, instead of
  leaving the request claimed, unanswered, for the cache's hour. The mock server can ack a request
  without handing it to any handler (`GraphConn.Mock.drop_next_submit/2`).
- A WebSocket client takes incoming frames up to `:ws_max_frame_bytes` (per client, 16 MiB by
  default) instead of gun's `1_000_000`, over which it dropped its own socket when the server relayed
  a larger result. A value other than a positive integer or `:infinity` refuses to start the client.
- The default `on_status_change/2` and `on_status_change/3` no longer raise on a tuple status (such
  as `{:disconnected, _}`) when logging at debug level, which took the client's supervision tree
  down.

# 1.10.0 <a id="1100"></a>

First release that supports running behind a rate-limiting WebSocket gateway.

## Breaking

- `GraphConn.ActionApi.Invoker.State` no longer carries `ws_status`.
- A request against a WebSocket API whose connection is down returns `{:error,
  :ws_connection_down}` instead of blocking until it comes back. A reopen already scheduled is
  waited out first, up to `:retry_max_ms + :startup_wait_ms` (10.5s on the defaults).

## Enhancement

- Authentication, API-version discovery and WebSocket upgrade honour a `429`'s `retry-after` on a
  capped, jittered curve: `:retry_initial_ms` (1_000), `:retry_max_ms` (10_000),
  `:retry_jitter_ms` (1_000), `:retry_floor_max_ms` (300_000).
- The access token refreshes before it expires: `:token_refresh_ratio` (0.95), floored at three
  times `:retry_max_ms`.
- `status/1` takes a timeout.
- Timed telemetry events carry `duration_native` alongside `duration`, for resolution finer than a
  millisecond.
- `GraphConn.Mock.put_token_lifetime/2` sets the lifetime the mock issues for one token.

## Fix

- A refused WebSocket upgrade no longer restarts the client's supervision subtree.
- An `events-ws` status change other than `:ready` no longer raises in `on_status_change/3`.
- A rejected token refresh, an `expires-at` that is not a timestamp, and a `200` carrying no usable
  token are all refused and retried rather than taking the client down.
- Retrying a `401` no longer exits the caller when authentication runs past five seconds.
- Accept-then-close cycles escalate the backoff curve instead of pacing flat. A connection up for
  `:stability_window_ms` (three times `:retry_max_ms`) starts it over.
- A `1008` close is not reopened on the curve; the connection reopens once a new token arrives.

## Change

- Depends on the published `gun ~> 2.1` instead of a fork of it.
- A `429` comes back as an error rather than blocking: `{:error, {:rate_limited, retry_after_ms}}`
  from `GraphConn.execute/3`, `{:error, request_id, {:rate_limited, retry_after_ms}}` from an
  invoker's `execute/5`. Any other unsendable request is `{:error, request_id, {:not_sent,
  reason}}`. Both are added to `ActionApi.execution_error()`.
- An in-band `429` on the action-ws socket answers the waiting caller instead of resending.
- A dropped WebSocket connection is reopened on the backoff curve rather than immediately.
- A `1008` close reaches `on_status_change/3` as `{:disconnected, {:rejected_by_server, message}}`.

# 1.9.13

## Fix

- `execute/3` no longer blocks forever when no connection is running for the client. The wait for
  the table and the API versions themselves is now capped at `:startup_wait_ms` (`config
  :graph_conn, startup_wait_ms: ms`, 500 by default, `0` to fail immediately) after which the call
  returns `{:error, :not_started}`.

# 1.9.12

## Enhancement

- Add configurable `conn_max_idle_time` Finch pool option. Set
  `config :graph_conn, conn_max_idle_time: ms` to proactively drop idle
  HTTP connections before the upstream gateway closes them. Defaults to
  `nil` (Finch default: `:infinity`, preserving existing behaviour).

# 1.9.11

## Update

- Use elixir 1.20.0 and otp 29.0.1 and fix new warnings

## Enhancement

- Make sure bless fails if coveralls fails.

# 1.9.10

## Enhancement

- Catch all `%{reason: reason}` error responses during authentication, not only from `Finch`

# 1.9.9

## Change

- `config/dev.exs` now reads `ActionInvoker.url` and `ActionHandler.url`
  from `INVOKER_URL` and `HANDLER_URL` env vars with the prior literals
  as defaults.
- `mix bless` now runs `credo --strict`, `sobelow --exit low`, and
  `deps.audit` (matches sibling Elixir apps). `.credo.exs` adds two
  project-specific custom checks under `test/support/credo_checks/`:
  `PrivateFunctionUnderscore` (defp `_name` rule) and `NoPipeInsideCall`.

## Enhancement

- Prevent warnings in compile time if ActionHandler doesn't return `{:error, error}` from `execute/3` callback
- Add `@moduledoc` to public lib modules; add `@spec` on previously
  unannotated public functions to enable `credo --strict`.

# 1.9.8

## Bug fix

- Request now internally normalizes header names to avoid erroneous addition of 'Authorization'
  header if one is already present, albeit with different casing.
- For requests with expired provided authorization header (on-behalf auth), no token refresh is
  attempted to prevent an infinite loop.

# 1.9.7

## Change

- Remove audit and sobelow checks from `mix bless` task

# 1.9.6

## Enhancement

- Add `auto_connect` option in graph_conn that accepts `true`, `false` or `:just_versions`
- Add `events-ws` handler

# 1.9.5

## Enhancement

- Remove response size check. It will be done in client.

# 1.9.4

## Enhancement

- When there are multiple tasks waiting for the same response, respond only to the latest one

# 1.9.3

## Update

- Use elixir 1.18.1 and otp 27.2
- Update all deps to their latest versions

# 1.9.2 <a id="192"></a>

## Bug fix

- Requires otp >= 25
- use correctly custom CA if one is set

- BREAKING: if http request (not https) is used to connect to graph or mock,
  following is mandatory, otherwise finch will crash:

  ```elixir
  config :graph_conn, insecure: true
  ```

# 1.9.1

## Enhancements

- Allow `config :graph_conn, ca_cert: "/absolute/path/to/my_cert.crt"` to be set

# 1.9.0 <a id="190"></a>

## Enhancements

- BREAKING: Invoker returns req_id in error messages

## Bugfix

- Use patched gun

# 1.8.1

## Enhancements

- Bump gun to ~> 2.1.0

# 1.8.0

## Enhancements

- Invoker doesn't send request again on nack
- More descriptive handling of dropped ws connections
- Make `cachex` optional (only needed by action_handler)
- Explicit support of new action-api features:
  - Log "hello" message when ws connection is successfully established
  - Invoker sends "last call" instead of immediate timeout (maybe cached response is waiting but wasn't delivered)
  - More descriptive timeout messages (with last success status in action api)
- CI tests for elixir >= 1.15

# 1.7.2

## Enhancements

- Wait with rejecting unknown api if no apis are registered yet

# 1.7.1

## Maintenance

- remove `murmur` and clean unused dependencies

# 1.7.0 <a id="170"></a>

## Enhancements

- make ws ping interval configurable

## Breaking change:

- `GraphConn.ActionApi.Handler`'s `execute/2` changed to `execute/3`, adding `req_id` as first argument

# 1.6.1

## Enhancements

- reduce ping/pong interval and make it configurable

# 1.5.5

## 1. Bug fix

- Fix connection to graph via proxy

# 1.5.4

## 1. Bug fix

- Fix crashing logging when proxy is used

# 1.5.3

## 1. Enhancements

- Invoker will wait timeout + 1sec so handler have time to return timeout message.
- Allow connection to graph via proxy

# 1.5.2

## 1. Enhancements

- Allow `config :graph_conn, insecure: true` to force insecure SSL connections

# 1.5.1

## 1. Bug fix

- Fix ssl options for ws connection

# 1.5.0

## 1. Enhancements

- Use `finch` lib for REST requests instead of `machine_gun`.

# 1.4.1

## 1. Enhancements

- Update all deps and fix dialyzer errors

# 1.4.0

## 1. Bug fix

- Action executions are not performed inside Cachex process

# 1.3.2

## 1. Bug fix

- Processes will now unregister themself after execution

# 1.3.1

## 1. Enhancements

- Update dependencies for later erlang compatibility

# 1.3.0

## 1. Enhancements

- Replace con_cache with cachex.

# 1.2.0

## 1. Bug fix

- Make request_id for action api deterministic.

# 1.1.5

## 1. Enhancements

- Process ws response and prepare request out of Connection process.

# 1.1.4

## 1. Bug fixes

- Fix problem with RequestRegistry when ack/nack is received for already processed request.

# 1.1.3

## 1. Enhancements

- Send WS and REST related telemetry events

# 1.1.2

## 1. Bug fix

- Action Handler will pass on inspected error if error not json encodable

# 1.1.1

## 1. Bug fix

- Action Invoker ignores received response if it can't find request_id in registry 5 times with a second wait time

# 1.1.0

## 1. Enhancements

- Default (local) request registry can be changed with clients (distributed) version

# 1.0.4

## 1. Enhancements

- Generate smaller request ids by using murmur hash

# 1.0.3

## 1. Enhancements

- Improve logging for Action API

## 2. Bug fix

- Fix stopping ws connection on missing pongs.

# 1.0.2

## 1. Enhancements

- Default authentication to 60sec
- Allow `timeout` in graph_con config for default execution timeout (defaults to 5 sec).
- Allow `timeout` in graph_coni[:auth] config for default authentication timeout (defaults to 60 sec).

# 1.0.1

## 1. Enhancements

- Stop GraphConn process if authentication returns 401
- Exponentially increase delay between two unsuccessful authentications
- Require cowlib ~> 2.9.1

# 1.0.0

## 1. Enhancements

- Handle GOAWAY message sent by server.
