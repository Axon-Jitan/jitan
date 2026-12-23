# Deployment configuration agreement

Recorded 2026-10-16 from IT's configuration request and the project owner's decision
to keep the same convention for the full Jitan application.

## Target and scope

- Ubuntu 26.04, Linux x64, hosted on Hyper-V; standalone executable under systemd.
- Server configuration: `/etc/jitan/app.env`, outside release packages.
- Address, port and certificate changes take effect after restart, without rebuilding.
- Preserve IT's configuration and certificates when replacing application releases.

This contract is server-side. Browser, mobile and terminal clients connect to the
backend HTTPS URL. Never distribute this file, database credentials or TLS private
keys to clients or compiled web assets. Client `JITAN_API_BASE_URL` configuration
remains separate.

## Update method agreed 2026-10-16

IT wants later versions to replace the original `jitan-server` executable at its
existing installed path. Preserve the executable name, systemd service/ExecStart,
configuration path, supported setting names and certificate paths across releases.
Do not require IT to reinstall the service or recreate configuration for routine updates.

Routine update: stop the service, retain a backup of the previous executable, replace
it with the new Linux x64 executable, preserve ownership/execute permissions, start
the service, then verify HTTPS and health. Do not overwrite a running binary in place.
Keep `/etc/jitan/app.env`, secrets and certificates untouched. Rollback restores the
previous executable while the service is stopped, subject to database compatibility.

To retain executable-only replacement when the real web application is delivered,
embed its compiled assets in the executable. This remains implementation work; if
external assets are necessary, agree the expanded update procedure with IT first.
Any new required configuration or database changes must be documented before a
release; they cannot be assumed to happen through replacing a binary. No automatic
schema changes during startup.

The test validates hosting/configuration behavior. It does not guarantee that future
application features, database connections or authentication work: verify each release.

## IT configuration values

These are IT's current environment values, not hardcoded defaults. `jitandev` is
the supplied database name, not a confirmed future production database. The password
below is a placeholder only.

```ini
BIND_ADDRESS=10.1.101.65
HOST=10.1.101.65
PORT=8080
TLS_CERT=/etc/jitan/tls/agapp05.crt
TLS_KEY=/etc/jitan/tls/agapp05.key
DB_HOST=<configured-by-IT>
DB_PORT=3306
DB_USER=<configured-by-IT>
DB_PASS=<configured-by-IT>
DB_NAME=jitandev
```

## Listener and HTTPS contract

- Read `/etc/jitan/app.env` at startup; `JITAN_CONFIG_FILE` can select another file.
- Environment variables override file values. Within each source, address priority
  is `BIND_ADDRESS`, `HOST`, then legacy `JITAN_HTTP_HOST`; port priority is `PORT`,
  then legacy `JITAN_HTTP_PORT`. Remove stale service environment overrides.
- Bind to the specified IP (`localhost` is also accepted). A specific non-loopback
  IPv4 address also opens `127.0.0.1` on the same port. `0.0.0.0` already covers
  all IPv4 interfaces and must not create a duplicate localhost listener.
- Both TLS paths enable HTTPS on `PORT`. With IT's values, use
  `https://10.1.101.65:8080/` or the hostname covered by the certificate. Clients
  must trust its issuer and use a URL matching the certificate identity.
- Use a readable PEM certificate chain and matching unencrypted PEM private key.
  Partial, unreadable or invalid TLS settings must stop startup, with no HTTP
  fallback. The network test uses TLS 1.2 or later.
- With neither TLS setting, the test uses HTTP. For the full app, this is only for
  explicit development or an IT-managed HTTPS reverse proxy; IT's supplied setup
  uses direct HTTPS in the executable.
- With direct HTTPS, every answer carries `Strict-Transport-Security: max-age=31536000`
  (review I2). Behind an IT-managed HTTPS proxy, the proxy should set it.
- Run **one** API process (one `systemd` service, no load balancing across copies).
  Temporary onboarding, recovery and pairing QRs, the sign-in limit and terminal
  "last seen" live in that process's memory (review L9); a restart ends pending QRs.
  Scaling out needs a shared store first.
- Restart to apply configuration/certificate changes; there is no hot reload.
  The service account must be able to read the config and TLS files. Do not make
  private files world-readable or log passwords, private keys or config contents.

The test parser supports blank lines, full-line `#` comments, `KEY=value`, optional
`export` and matching single/double quotes. It performs no shell expansion or
execution. Malformed lines and duplicate keys are rejected.

## Database mapping for the full application

IT's names are used, and the existing development names still work (implemented
2026-10-20):

| IT setting | Existing backend setting |
|---|---|
| `DB_HOST` | `JITAN_DB_HOST` |
| `DB_PORT` | `JITAN_DB_PORT` |
| `DB_USER` | `JITAN_DB_USER` |
| `DB_PASS` | `JITAN_DB_PASSWORD` |
| `DB_NAME` | `JITAN_DB_NAME` |

Use environment before file values and IT names before legacy aliases within each
source, consistently with listener settings.

`TLS_CERT`/`TLS_KEY` configure inbound HTTPS, not MySQL certificate verification.
The database connection has its own settings (SEC-01):

| Setting | Meaning |
|---|---|
| `JITAN_DB_SECURE` | TLS to MySQL, default `true`. `false` is refused in production. |
| `JITAN_DB_TLS_FINGERPRINTS` | SHA-256 fingerprints of the certificates MySQL presents, comma-separated, colons allowed. For MySQL's auto-generated certificates: the CA **and** the server certificate. |
| `JITAN_DB_TLS_CA_FILE` | Or: a PEM file of the CA that issued a certificate for the database's address. |

Production refuses to start without one of the two checks, or with both. Development
may connect unverified and logs a warning. When IT renews the database certificates,
the fingerprints change with them and must be updated in `/etc/jitan/app.env`.

MySQL's `sql_mode` for Jitan's account must not contain `NO_BACKSLASH_ESCAPES`: the
driver escapes values with backslashes, which that mode would store as text. The API
refuses to start in that mode, and `/health/ready` reports it (review L13).

The full application also needs `JITAN_SESSION_SECRET` (at least 32 characters) in
production, and refuses any `JITAN_DEV_*` setting there, from any source. IT's
supplied file is therefore not yet a complete production configuration: it still
needs the session secret and the database fingerprints.

## Implementation status as checked 2026-10-20

| Component | Status |
|---|---|
| Network-test 0.1.2 | File loading, listener aliases, dual IPv4 binding and HTTPS implemented. `DB_*` ignored; no database connection. |
| Linux verification | Ubuntu 26.04 x64 container with test certificates; HTTPS, configuration failures and restart tested. IT VM/certificates/systemd boot unverified here. |
| Full API (`server/jitan_api`) | 2026-10-20: reads `/etc/jitan/app.env` (or `JITAN_CONFIG_FILE`), IT's names, direct HTTPS (TLS 1.2+), dual IPv4 binding, SIGTERM shutdown, `/health/live` and `/health/ready`, verified MySQL TLS. Tested on Windows against the local MySQL; not yet on IT's VM. |
| Client apps | Connect via backend HTTPS URL; never read server config. |

Complete DEPLOY-01 in [BACKLOG.md](BACKLOG.md) before full application delivery,
alongside separately tracked authentication, permissions and database dependencies.
The network test does not establish full application readiness.

Reference: [config loader](../dev/network-smoke/server_config.dart),
[systemd example](../dev/network-smoke/jitan.service),
[configuration example](../dev/network-smoke/app.env.example).

## Giving HR access

In V1, IT decides who opens Jitan HR, in its own tables. Jitan has no screen for it, and HR and
Admin have the same rights, in every company.

1. **Once per credential group that may open HR:** add a row to `tblAppModulesCredGroup` linking
   that `tblCredGroup` row to an active `tblAppModules` row. Do not link the Employee group: a
   group with no module opens nothing.
2. **For each person:** add a row to `tblUserCredGroup` for their `userID` and that group, with
   `userCredGroupActive = 1` and `userCredGroupMFD = 0`.
3. They need a password: an HR person generates their onboarding QR, and they set it up in the
   employee app. The very first HR person has nobody to do that, see below.

To take access away, set `userCredGroupActive = 0`. It applies on their next click, no restart.

### The very first HR person

On a fresh database nobody can generate an onboarding QR yet.

IT runs `./jitan-first-hr` on the server (built with the release, `bin/first_hr.dart`), with the
person beside it (2026-11-13: one step instead of three). It asks for the employee code, the name
when the code is new, the access group, the module when that group opens none yet, and the
password, which the person types. It is never shown, never taken from the command line and never
printed. In one transaction it adds the employee or uses their row, assigns the group, links the
module and sets the password; a failure leaves nothing changed. Each step is audited, the person
as actor (`employee.created`, `credential_group.module.linked`,
`employee.credential_group.assigned`, `employee.password.first_set`).

It refuses an account that already has a password, so it can't take over an account, and never
reuses the code of a switched-off or removed employee. The person signs in, and everyone else
onboards from there. Ask them to change this password in the employee app.

## Kilometres

The API asks Mapbox for the driving distance of trips (D23), so it needs `JITAN_MAPBOX_TOKEN` in
`/etc/jitan/app.env` and outbound HTTPS to `api.mapbox.com`. Only the coordinates of the two places
are sent. A token restricted to web addresses is refused for a server, so use one without that
restriction. Without the setting trips are still recorded, and Reports marks their distance as
unknown. The HR website's map uses a different, public token (`JITAN_MAPBOX_PUBLIC_TOKEN`, `pk.…`,
limited to Jitan's web addresses), set when the release is built, never in `app.env`.

## Serving the HR web

The local web preview also needs `--dart-define=JITAN_MAPBOX_PUBLIC_TOKEN=...`;
the server's environment variable alone does not configure the Flutter web build.
Only public `pk.` tokens may be embedded. The page and server use
`strict-origin-when-cross-origin` so Mapbox can validate domain restrictions while
setup-link fragments and page paths are not sent to Mapbox. Include the development
origin in the public token's allowed URLs when testing locally.

Since 2026-11-13 the HR web is built into `jitan-server` and served on the API's own
address, with the header below sent by the server: no Nginx step, and an update stays
one file. `dart run tool/build_release.dart --api-url https://10.1.101.65:8080` (in
`server/jitan_api`) builds it with `JITAN_API_BASE_URL=/`. Installing:
[IT_INSTALL_GUIDE.md](IT_INSTALL_GUIDE.md). The notes below still apply when it is
served by Nginx instead.

Since 0.0.2 (2026-12-22) the **employee website** (`apps/employee_web`) is built into
`jitan-server` too, at `/employees/` (`--base-href=/employees/`, same
`JITAN_API_BASE_URL=/`, same header). `/employees` itself stays the API's (HR's list of employees); only a browser opening it
as a page (`Accept: text/html`) is sent on to `/employees/`. The API has no path under `employees/`. The two websites keep their sessions under different keys in
the browser's local storage (`jitan.session.*` for HR, `jitan.employee.*`), so signing
in on one doesn't sign anyone out on the other. The same release adds
`jitan-terminal.apk`, pinned to the server's certificate the same way as the employee
app (`package:jitan_api_client/certificate_pin.dart`).

Build it so that nothing loads from Google's servers:

```sh
flutter build web --release --no-web-resources-cdn \
  --dart-define=JITAN_API_BASE_URL=https://jitan.example.com/api \
  --dart-define=JITAN_MAPBOX_PUBLIC_TOKEN=pk.…
```

Nginx must send this header on the HR web's pages. HR stays signed in for 30 days with the session
in the browser's local storage, which any script on the page can read, so only Jitan's own scripts
may run. Replace the address in `connect-src` if the API is not on the same site.

The browser console shows one blocked request for a Roboto font from `fonts.gstatic.com`.
This is expected: Flutter always tries it, the page uses Inter, and the policy keeps visitors
from being sent to Google. Do not open `connect-src` for it.

```nginx
add_header Content-Security-Policy "default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https://api.mapbox.com; font-src 'self' data:; connect-src 'self' https://api.mapbox.com; worker-src 'self' blob:; manifest-src 'self'; base-uri 'self'; form-action 'none'; frame-ancestors 'none'" always;
```

Tested with the real app on 2026-10-31, map included: scripts from another site, an injected inline
script and sending data to another site are all refused. Flutter's optional Roboto download is
refused too; Jitan uses Inter, so nothing changes on screen.

