# Backlog: Named Follow-up Tasks

Work that is defined and agreed but not yet done. Blockers that need someone else's
answer live elsewhere: ERD/IT questions in [database/ERD_GAPS.md](database/ERD_GAPS.md),
product questions in [PRODUCT_CLARIFICATIONS.md](PRODUCT_CLARIFICATIONS.md).

Status values: `TODO` · `IN PROGRESS` · `DONE (commit)`

## ROWS-01: Lookup rows to ask IT for, one at a time · `TODO`

The product owner asks IT for these one by one (D45). First get IT's current rows of each
table: where IT already has a row with another name, Jitan uses IT's name instead.

| # | Table | Rows | Switches on |
|---|---|---|---|
| 1 | `tblTimeRegType` | Activity – Work, Activity – Client on site, Activity – Client in-house, Activity – Internal, Activity – Transport | Switching project or activity, transport, kilometres (D37, D22, D40) |
| 2 | `tblLocationType` | Project location | Projects as address rows (D44) |
| 4 | `tblEventType` | Every name in `AuditEventType` (`server/jitan_api/lib/src/audit/audit_event.dart`) that IT lacks | Event names on audit rows |

Plus the SAP API connection for projects (D43).

## EMP-DETAILS-V2: Details from a table row (version 2) · `TODO`

**Decided 2026-10-21 (product owner):** in V1 no HR/Admin table opens details when HR
clicks a row; that comes in V2, with its Figma frames.

- **Employees: done 2026-11-11** (product owner: "Row clicks should work"). A row opens
  the employee (Figma `1531:259`, not set up yet `1531:459`): companies, type, schedule,
  phone and account, then Companies and groups, Reset account access (set up) or the
  onboarding/recovery QR (not set up), and Deactivate / Reactivate (2026-11-11, replacing
  the permanent Remove: `tblUser.userActive`, reversible). The "⋯" column and Manage
  employee are gone. Name, code and phone are shown, not edited: no endpoint changes
  them yet.
- **Employee groups:** the group page is reached only right after Create group (and from
  "Manage employees →" in Cannot deactivate group). Adding employees or changing hours
  later needs a way in.

## GRP-01: Employee groups managed by HR/Admin

Status: `IN PROGRESS` · decided 2026-10-20 · roadmap phase 2 · **server done** (`GET /groups/overview`, `POST /groups`, `PUT /groups/{id}`, `POST /groups/{id}/deactivate|reactivate`, `GroupManagementApi`); screen waits for the Figma frame

Today groups (`tblGroup`) exist only as database rows (seed, IT's script); HR can pick them
but not create them. Schedules are set per group, so HR needs to manage groups.

- [x] List groups (active and inactive) with their number of employees.
- [x] Add a group: name required, at most 100 characters (`groupName`), unique ignoring
      case (the ERD has no unique key, so Jitan checks).
- [x] Rename a group: same checks; employees and schedules stay attached.
- [x] Deactivate a group only when no current employee is in it ("Move the 12 employees in
      Drivers to another group first"); soft delete, the row stays. Reactivate allowed.
- [x] Every change audited in `tblEventLog` (`groupID`), event types added to
      `reference_data.sql`.
- [ ] HR/Admin screen from the designer's frame, next to Schedules.

## DEPLOY-01: Adopt IT's server configuration contract

Status: `TODO` · agreement recorded 2026-10-16 · roadmap phase 12

Follow [DEPLOYMENT_CONFIGURATION.md](DEPLOYMENT_CONFIGURATION.md) for the full API.
The network-test 0.1.2 implementation (`dev/network-smoke/`) is a reference, not
completed API integration. IT runs it on their Ubuntu 26.04 VM (service up, listeners on
`127.0.0.1:8080` and the VM address, "Hello jitan!!" in a browser). The public domain
`jitan.axongroup.com` still showed nginx's default page at the last check: its reverse
proxy is not yet confirmed to forward to Jitan.

- [x] Load `/etc/jitan/app.env` with an optional `JITAN_CONFIG_FILE` override
      (2026-10-20, `config/config_sources.dart`; strict parser in `config/env_file.dart`).
- [x] Support `BIND_ADDRESS` / `HOST`, `PORT` and direct HTTPS via `TLS_CERT` / `TLS_KEY`;
      retain legacy aliases and documented precedence, including localhost binding
      (`config/listener_config.dart`, `bin/server.dart`).
- [x] Map IT's `DB_*` names to existing database settings; preserve production guards,
      session-secret requirements and verified MySQL TLS (separate from HTTPS keys; see
      SEC-01).
- [x] Add fail-closed configuration/TLS tests, graceful systemd shutdown (SIGTERM) and log
      redaction (no setting values in parser errors). `/health/live` and `/health/ready`
      added as aliases of `/health` and `/health/database`.
- [ ] Preserve IT's executable-only update procedure: same `jitan-server` path/service,
      external config and certificates; stop, back up, replace, start and verify.
- [x] Embed compiled web assets for executable-only replacement (2026-11-13,
      `web/web_routes.dart`): `dart run tool/build_release.dart --api-url <https URL>`
      builds the HR website into `jitan-server` (same address as the API, CSP header
      from the server), cross-compiles it and `jitan-first-hr` for Linux x64, and
      builds the employee APK. Verified in an Ubuntu 26.04 container in production mode
      (HTTPS, both database fingerprints pinned, website in Chrome). Handed to IT with
      [IT_INSTALL_GUIDE.md](IT_INSTALL_GUIDE.md).
- [ ] Verify on the target Linux environment, including systemd restart, certificate
      permissions, staging database connectivity, and client integration.

Packaging work does not resolve the separate authentication/authorization dependencies.

**Commits:** each completed task is its own reviewable commit. History is pushed as-is,
never squashed.

---

## I18N-01: Translation infrastructure
Status: `IN PROGRESS`: built and tested in code; **verification against the real
database is pending** (DB-VERIFY-01). Required before any UI is production-ready.

### Rules

- **English is the guaranteed built-in default language.** Its texts live in **one
  central place**, `builtInEnglish` in `packages/jitan_core`. Every app can render its
  complete English interface with no API, database or network.
- **Other languages are database-driven**: `tblLanguage`, `tblTranslation`,
  `tblUserLanguage`. The database is the source of truth for every non-English language.
  English may exist in `tblLanguage` if the database needs it, but the apps never depend
  on, or read, a database copy of English.
- **Screens never contain copy.** `Text(context.t(AdminTextKeys.companyTitle))`, never
  `Text('Companies')`. Keys are constants in `CommonTextKeys` (shared) or
  `<App>TextKeys`.
- Keys describe **meaning, not copy**: `company.add`, `common.save`,
  `onboarding.language.title`. Not `Add company`.
- No JSON/ARB translation files. JSON is only the API transport format.
- **Rendering never waits for translations.** Apps start in built-in English and switch
  when the user's database bundle arrives.

### Resolution order (per key)

```text
1. selected language is English          → built-in English
2. other language: database bundle       → its text
3.   missing in that bundle              → built-in English
4.   bundle unavailable (offline, API or
     database down, unknown language)    → built-in English
5. missing even in built-in English      → the key itself, logged once
```

User language: `tblUserLanguage`. None assigned or not signed in → English. Several
assigned → English, logged as a data error (CLARIFY-07). **If the user language cannot be
fetched but is already in the in-memory cache, the cached language is used** instead of
English, and apps render their first frame in it when it is cached
(`TranslationService.cachedForCurrentUser`). Signing out (401) or `clearCache()`
forgets it.

### Loading

```text
tblLanguage → tblTranslation → Dart API → TranslationService → in-memory cache → UI
                                                    ↑ fallback
                                           built-in English (always present)
```

- Whole bundles, never key by key: `GET /translations?language=<code>`.
- Loaded at app start, session start and language change. Each language is fetched once
  per session and cached in memory. A cached bundle keeps working if the API later goes
  down.
- `GET /languages` lists the active languages (for a language picker);
  `GET /me/language` gives the signed-in user's language.

### Scope

- [x] Central built-in English bundle (`builtInEnglish`, jitan_core)
- [x] Translation key API for the UI: `context.t()` / `context.tPlural()` under a
      `TranslationScope` (jitan_ui), keys in `CommonTextKeys` / `AdminTextKeys`
- [x] Server: active languages from `tblLanguage`, bundles from `tblTranslation`, user
      language from `tblUserLanguage`, with unit and DB integration tests
- [x] English as default; English fallback for missing keys and for any load failure
- [x] In-memory cache of non-English bundles; language switching
- [x] Cached user language preferred over English when the API is unreachable, and
      used for the first frame when available
- [x] Missing keys shown as the key and logged once
- [x] Tests for every fallback path (jitan_core), the app starting in English and
      switching to a database language (admin_web), and offline/API-down startup
- [x] A test that fails when a key used in code has no built-in English text, and one
      that fails when a screen passes a literal string to `t()`
- [x] Company list, shell and error states migrated
- [x] Dev seed: optional `[DEV] Pseudo` language (`--pseudo-language`) to see the database
      path working; English is not seeded (it is built in)
- [ ] Verify against the real dev database (DB-VERIFY-01)
- [ ] Persist the last loaded bundle on the device, so a non-English language survives an
      offline app restart. Needed for the mobile app and the Terminal; today the cache is
      in memory, so an offline restart shows English. Optional per the rule ("may").
- [ ] A language switcher in the UI: none is designed for HR/Admin yet; the Employee app's
      onboarding has one (roadmap §11)

### Open points

- **Key convention vs. existing rows.** Development continues with the current key
  convention (`company.title`). At DB-VERIFY-01: inspect the real `tblTranslation` rows,
  compare their key style, report differences. Never modify the ERD or silently rewrite
  production translation data.
- **Production content:** PRODUCT-CLARIFY-TRANSLATION-MAINTENANCE.
- **Persistent offline cache** for non-English languages: later, for Employee Mobile and
  Terminal. Does not block development.
- **Plural rules.** Plural keys use `.one` / `.other`, which fits English and Dutch;
  French (0 is singular) and others need richer keys when added.
- CLARIFY-07 (one language per user?) and CLARIFY-08 (duplicate keys per language).

---

## DB-VERIFY-01: Verify everything built so far against the real dev database
Status: `IN PROGRESS` · access to IT's development database verified 2026-10-09 ·
**does not block development**

- [x] Access: credentials received (kept outside the repository), MySQL 8.4 over TLS
- [x] Verify every mapped column against the real schema (2026-10-09, from IT's
      `information_schema` export, never committed): same 30 tables, columns and keys;
      every column the code uses exists. Differences found and fixed: Active/MFD on all 11
      junction tables (now filtered everywhere), NOT NULL columns and lengths (validated
      before insert), fixtures that IT's schema rejects. `dev/local-db/schema.sql` now
      mirrors IT's schema, and every integration test passes against it.
- [ ] Verify the server's TLS certificate before the API or any test connects to IT's
      database (SEC-01)
- [ ] The 2026-10-12 `ERD.jpg` adds `tblConfigType`, `tblConfiguration`,
      `tblUserConfiguration` and three `tblEventLog` FKs that IT's database did not have
      on 2026-10-09: ask IT when they are created, then export again and regenerate
      `dev/local-db/schema.sql`
- [ ] Run the read-only `schema_contract_test` against IT's database. The other integration
      tests insert and delete `[DEV-TEST]` fixtures: they run only on the local database
      unless IT agrees otherwise
- [ ] Inspect the actual reference rows of `tblGroup`, `tblCredGroup`, `tblAppModules`,
      `tblFunction`, `tblScheduleType`, `tblTimeRegType`, `tblEventType`, `tblLanguage`,
      `tblTranslation` and report how they compare with the code's assumptions (the first
      lookup export was empty; CLARIFY-11)
- [ ] With IT's agreement only: `dart run tool/dev_seed.dart` if the database lacks useful
      data, then run the API and the Admin web app against it
- [ ] Report any mismatch. **Never change the fixed ERD to make code or tests pass**;
      fix the code, or raise an ERD gap.

---

## SEC-01: Production security review before deployment
Status: `TODO` · does not block development (decision 2026-10-13: keep building features;
this is the pre-production checklist) · **item 1 is due the day the API first connects to
IT's database**, items 2–3 before production

- [x] **Database TLS certificate verification** (2026-10-20, `database/database_tls.dart`).
      mysql_client_plus 0.1.3 accepts any certificate by default, so the API always passes
      its own check: `JITAN_DB_TLS_FINGERPRINTS` (SHA-256, comma-separated) or
      `JITAN_DB_TLS_CA_FILE`. Production refuses to start without one. The TLS layer checks
      every certificate in the chain it can't verify, so MySQL's auto-generated pair needs
      **both** fingerprints, the CA's and the server certificate's (verified against the
      local MySQL: the pair connects; either one alone, or a wrong one, is refused). The CA
      file only works with a certificate issued for the database's address (MySQL's
      auto-generated one names no host).
- [ ] **IT's two fingerprints.** We have the server certificate's (`70:26:23:…`). Get the
      CA's too, e.g. from IT's `/var/lib/mysql/ca.pem` (`openssl x509 -in ca.pem -noout
      -fingerprint -sha256`), confirm both with IT, and put both in `/etc/jitan/app.env`.
      Or IT issues a certificate with the database address in its SAN and gives us its CA.
- [x] **Production refuses `JITAN_DB_SECURE=false`** (2026-10-20, `app_config.dart`).
- [x] **Sign-in attempt limit** (2026-10-31, `auth/sign_in_throttle.dart`): five wrong attempts on
      one employee code block it for 15 minutes, before any hashing and also for the right
      password. Unknown codes count the same, so it shows no code exists. Per code, not per address.
- [x] **Content-Security-Policy** (2026-10-31): the header is in DEPLOYMENT_CONFIGURATION, tested
      with the real app. **IT adds it to Nginx.**
- [ ] **Least privilege** for the API's database account (SELECT/INSERT/UPDATE; IT's
      development account also has DELETE/CREATE/DROP/ALTER). It needs INSERT on the six
      fixed-list tables (`tblTimeRegType`, `tblScheduleType`, `tblDays`, `tblLocationType`,
      `tblDeviceType`, `tblEventType`): Jitan completes them itself (D48).
- [ ] **Database not reachable from the internet** (ENGINEERING_RULES §28a.3): confirm
      with IT that MySQL listens only on the private network / VM and the firewall allows
      only the API host.
- [x] **SQL and data-leak audit** (2026-10-21, §28a): every query reviewed. All values
      are bound parameters; the only SQL text built at run time is fixed text from the
      code (column/table names from enums and constant descriptors, `MembershipFilters`,
      placeholder lists). Two `IN (…)` lists that inlined integer IDs now use
      placeholders (`SqlInList`). Configuration errors no longer send their detail (table
      and row names) to the client; it is logged instead. No database driver in any app,
      no secrets or credentials in the repository, no password, hash, PIN, QR or token
      in log lines. Every non-public endpoint checks a permission; every
      `/companies/{id}/employees/{userId}/…` operation checks that the employee belongs to
      that company. Tests: `sql_injection_integration_test.dart` (hostile text in
      searches and stored names, cross-company reads) and `error_middleware_test.dart`
      (no internal detail in responses).
- [ ] **Parameters are escaped client-side, not prepared on the server.**
      mysql_client_plus 0.1.3 substitutes `:name` parameters into the SQL text after
      escaping (`'` → `''`, `\` → `\\`, values quoted); it does not use server-side
      prepared statements. This is safe because the connection is `utf8mb4` (no
      multi-byte escape tricks) and `Database` accepts only String/int/bool/null values;
      `sql_injection_integration_test.dart` checks the hard cases (`\'`, `\\'`, `''`,
      placeholder text inside values, NUL). **Any driver upgrade or replacement must rerun
      that test.** Option for later: move `Database` to the driver's server-side prepared
      statements (positional parameters, one more round trip per query; to measure).
- [ ] **Sign-in rate limiting / lockout** (`POST /auth/sign-in`, ONB-04 for onboarding and
      recovery). Failed sign-ins are not audited; decide whether they should be, with no
      password or code value logged.
- [x] ~~Company-level access.~~ **Not needed for V1** (product decision 2026-10-13): HR has
      access to all companies, like Admin, so `GET /companies` returning every non-deleted
      company is correct. Revisit if a role limited to some companies is added later.

## DB-DRIVER-01: mysql_client_plus drops the connection on a SELECT error
Status: `OPEN` · worked around

mysql_client_plus 0.1.3 cannot parse an error packet sent in answer to a `SELECT` ("Wrong
first byte 0xff, while decoding getVariableEncInt"): a locking read that MySQL rejects
(e.g. deadlock victim) kills the connection instead of raising error 1213. Errors on
`INSERT`/`UPDATE` are parsed fine. Workaround in place: every assignment transaction takes
the employee's `tblUser` row lock as its **first** statement (a transaction with no locks
cannot be a deadlock victim) and then uses plain reads; no locking reads with joins. Fix
or replace the driver before production.
Worked around since review L8/M6 (2026-11-16):
- Jitan's own `ConnectionPool` replaces the driver's: a connection goes back only while it
  is open, so one the driver dropped is never handed out again, and one whose ROLLBACK
  failed is discarded (closing it makes MySQL roll back). `Database.transaction` runs its
  own START/COMMIT/ROLLBACK, so the driver's "already in transaction" flag can't stick.
- Membership changes take a shared lock on their group rows as their **first**
  statement (no lock held yet, so they can't be a deadlock victim), then the employees;
  schedule saves retry a deadlock or lock timeout. Plain reads stay plain.

## QR-TEMP: Temporary onboarding and recovery QRs
Status: `DONE` (2026-10-08, IT decision) · production multi-instance store pending IT

Signed 10-minute single-use QR tokens (`TemporaryQrTokens`, HMAC-SHA256) with one-time
state in `TemporaryTokenStore` (in memory; never MySQL). HR/Admin: Generate temporary QR
(`…/onboarding-qr`, Figma `153:1214`) and, after Reset account access, the recovery QR
(`…/recovery-qr`, `207:111`), with countdown, expiry and regeneration. Employee app:
onboarding and Sign in → Recover account accept only these QRs (`/onboarding/*`,
`/recovery/*`), with the expired / used / wrong-purpose states (Auth/06C). The permanent
`userQRcode` is the Terminal QR only. Completion is claim → MySQL → consume; the same
device can finish an interrupted completion with the same password.

## Employee management

Order agreed 2026-10-07. Employee Onboarding follows immediately after.

| Task | Scope | Status |
|---|---|---|
| EMP-01 | Employee list for the current company: search, Type from `tblGroup`, all states, responsive, translation keys. Location shows "—" (GAP-11), Onboarding shows Activated / Not activated since ONB-03a, Policy omitted | `DONE` |
| EMP-02 | Add employee: first/last name, code, type (`tblGroup`), phone, in the current company; one transaction incl. audit; duplicate-code and validation errors on their fields. Location and Work policy omitted | `DONE` |
| EMP-03 | Employee details modal from a row click: type, phone, status; Location/Account "—", Work policy omitted | `DONE` |
| EMP-04 | Company assignment (`tblUserCompany`): Employee details → Manage assignments → Companies (Figma `201:472`, `207:292`). **Several companies per employee** (IT, 2026-10-08). Add (audited `employee.company.assigned`, needs `manageEmployeeAssignments` in both companies) and **remove** with confirmation (Figma `207:329`): soft delete `userCompanyActive = 0, userCompanyMFD = 1`, row kept and hidden, audited `employee.company.removed`; re-adding reactivates the same row. The company in the path is not removable in its own context, so one membership always remains | `DONE` |
| EMP-05 | Group assignment (`tblUserGroup`): Manage assignments → Groups (Figma `201:572`, `207:406`). Universal groups (IT, 2026-10-08), no company selector. Add (audited `employee.group.assigned`) and **remove** with confirmation (Figma `207:441`): soft delete `userGroupActive = 0, userGroupMFD = 1`, audited `employee.group.removed`; re-adding reactivates the row. Groups grant no company access | `DONE` |
| EMP-06 | Preferred language (`tblUserLanguage`): Manage assignments → Language (Figma `201:673`) and `PUT /me/language` for the employee. One language per user, updated in place under a user-row lock (concurrent changes never leave two rows); generic audit `employee.language.changed` (GAP-12 accepted). Employee app: Profile → Language (Figma `1612:244`, 2026-11-13) | `DONE` |
| EMP-07 | Credential-group assignment (`tblUserCredGroup`): Manage assignments → Access (Figma `201:778`). Names and levels from `tblCredGroup`, no role names in code. Adds only (CLARIFY-09), duplicates skipped, audited (`employee.credential_group.assigned`). Permission `manageEmployeeAccess` in **every** company of the employee (a credential group is user-wide). **No privilege escalation**: until IT defines the hierarchy (CLARIFY-10), an actor may grant only credential groups they hold themselves; anything else is 403 and not offered in the picker. This holds even with the dev evaluator, so nobody can raise their own access | `DONE` |
| EMP-08 | Onboarding QR from Employee details: shows `tblUser.userQRcode` as a scannable QR (stores a random one once if missing, audited); no-store, never logged or shown as text. **Superseded by QR-TEMP (2026-10-08):** onboarding uses a temporary QR; `userQRcode` is the Terminal QR only | `DONE`, superseded |
| EMP-09 | Import employees (Figma `1419:2` … `1419:404`, roadmap §8): Employees → "Import CSV / Excel" → `/employees/import`. The browser reads an .xlsx or .csv (first row = column names, matched in the current language or English; `,` `;` or tab; at most 500 employees; template download). The server checks every row (`…/employees/import/check`: names, code, lengths, email, codes taken or repeated, group names) and imports the ready rows in **one** transaction, each created and audited exactly like Add employee; rows with a problem are skipped and listed (product owner, 2026-10-21). Nothing is reported before the server confirms | `DONE` |

## AUTH-02: HR/Admin sign-in (phase 10)
Status: `DONE` (2026-10-31)

Sign-in in front of the whole HR web (Figma `1469:2` sign in, `1469:22` wrong password, `1469:44`
no access, `1469:53` signed-in user), designed by us and approved on 2026-10-31.
- `POST /auth/sign-in` as on the phone: generic failures, nothing says whether the code exists.
- **Stays signed in for the session's 30 days** (product owner, 2026-10-31), in the browser's local
  storage, so also on a shared PC until Sign out. A 401 anywhere ends it and shows sign-in.
- **No access** comes from the server's own 403 on `GET /companies`, never from a role name
  (rule §18).
- **Permissions in V1 (product owner, 2026-10-31): IT gives access itself.** Production uses
  `CredentialPermissionEvaluator`: an active credential group linked to an active module opens
  everything, in any company. Steps for IT: DEPLOYMENT_CONFIGURATION, "Giving HR access".
- Forgot password: HR/Admin-assisted, like employees; recovery finishes in the phone app.

Local storage is readable by any script on the page: the Content-Security-Policy in
DEPLOYMENT_CONFIGURATION keeps other sites' scripts out (SEC-01).

## AUTH-03: The very first HR person
Status: `DONE` (2026-10-31)

An onboarding QR is generated by HR, so on a fresh database nobody could get the first password,
and a password can't be typed into MySQL (it is an Argon2id hash). `bin/first_hr.dart`
(`jitan-first-hr`, one step since 2026-11-13) lets IT set the person up on the server: the employee,
their access group, its module and the password, in one transaction; the password asked in the
terminal, never on the command line; only for someone with no password; every step audited.
Steps: DEPLOYMENT_CONFIGURATION, "The very first HR person".

## REP-01: Monthly hours report (phase 7)
Status: `DONE` (2026-10-31)

HR sees one month per employee and exports it (Figma `1467:2` month, `1467:230` export,
`1467:391` an employee's month, `1467:631` empty), designed by us and approved on 2026-10-31; the
older Reports frames were demos with dummy data.
- `GET /reports/hours?from=yyyy-MM-dd&to=yyyy-MM-dd&company=`: calculated when opened, never stored (D24), from the
  same days as Time records. Permission `viewReports`, checked per company.
- **Only what Jitan can calculate** (product owner, 2026-10-31): planned, registered, difference,
  days to review. No overtime, absence, attendance percentages or company totals.
- Planned counts days up to today, so the running month's difference means something; non-work
  days are not planned. Days to review (missing start or finish, a correction waiting, no
  registration) stay out of Registered until fixed.
- An employee in two companies shows under each with all their hours (GAP-03).
- Export in the browser: Excel, or CSV with semicolons for Excel in Belgium. A text that a
  spreadsheet would run as a formula is neutralised.

Transports and kilometres (D23) are in since D46; the project report is REP-02.

## COMP-01: Companies managed in Jitan · `DONE` 2026-11-11

IT's database starts empty, so HR adds the companies (Figma `1524:2`, a company `1524:105`, Add
company `1524:233`, just added `1524:350`, nothing yet `1524:453`). A company holds only its name.
- `POST /companies`, `PUT /companies/{id}`, `POST /companies/{id}/deactivate|reactivate`
  (permission `manageCompanies`), each audited (`company.created|renamed|deactivated|reactivated`).
  A name in use is refused ignoring capitals and accents (CLARIFY-16); the pop-up says so while typing.
- The page: a count, search and All · Active · Inactive pills, the whole row opens the company in a
  pop-up (rename, Deactivate/Reactivate, View employees), the employee count opens Employees,
  inactive companies grey, the exact time on hover. Right after adding: the row lights up and a
  message offers "Add employees". The first time: one calm line and the button, no card.
- The Locations and Terminals columns are gone: a company has no places or terminals of its own.
- 2026-12-14, a calmer list and a fuller company (Figma `1666:2`, a company `1666:179`): initials
  before each name, the employees in words ("22 employees", "No employees yet"), no Status column
  (only an inactive company is tagged), a quieter Last updated, a thin line between rows, and
  "10 active · 1 inactive" under the title. An opened company shows its first five employees
  (`GET /companies/{id}/employees`), "View all 22" and "and 17 more", when it last changed, and
  what Deactivate does under the word.
- 2026-12-14, the top of the page (Figma `1668:2`): the title alone, then one line of controls all
  40 px high: search with a magnifier, the filter with its counts ("All 11 · Active 10 ·
  Inactive 1", in place of the count under the title) and Add company at the right; on a tablet
  the filter goes under the search, on a phone all three under each other. Built on Companies
  first; the other lists keep the earlier header until the product owner decides.
- 2026-12-14, quiet tabs and search (Figma `1669:2`): the filter is plain words with their counts
  at the left, the chosen one dark with a thin line under it (`JitanTextTabs`), no box; the
  search (260 px) and Add company stand at the right. On a tablet the tabs go above the search
  and the button, on a phone all three under each other.
- 2026-12-14, a calmer company (Figma `1672:2`, the question `1673:4`): the employees on thin
  lines without a box, "Employees 22" with **Add employee** beside it (the Add employee panel
  with this company already chosen; an active company only), one link "View all 22 employees",
  Deactivate in its own block, and Last changed beside Close and Save under a thin line. Under
  the pointer an employee's code gives way to **Take out** (on a phone it stands after the
  code): the same question and words as on the employee, the same endpoint
  (`DELETE /companies/{other}/employees/{id}/assignments/companies/{this}`). The server takes
  an employee out only through another company of theirs, so someone who works only for this
  company is not taken out and the question says what to do instead. Rule unchanged.
- 2026-12-14, a quiet Add employee (Figma `1679:2`, after the calmer `1676:2`): no headings and
  no line (room alone sets the person apart from their work), no example texts in empty fields,
  "Used to sign in" after the Employee code label like "Optional", Phone beside the code and
  Email on its own line, and the bottom row as on a company (a thin line, Cancel as a button).
  A company that is not in the list is its last row, "+ Add a company", always in sight under
  the scrolling options (`actionLabel`/`onAction` on `JitanMultiSelectField`).
- 2026-12-14, an inactive company (Figma `1680:2`): that comes first, in a calm band with
  Reactivate ("This company is inactive. It can’t be chosen until you reactivate it."), before
  the name; without employees it has no Employees section. Under the title only the status when
  there are no employees, so "No employees yet" is said once.
- 2026-12-14, the Employees list as Companies (Figma `1682:2`): the title alone with the quiet
  company chooser beside it ("PCA ⌄", `JitanInlineSelect`), text tabs with counts (All, Active,
  Not set up, Inactive), then search, Import and Add employee at the right. Four columns
  (Employee, Code, Group, Schedule) on thin lines; no Status column: only Not set up and
  Inactive are tagged, after the name. "Type" became "Group" and "Import CSV / Excel" "Import".
- 2026-12-14, column headings stand out (Figma `1683:2`): bold and in ink at the same size,
  not grey, on every list (`JitanTextStyles.tableHeader`).
- 2026-12-14, the Groups list as Companies (Figma `1685:2`): the title alone, text tabs with
  counts (All, Active, Inactive), search and Add group at the right. Three columns on thin
  lines (Group with its initials, Employees as "22 employees" / "No employees yet", Schedule);
  no Status column: only an inactive group is tagged, after its name. Still with the old top:
  Locations, Terminals, Schedules, Projects.
- 2026-12-15, an employee, as a company (Figma `1687:2`, not set up `1687:256`, inactive
  `1687:510`): initials before the name, the facts on thin lines without a box, what is
  missing said in words ("No group", "No schedule", "Not added") in place of a dash, the
  actions as two rows on thin lines, Deactivate in its own block with what it does, an
  inactive employee said first in a calm band with Reactivate, and a thin line above Close.
  "Type" became "Group". **A screen is always redone with its panels** (product owner,
  2026-12-15).
- 2026-12-15, Companies, groups and access without the box (Figma `1689:2`): initials before
  the name, the four tabs as plain words (`JitanTextTabs`), the options on thin lines in the
  panel itself, so a short list no longer leaves an empty container, and a thin line above
  Cancel and Save. The list is as high as the window allows in whole rows (5 to 12), the same
  on every tab.
- 2026-12-15, Companies and Groups say what the employee has, then add (Figma `1690:2`,
  adding `1690:232`): "Works for 2" / "Member of 2" with only their own, each with its
  initials and Take out under the pointer (always on a phone) where the server allows it;
  then "+ Add a company" / "+ Add a group", which brings out the rest with a search and a
  checkbox before each. Save then says what it does ("Add 1 company"). The two lines "can
  work for several companies" and "hours come from the group" are gone. Language and Access
  stay a plain list.
- 2026-12-15, the reset question in one sentence and the code alone (Figma `1691:2`,
  `1691:167`): "Reset access?" says what happens and what to check first in one sentence,
  with "The Terminal QR stays the same." small under it; no box, no bullets. The temporary QR
  (onboarding, recovery and the last step of Add employee) has its instruction under the
  title, the code without a card, the timer and "Can’t scan? Copy setup link"; "Make a new
  QR" shows only once the code has expired (closing and opening again replaces a good one).
- 2026-12-15, Locations as Companies, with its panel (Figma list `1694:2`, a location
  `1694:139`, inactive `1694:318`): the title alone, text tabs with counts, search and Add
  location at the right; three columns on thin lines (Location with its pin, Address, Area),
  no Status column: only an inactive location is tagged. The panel has the pin before the
  name, "Active" under it, Deactivate in its own block with what it does, an inactive
  location said first in a calm band with Reactivate, and a thin line above the buttons with
  "Changes apply to employees right away." beside them. **The map shows the whole area**
  (`LocationMapFit`): it zooms to fit the circle when it opens, when the area or the window
  changes, and after the pin is moved out of view; one fixed zoom cut the circle from about
  110 m. The map takes the height the window has left (200 to 480), so nothing is empty
  under the fields. Also in Add project, which uses the same map. Still with the old top:
  Terminals, Schedules, Projects.
- 2026-12-15, the pin is easy to drag: it takes the pointer the moment it is pressed (the
  map moved on the first pixel, sooner than the pin's own drag was recognised) and follows
  the pointer itself.
- 2026-12-15, **the area is at most 100 m** (product owner; was 200), in four stops: 25, 50,
  75 and 100 m (`LocationRequest.maxRadiusMeters`, `LocationFormController.radiusStepMeters`).
  A location from before keeps a wider area until HR changes it: the server checks the area
  only when it changes, and the panel says the real value with the slider at its end. The
  control (Figma `1697:2`): "Area" and the value on one line, the slider over the whole
  width with a dot at each stop, the two ends and "50–100 m works best" under it. The bottom
  of the panel is quiet again: a thin line, Deactivate at the left of Cancel and Save; the
  block and "Changes apply to employees right away." are gone. An inactive location keeps
  its band with Reactivate.
- 2026-12-15, the area is chosen freely (product owner): the slider moves to the metre between
  25 and 100 m, with no fixed stops and no dots; the four stops of 25 m are gone.
  The lowest area is 10 m (product owner, 2026-12-15; was 25). A phone's position is often
  10 to 30 m off, so an area under about 25 m can miss people who are there: the hint
  "50–100 m works best" stays.
- 2026-12-15, **Search an address** above the map, in Add location and on a location (Figma
  `1700:2`, the list `1700:173`, picked `1700:344`): after three letters the addresses the
  map knows open under the box (`AddressGeocoder.suggest`, Mapbox Geocoding, nearest first);
  picking one fills Street, Number, Postcode and City, moves the pin there and puts the
  cursor in Name. The fields stay and can be typed by hand as before. A click on the map
  with no address yet fills in the one at that spot (`AddressGeocoder.at`); an address HR
  typed or picked is never replaced by moving the pin. Nothing found is said on the map
  ("No address found. Place the pin on the map."). The keyboard starts on the search; Tab
  goes on to Name and the fields, then the map and the area. Not yet in Add project, whose
  panel is laid out differently (it does get the address at a clicked spot).
- 2026-12-15, **Terminals as Companies and Locations** (Figma `1701:2`; a terminal `1701:95`,
  inactive `1701:264`, Add terminal `1702:45`): the title alone, All / Active / Inactive as
  text tabs with their counts, search and Add terminal at the right of the same line, rows
  on thin lines. Status and Last seen stay, since they say something about each tablet. The
  panel has the kind, the serial number and the last scan on thin lines (no grey box) and a
  quiet bottom: a thin line, Deactivate at the left. What comes next is the main button:
  Connect until a tablet is connected, Edit after (with Reconnect beside it). An inactive
  terminal says so in the band with Reactivate (`JitanInactiveBand`, shared with Locations)
  and keeps only Edit. Add and Edit terminal got the thin line; the Connect pop-up and the
  Deactivate question are unchanged. Still with the old top: Schedules, Projects.
- 2026-12-15, **Schedules as Companies** (Figma `1704:2`; a schedule `1704:99`, different
  hours `1704:227`): the title alone, All / Active / Different hours as text tabs with their
  counts, search and Add schedule at the right of the same line, rows on thin lines. No
  Status column: only a group whose employees have different hours is tagged, after its
  name. The panel has the days, hours, break, tolerance and rounding on thin lines
  (`JitanFactList`, shared with Terminals) and a thin line above Remove hours, Remove break,
  Open group and Edit. Different hours are said in a band (`JitanInactiveBand`, its button
  now optional). Create and Edit schedule keep their content and got the thin line above
  the note and the buttons. Still with the old top: Projects.
- 2026-12-15, **Create schedule never ends in "already has a schedule"** (Figma `1707:2`,
  `1707:191`): the Group list shows the groups without a schedule first and, under a thin
  line, those that have one with a quiet "Has a schedule". Choosing one of those turns the
  panel into Edit schedule, filled in (`ScheduleFormController.selectGroup`); the Group row
  stays, and choosing a group without a schedule after that starts empty again, so a
  schedule is never copied to another group by accident. Opened from a schedule's Edit the
  group stays fixed under the title, as before. `JitanSelectOption` gained `detail` and
  `startsGroup` for this.
- 2026-12-15, **Projects as Companies** (Figma `1705:2`; a client site `1706:2`, Add project
  `1706:180`, inactive `1706:365`): the title alone, All / Active / Inactive as text tabs
  with their counts, search and Add project at the right of the same line, rows on thin
  lines. No Status column: only an inactive project is greyed and tagged. In the panel the
  line under the name says "Active · Client site" ("Changes apply right away." is gone) and
  the kind switch shows only in Add project, since a project keeps its kind. A client site
  has **Search an address** above the map, as Add location (the open point of the note
  above), and its map takes the height the window has left. A thin line above Deactivate,
  Cancel and Save; an inactive project says so in the band with Reactivate. Every list page
  now has the new top.
- 2026-12-15, **Time records and Reports as Companies** (Figma `1709:2`, a day `1710:2`, More
  `1711:1588`, corrections `1711:2`, `1711:283`, `1711:566`, `1711:842`, phone `1711:1834`;
  Reports `1710:298`, an employee `1710:542`, projects `1711:1123`, a project `1711:1291`,
  phone `1711:1929`): the title alone, with the period (and Export) at its right. Time
  records: the Show menu became plain tabs, All / To review with its count / Finished, and
  More for the other statuses; chosen there, or opened from a Dashboard link, the tab says
  the status ("Late"). Search and Company at the right of the same line. "Clear" is gone:
  All, the × in the search and All companies undo each filter. Reports: Employees / Projects
  are plain tabs, the table rows sit on thin lines. Every panel of both pages has its times
  on thin lines instead of a grey card, and a thin line above the note and buttons.
- 2026-12-16, **Work hours live in one place: Groups; the Schedules page is gone** (product
  owner; Figma `HR / Groups V4`: the list `1735:2`, a group `1735:96`, create group
  `1736:2`, searching `1736:312`, phone `1736:920`). Schedules itself is unchanged in the
  server and the database; only its own page, menu item and `/schedules` route in the HR
  website are removed. The Groups list shows Group, Employees, Work hours and Break (a
  phone: Group and the hours); "No work hours yet" in grey, and a group whose employees
  have different hours is tagged after its name. The group page says only the exceptions
  on an employee's line: "Choose their hours" in amber when HR must act (counted in the
  title, "1 to look at"), the other group's hours in grey, nothing for the rest; the
  columns are Employee and Company, and the amber band is gone. Work hours & break on that
  page is the one place to set, change and remove them: Remove hours and Remove break
  moved there from the Schedules panel. Create group lists only the chosen employees, and
  the matches while HR searches. Add employees is unchanged. Left to tidy: the schedule
  panel can still pick a group (`ScheduleFormController.selectGroup`), which nothing in
  the website opens any more.
- 2026-12-16, **A group opens in the side panel, not on a page of its own** (product owner;
  Figma `HR / Groups V5 — a group in the panel`: Employees `1740:2`, Work hours
  `1741:52`). A click on a row keeps HR on the Groups list and opens the group at the
  right: its name with "Active · 21 employees · 1 to look at", and two tabs. Employees
  opens first, so the names get the whole panel: the search and Add employees on one
  line, one line per employee with their company and only the exceptions said. Work hours
  has the days, hours, break, tolerance and rounding, Remove hours and Remove break at
  the left and Edit at the right. Deactivate and Rename are at the bottom; an inactive
  group says so and offers Reactivate. What changes in the panel shows in the list behind
  it. The group page and its `/groups/{id}` address are gone.
- 2026-12-16, **Time records shows five employees on every day** (product owner; Figma
  `HR / Time records V6` `1743:2`). A day with more than five people shows five and one
  line for the rest ("3 more not started", "3 more with no registration", "3 more
  finished on time", or "3 more" when they are not alike), with Show and Hide. The five
  are those HR should see first: a day to fix or look at, then the other days, then
  finished on time, not started, no registration. A day with five or fewer shows
  everyone. A search or a status filter shows every match. The heading counts everyone.
- 2026-12-16, **The tablet's screens, larger and calmer** (product owner; Figma
  `Terminal V4` section `1747:2`, twelve frames). Drawn for 1280 × 800 and scaled as a
  whole to the tablet, so the words are as large on every tablet as drawn. Scanning and
  choosing are on warm white: the clock at 168, a larger camera window with one frame
  that shows where to hold the phone. A result (checked in, checked out, already
  checked in, tablet ready) turns the whole screen dark ink with the name at 84 in
  white and a thin bar that runs out before the camera is back; green is not used,
  because it is not a brand colour. A problem (ask HR, outside 05:00 to 19:00, no
  connection) stays light with the amber mark and one dark button. Change project is
  large cards, three across, the current one outlined and tagged "Now"; a fourth starts
  a second row. Buttons are 72 high. The flow, the texts and the server are unchanged.
  Not checked on a real tablet yet. Visitors are drawn as a proposal only (`1746:2`).
- 2026-12-16, **Anyone can choose a project at the tablet** (product owner; Figma
  `1751:2` no project yet, `1751:24` the cards, `1751:71` the search). Before, the
  tablet offered only projects someone had worked on, so a new employee could choose
  nothing there. Now: someone with no project sees "No project yet" and Choose; the
  cards are four across, their five most recent projects, Transport and "Another
  project"; that opens a search of every active project by part of its number or name
  (`POST /terminal/projects`, proven by the employee's QR like a switch, matched in the
  server and never in SQL, at most 20). A project chosen once is among their cards from
  then on. The search goes back to the camera after 30 quiet seconds. `canChoose` in
  the scan answer says whether projects are used at all. No database change.
- 2026-12-16, **Visitors** (product owner; Figma Terminal V5 `1757:2`, HR `1758:2` the
  list, `1758:252` a visit; GAP-10). Built on a proposed table, `tblVisit` and
  `tblEventLog.visitID`, in the local database only (PROPOSED_TABLES), and only with
  `JITAN_DEV_VISITORS=true`, which production refuses: IT's database has no such table
  yet. A visitor is not a user and has no company. **Tablet** (office terminals only; every terminal since 2026-12-17):
  "I'm a visitor" under the camera, then arriving or leaving. Arriving is two steps of
  one size (who are you: name, phone, company optional; who are you visiting: their name
  as typed, number plate optional), then "Welcome, Sarah". Leaving: the phone number
  given on arrival finds the visit, Check out, "Goodbye, Sarah". The tablet never lists
  employees and its answers hold no phone number. A visitor's screen left alone for a
  minute goes back to the camera. **HR**: a Visitors page in the menu, only where the
  server has visitors (`GET /features`): Here now, Today and Earlier (30 days), a search
  by visitor, company or who they came for, a visit in the side panel, and Check out for
  someone who forgot, audited under HR's name. HR adds no visitors. Not checked on a
  real tablet yet.
- 2026-12-17, **Birthdays** (product owner; Figma `1773:2` Add employee, `1773:223` the
  employee, `1773:437` Dashboard, `1773:603` the app; GAP-17). Day and month only, on proposed
  `tblUser.userBirthDay`/`userBirthMonth` in the local database (PROPOSED_TABLES), only with
  `JITAN_DEV_BIRTHDAYS=true`; IT will add them. Add employee: a Birthday beside Email ("14 mar",
  "14/3" → "14 March"). The employee's panel: Birthday under Phone. Dashboard: "Birthdays this
  week" under Needs attention, whose birthday it is first in Today with a 🎂; both left cards
  show two rows with "See all N" / "Show fewer", and Today holds as many people as fit beside
  them, so the bottoms line up. App and employee website: "Happy birthday, Disan! 🎂". 29
  February falls on 28 February in other years. Not yet: changing a birthday after Add
  employee (no Edit details exists).
- 2026-12-17, **A visitor's photo, kept a week** (product owner; Figma `1757:63`, the
  circle in `1758:252`). Arriving is now three steps: the third, "A photo for
  reception", takes one with the tablet's front camera (Flutter's `camera` plugin), or
  Skip checks in without. The photo is sent with the check-in and kept only by the
  server, in `tblVisit.visitPhoto` (proposed, local database only), one week from
  arrival: cleared at start and every hour, and never shown after. HR sees it in the
  visit's side panel, in the drawn 96 px circle; without one, the initials. A photo the
  camera can't take, or the server refuses (not a JPEG, over 300 KB), says so on the
  photo step. Not checked on a real tablet yet. A visitor who asks may have it removed
  sooner: HR's Remove photo beside it in the side panel asks first (Figma `1760:2`,
  `1760:103`), then the server clears it and audits it under HR's name, and the circle
  shows the initials.
- 2026-12-17, **Visitors by period** (product owner; Figma `1762:2` all visits, `1762:82`
  choosing a period, `1762:282` several days, `1762:362` none, `1762:506` inside now). Two
  tabs replace Here now / Today / Earlier: **Inside now**, with its count in a small badge and
  no period, and **All visits** with the Dashboard's period picker (Today at first, remembered
  in the browser). Under the title, "2 inside now". Over several days an arrival carries its
  day ("Tue 15 Dec · 07:55"); a period without visits says so inside the page ("No visitors
  on Wednesday 16 December"). `GET /visitors?from=…&to=…` answers `inside` and the period's
  `visits` (workplace dates, at most 366 days, checked as the reports' periods).
- 2026-12-17, **Time records: date first, titles once** (product owner; Figma `1766:2`, V7b).
  Each day's date comes first, then its card with a thin border; the column names are the
  grey top band of the first open day's card only, never repeated. A click on a day's date
  (⌄ / ›) folds or opens it. ‹ and › beside the period step to the period before or after
  (`ChosenPeriod.stepped`: a period by its own length, a month by months, a year by years,
  never past today; a shortcut it lands on is named so). The page header's action now keeps
  to two thirds of the line, so it gives way on a narrow window.
- 2026-12-17, **Visitors at every terminal, for now** (product owner). Office, workshop
  and vehicle terminals all offer "I'm a visitor" (was office only, D18). The rule stays
  in one place, `VisitService.offeredAt`, so it can be narrowed again later.

## REP-02: Project report (D24) · `DONE` 2026-11-11

**Period, not month** (product owner, 2026-11-11): both reports take any period with the
Dashboard's picker (shortcuts, two calendars, Apply; Figma `1475:16`), "This month" at first,
remembered in the browser, one period for both views. The picker now lives in
`apps/admin_web/lib/src/period/` and is shared by the Dashboard, Reports and Time records. Its custom dates (Figma `1657:2`,
2026-12-11): Start and End take a click on a day or a date typed any way (`5/1`, `5 jan`,
`05-01-2026`), read on Enter or on leaving the field; a month's name opens a chooser of months
and years; the period and its number of days stand beside the buttons. Its days (Figma `1659:2`,
2026-12-14): a circle on the start and the end, one soft band between them, rounded where a
week ends, and a dot under today; weekdays with two letters, days that cannot be chosen in a
readable grey, and a deeper shadow under the picker (Figma `1661:2`). Exports are named
by period (`jitan-hours-2026-10-01_2026-10-31.xlsx`).

Reports has "Employees | Projects" (Figma `1515:2`, a project `1515:190`).
`GET /reports/projects?from=yyyy-MM-dd&to=yyyy-MM-dd`, calculated when opened, never stored, for the employees
of every company the viewer may see (each checked, §28a.5); a project has no company (D44).
- **Worked**: each activity row on the project until the next one or the finish, inside the
  day's rounded start and finish, without time away or else the break, so a day on one project
  adds up to the hours report. Days to review stay out until fixed.
- **Travel and trips**: a trip belongs to the project it arrives at, else to the one it leaves
  from; time as in the hours report, distance the normal route (D23), never part of Worked.
- Export: one row per project (Excel or CSV).
- Every person's trip counts. Counting a shared van trip once is parked (PRODUCT-CLARIFY-VAN-TRIP,
  product owner 2026-11-11, following IT).

## PROJ-01: Projects as address rows (D44) · `DONE` 2026-11-10

A project is a `tblAddress` row of the kind "Project location", named "<SAP number>
<name>". HR's Projects page (Figma `1512:2`) lists them with their place, status and when
last used; Add project is a client site (address, pin, area) or internal work at one of
our workshops (`1512:114`, `1512:305`). Employees pick any active project: the phone's
Choose a project (`1512:502`), the website's Projects page and switch, and the tablet.
The one used last is the default and the project a day starts on.

Left out of this version, because `tblAddress` has no place for it: a project's company
(the day counts for the default company, so company switching is gone), type, status,
start and end dates, description, and assigned employees. The local proposal tables are
removed. Waiting: SAP's API (D43), which will add the projects instead of HR.

Once SAP adds most projects, adding one by hand becomes rare. Then revisit how much room
Add project takes on the list; for now it stays the red header button (product owner,
2026-11-12).

## WEB-01: Employee Web
Status: `DONE` on the approved redesign (Figma `1499:*`, `1501:*`, 2026-11-01)

`apps/employee_web`: sign in, Home, My QR, Switch activity, Period by month, adding a missing time
(it waits for HR), Projects, Profile, Change password. A phone width gets a menu.

Left out on purpose: Start and Finish, which stay on the phone and the terminal. QR sign-in,
sessions and trusted devices wait for GAP-05. Registration method and notifications belong to the
phone. Privacy pages have nothing behind them yet.

Different on purpose: the Sent to HR window uses the shared success window. A day with something
registered shows its hours on a phone width, and otherwise its status.

## TERM-01: Terminals
Status: `IN PROGRESS`: built on IT's device tables (GAP-09, 2026-11-10); needs a real tablet

HR manages terminals (Figma `1488:2` …, `1494:*`) and connects a tablet with a temporary QR. The
tablet app (`apps/terminal`, Figma `1489:*`, `1494:*`) is a scanner from the first screen, so
nobody taps anything: the first scan of the day checks in, a later one asks "Check out, or change
project?" when there is a project to choose, and checks out when there isn't (D41, 2026-12-18). No offline
scanning in this version (D42). Visitors came later, on a proposed table (2026-12-16, below).

The approved redesign replaces the older Terminal and HR Terminals frames. Different on purpose:
the Connected window uses the shared success window, and on a phone width Deactivate and Remove
sit under the details because they don't fit beside the buttons. "This terminal is switched off"
has no frame of its own: it uses the layout of "That didn't scan".

A result fills the dark screen, left-aligned (Figma `1754:2`, `1754:29`, 2026-12-16): a small
tick with what happened and the time, then the greeting. Under a check-in the tablet says the
project Jitan already knows ("You're working on", with Change), or "No project yet" with Choose.
After a project is chosen it says so back from the server's answer ("You're now working on … from
09:43") before the camera returns. A thin line at the bottom runs out as the camera comes back.

Not seen on a real device: scanning itself, with the front camera. Which camera a tablet uses
depends on how it is mounted, and it is the front camera for now.

## LOC-02: Phone detection (phase 4, slice 2)
Status: `IN PROGRESS`: built; **leaving not yet seen on a device**, a real Android phone is needed

On Automatic the phone watches `GET /me/locations` with Android geofences (`native_geofence`,
all of it behind `LocationWatcher`, rule §27), also with the app closed:
- **Arriving (D33):** entering is remembered; after 5 minutes inside the start goes to the server
  as `method: geofence` with `addressId`, at the moment of entering. Android's "stayed" event can
  be late or missing (on the emulator it never came), so opening the app and leaving apply the
  same five minutes.
- **Leaving (D32):** only remembered on the phone; Today shows Temporarily away (Figma `19:52`).
  Back at any recognised location: no longer away. A start while the day runs adds nothing.
- **Profile / Registration method** (Figma `94:2`): stored on the phone (GAP-07), asks for
  location also with the app closed.
- Android drops geofences on install or update while the plugin still lists them, so they are
  registered again once per install.

Seen on the emulator with the app in the background: geofences registered and re-created, the
"entered" event, the callback, and the start stored at the moment of entering. **Not seen:** the
"stayed" and "left" events; those are covered by tests only. On an emulator Google's location
service rarely looks at the position, so this needs a real phone: arriving and leaving, app
closed, phone locked, overnight, after a restart.

Known limits:
- Google Location Accuracy must be on (geofences are refused otherwise). Profile / Location
  permission (Figma `94:23`) says so; its not-allowed and check-settings states reuse that frame.
  Calmer than the frame on purpose: the three uses are one grouped list, and the main button shows
  only when something needs fixing.
- Android advises a radius of at least 100 m; the 50 m default may react late or miss a visit.
- A start that can't be sent is lost, and Today still offers Start work: queueing waits for
  PRODUCT-CLARIFY-OFFLINE.
- iOS has no "stayed" event, and is not built (phase 11).
- The app's own onboarding step does not yet ask for location with the app closed: it is asked
  when Home opens or when the method is saved.

Trips (D40), built, tests only until a real phone shows a "left" event: a phone that left one
location and stayed at another sends `POST /me/activity/trip`, and keeps it until the server has
answered. The server records it when one end is a client project of theirs. Passing a location on
the way changes nothing. Known limit: the question after 1 hour can appear during a long drive.

Slice 3, built: after 1 hour away a notification set on the phone itself (cancelled on return) and
"We need one answer" (Figma `19:76`). Every answer stores the time they left as a finish (D34b).
Break / personal stays on Temporarily away until they return; Travelling and Other use the time
entry screen, with a reason, and wait for HR. The server counts the minutes from a finish to the
next start as time away, which replaces the automatic break. Not on a device yet: it needs a
"left" event. The notification is in English when the app is closed.

Different from Figma, on purpose: the note says "the time you left" instead of a rounded time,
because rounding is the server's (rule §6).

## LOC-01: HR Locations (phase 4, slice 1)
Status: `DONE` (2026-10-31), except the real map, which needs a Mapbox token

HR manages the places where Jitan recognises employees (Figma `1465:2` list, `1465:177`
empty, `1465:301` add, `1465:482` name in use, `1465:664` edit, `1465:846` deactivate,
`1466:2` phone), designed by us and approved by the product owner on 2026-10-31:
- A location is a `tblAddress` row with one `tblGeofence` through `tblGeofenceAddress`.
  One shared list until IT links addresses to companies (GAP-03, D36).
- `GET/POST /locations`, `PUT /locations/{id}`, `POST /locations/{id}/deactivate|reactivate`.
  Audited in one transaction (`location.created`, `.changed`, `.deactivated`, `.reactivated`).
- **Map (product owner, 2026-10-31): Mapbox.** Build with `--dart-define=JITAN_MAPBOX_PUBLIC_TOKEN=pk.…`,
  a public token limited to Jitan's web addresses in Mapbox; never in the repository. Without
  it the page says the map is not set up, and a new location can't be placed.
- The typed address goes to Mapbox Geocoding to start the pin near the entrance. HR then drags
  the pin or clicks the map; from then on the address no longer moves it.

Different from Figma, on purpose: "Click the map to place the pin" appears before any pin
exists (no frame for that moment); the Mapbox attribution line is required by Mapbox.

To check before production: that Mapbox's terms allow keeping the pin's coordinates when the
pin started from a geocoding result, and Mapbox's cost and data terms with IT.

## TR-07: Employee app My QR (phase 3, slice 6)
Status: `DONE` (2026-10-26)

The employee's Terminal QR on the phone (Figma `50:67`):
- `GET /me/terminal-qr` (`TerminalQr`): the signed-in user's permanent `tblUser.userQRcode`,
  sent with `cache-control: no-store`; 404 when none is stored. No permission: the signed-in
  user only. Never logged; `TerminalQr.toString` hides the value.
- **QR** tab in the bar (Home · Period · QR · Profile): name, "Employee QR", the code and
  "Ready to scan". Fetched each time it opens, never stored on the phone, shown only as a QR.
  No QR stored: says so; a failed load offers Try again.

The Terminal QR never onboards or recovers an account (temporary QRs do, QR-TEMP).

## TR-06: Employee app Period (phase 3, slice 5)
Status: `DONE` (2026-10-23)

The employee's own time on the phone (Figma `35:57` this day, `48:2` week, `48:49` month,
`398:6` view menu, `99:56` day details, `99:121` no activity, `100:2` missing end time):
- `GET /me/period?from=&to=` (`MyPeriod`, at most 62 days): every day as on HR's Time records,
  planned minutes from the schedule (work window − break) and registered minutes of finished
  days (rounded finish − rounded start − break). No permission: the signed-in user only.
- **Period** tab in the bar (Home · Period · Profile). This day: registered so far and today's
  timeline. This week: total, a bar per day, daily records. This month: planned and
  registered, a calendar with dots (worked, planned, needs attention, today).
- **Day details**: registered time, status, planned/actual times, timeline, previous/next
  day (not past today). A past day with a missing start, finish or both offers to add it
  with a comment; it is sent as a correction and waits for HR (D30, D31).

Different from Figma, on purpose: the timeline holds
registrations and corrections only (workplace events need geofencing, phase 4); "Daily
breakdown" / "Weekly breakdown" left out (projects wait for IT); the missing-time sheet
does not quote a rounded start (a correction is rounded when HR approves it).

## TR-05: Employee app Today (phase 3, slice 4)
Status: `DONE` (2026-10-22)

The employee registers start and finish on the phone (Figma `1444:3`, `1436:128`,
`1436:2`/`43`/`84`, `1436:172`, `1436:213`, first day `22:2`, greeting `1452:2`):
- `GET /me/today` (`MyDay`): today's schedule (start, finish, break), today's day exactly as
  HR's Time records builds it, `firstDay` (never registered), and the registered time of a
  finished day: rounded finish − rounded start − break (D4, D13), none while a correction
  waits for HR (D31). No permission: acts only on the signed-in user.
- **Today**: personal greeting by the phone's time of day; **Start work** / **Finish work**
  (entry `now`); "Forgot to start?" / "Finished earlier?" open the correction screen
  (reason required, "Use scheduled time", waits for HR, shown as "Waiting for HR approval" /
  "WAITING FOR HR"); the day complete with the server's total. A time still to come is
  refused on the phone and by the server; a failed save shows the red note and Try again.
- **First day**: right after onboarding (no registration yet) the app asks "When did you
  arrive?", set from the schedule, with no reason (D30).

Different from Figma, on purpose: the navigation bar shows Home and Profile only (Period
and QR have no screens yet, rule §31); 22:2's "BRANCH MOUSCRON" chip is left out (no
workplace before geofencing). Not built: offline queueing (PRODUCT_CLARIFICATIONS, offline),
QR and geofence registration.

## TR-04: HR corrections (phase 3, slice 3)
Status: `DONE` (2026-10-22)

HR/Admin correct time from Time records (Figma `160:220`, `160:338`, `272:457`, `273:166`,
`272:547`), following TIME_ENGINE_ANALYSIS D4, D7, D8, D30, D31:
- **Correct time** (day detail → "Correct time"; "Fix" on a day without registration): HR
  types the actual start and/or finish (workplace-local `HH:mm`); the registered time is
  what the server's rounding makes of it, shown before saving (`…/rounding`) and never
  edited by hand (D7). Only changed times are saved, each as a "… – corrected" row with the
  reason and its rounded row; the previous rounded row is switched off, nothing deleted.
- **Resolve missing start/finish** ("Fix"): set the missing time, or **Mark as non-work**
  (every row of the day switched off, the reason kept). The reason is typed: the ERD keeps it
  as text and has no list of reasons (Figma shows a dropdown).
- **Review correction** ("Review"): an employee's correction counts only once HR approves it
  (D31); **Approve** and **Reject** added to the frame. "Submitted 09:14 today" left out (not
  sent by the server).
- **Correction saved** after the server confirmed; the list reloads.
- Statuses now include **Corrected**, **Pending review**, **Non-work** and **No
  registration** (a past scheduled working day without any row, from the employee's first
  registration on). The day detail has the **detailed registration timeline**
  (registrations and corrections; absences and workplaces come with geofencing).
- A correction is made in the filtered company when the employee belongs to it, else in the
  employee's first company; the right `correctTimeRegistrations` is checked there. Every
  write is audited in the same transaction (`time.corrected`, `time.correction.approved`,
  `time.correction.rejected`, `time.marked_non_work`).

## TR-03: HR Time records (phase 3, slice 2)
Status: `DONE` (2026-10-22)

`GET /time-records` and the HR/Admin page "Time records" (Figma `160:2`, day detail
`160:94`). One row per employee per workplace-local day: the earliest actual start and latest
actual finish, each with the rounded time stored with it (times also sent as local `HH:mm`,
so clients never convert), the method (Automatic / QR / Employee) and a calculated status:
Complete; **Working** for today's open day (product owner, 2026-10-22); Missing finish on an
earlier day; Missing start. Filters: company (all, each checked) · employee search · period
(this/last week, this/last month; weeks start Monday) · status · Reset all. The day detail
shows actual and rounded start and finish and, for a time entered afterwards, its reason.

Corrections, Pending review, Corrected, Non-work, No registration and the detailed timeline
followed in TR-04.

## TR-02: Register start and finish (phase 3, slice 1)
Status: `DONE` (2026-10-22): server, and the employee app Today screens (TR-05)

`POST /me/time-registrations` (`RegisterTimeRequest`). Per TIME_ENGINE_ANALYSIS D4–D10 and
D30: two `tblTimeReg` rows in one transaction, the **actual** time ("Start – actual – Manual";
`entry` now = tapped, no reason, `timeRegManualEntry = 0`; corrected = reason required in
`timeRegComment`, manual entry; first_day = no reason, manual entry, only before any
registration) and the time **rounded** with
the employee's "Work – start"/"Work – finish" schedule of that weekday and its
`tblRoundingRule` ("Start – rounded", not a manual entry); no schedule or rule = whole-minute
time. UTC in the database, rounding in the workplace time zone (`JITAN_TIMEZONE`, default
Europe/Brussels, DST via the IANA database). Audited `time.registered` with `timeRegID` and
`timeRegTypeID`. Idempotent: the same user, type and moment again returns the stored pair
(200) under a user-row lock. A time more than 2 minutes in the future is refused; two
schedules of one kind on one day, two rules on one schedule or an unknown interval is a
configuration error, never a guess. Client: `TimeRegistrationsApi.register`.

Open, for the next slices:
- Only **manual** is accepted: QR comes with the terminals (GAP-09), geofence with phase 4,
  through the same request.
- Every start and finish is rounded; rounding only the day's first start and last finish
  (D22) matters once activities can be switched (IT's projects update).
- **TR-01's read side predates D9**: it reads and returns timestamps as wall clock without a
  zone. It must switch to UTC (and `from`/`to` as moments) with the Time records slice.
- **Figma (employee app):** the manual-registration Today frames were added on 2026-10-22
  (page 01 — Employee App), following D30: `1444:3` not started (personal greeting "Good
  morning, Disan." by time of day: morning before 12:00, afternoon until 18:00, evening after,
  first name from `/me`, no name = "Good morning."; tap **Start work**, link to correct), `1436:128` working (tap **Finish work**, link "Finished earlier?"), `1436:2` /
  `1436:43` / `1436:84` correct start (reason empty / filled / couldn't save), `1436:172`
  correct finish, `1436:213` day complete (no locations/projects card). The first day is
  Figma's `22:2` (no reason); the start-time picker (`376:2`…) is reused. Built in TR-05.

## TR-01: Read-only time-registration foundation
Status: `DONE` (2026-10-08) · the time engine itself waits for GAP-01, GAP-02, CLARIFY-02

The raw `tblTimeReg` stream, read-only, for the HR/Admin Time Records screen and the
employee's history (staged: their screens come later).

- `GET /companies/{id}/employees/{userId}/time-registrations` (permission
  `viewTimeRegistrations` in that company; the employee must belong to it, since
  `tblTimeReg` has no company) and `GET /me/time-registrations` (own data).
- Only `timeRegActive = 1 AND timeRegMFD = 0`; required `from` (inclusive) / `to`
  (exclusive) as wall-clock values **without** timezone (GAP-02: refused with an offset,
  never converted); oldest first by timestamp then id; `limit` 1–500 (default 100) and an
  opaque keyset `cursor`, stable across equal timestamps.
- Returned as stored: wall-clock timestamp, `tblTimeRegType` id and name with no meaning
  attached (CLARIFY-02), address name, `timeRegManualEntry` (`null` stays unknown),
  comment, `timeRegWhenModified`.
- Shared models `TimeRegistration` / `TimeRegistrationPage` (jitan_models), client
  `TimeRegistrationsApi` (jitan_api_client); unit, client and MySQL integration tests.

Not built, on purpose: rounding, work sessions (no derived session is presented as a
record), and any writing or correcting of registrations.

## Employee onboarding

| Task | Scope | Status |
|---|---|---|
| ONB-01 | Server: `POST /onboarding/start` resolves a scanned `userQRcode` (**superseded by QR-TEMP:** it now resolves a temporary onboarding QR; `userQRcode` never onboards); `POST /onboarding/complete` sets the mandatory password (Argon2id since ONB-05), which completes onboarding; **re-onboarding guard** (`userPassword IS NOT NULL` → 409), row-locked and race-safe; audited; `OnboardingApi` client ready for ONB-02 | `DONE` |
| ONB-04 | Rate limiting on the public onboarding **and sign-in** endpoints. Sign-in is the important one: an employee code is not secret, so only Argon2id's cost slows password guessing today. Needs a decision on lockout vs. throttling (no ERD field for failed attempts) | `TODO` |
| ONB-05 | Argon2id password hashing (off the event loop, PHC format, benchmark tool `tool/bench_argon2.dart`); onboarding completion stores the password and language in one transaction and returns a session token for the device (no second sign-in); bearer-token middleware (active + password-fingerprint check on every request); `GET /me`; `ApiTransport.accessToken`, `MeApi` | `DONE` |
| ONB-06 | Persisted trusted devices and per-device revocation: blocked on **GAP-05** (no device/session table). Until then the device id lives only in the stateless token | `BLOCKED` |
| AUTH-01 | Mobile sign-in and recovery (Figma Auth / 01–07): `POST /auth/sign-in`, generic failures; Forgot password → Recover with QR (only after HR/Admin reset, then Set new password → Home); Profile → Password & web login → Change password (`POST /me/password`); Sign out; HR/Admin "Reset account access" in Employee details (`reset-access`, audited); returning devices open sign-in; 06B Recovery refused; Change password with current password; onboarding 06B Language after permissions | `DONE` |
| AUTH-03 | Employee Web / 07B Change password: **designed and backend-ready** (`POST /me/password`, current password verified, tested). Implementation deferred to the Employee Web roadmap task, built as one coherent app from the approved Figma (Login, QR login when GAP-05 allows, Home, Period, My QR, Profile, Password & web login, Change password, Notifications, Registration method, Privacy, Sign out). No partial Employee Web app before then | `DEFERRED` |
| AUTH-02 | HR/Admin and Employee Web sign-in screens (Figma "Employee Web / 01 Login") on the same endpoint; then remove the development identity from production paths | `TODO` |
| ONB-02 | Employee app `apps/employee_mobile` (Android first): welcome → scan → confirm → registration method → permissions → language (06B) → set password → ready → home, signed in by onboarding (token in secure storage, device id per install); all Figma error states incl. session recovery. Widget- and unit-tested against a simulated API, and run end to end on the Android emulator (ONB-07) | `DONE` |
| ONB-07 | End-to-end on the Android emulator against a **local disposable MySQL** with the ERD (`dev/local-db`): all server integration tests (none skipped), `e2e_api_check.py` (44 HTTP + database checks) and `integration_test/onb07_e2e_test.dart` (real app on the emulator: onboarding → Home, sign-in, inactive/MFD refusal, HR reset, QR recovery, repeated recovery refused) pass. Found and fixed: failed transactions leaked pool connections. **Remaining:** rerun against IT's database when available; scan a real QR with the camera (automation injects the value); iOS Podfile permission macros and first iOS build | `DONE` (local DB) |
| ONB-03a | HR side: Activated / Not activated in the list's Onboarding column, the details Account field and the Onboarding card; activated employees' QR shown as the personal Terminal QR | `DONE` |
| ONB-03b | HR side: live "Employee activated" confirmation while the QR modal is open (Figma `153:532`); needs polling or push | `TODO` |
