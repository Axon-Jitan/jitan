# Product Clarifications

Product behaviour that is not yet defined. Per [ENGINEERING_RULES.md](ENGINEERING_RULES.md)
§0, each item stops **only** the behaviour it describes. All other work continues.

Database-structure questions live in [database/ERD_GAPS.md](database/ERD_GAPS.md).

Status values: `OPEN` · `RESOLVED (date, decision)` · `WITHDRAWN (reason)`

---

## PRODUCT-CLARIFY-OFFLINE: Offline registration semantics
Status: `OPEN`

**Affects:** final offline-capable registration in Employee Mobile (§41) and Jitan
Terminal (§26–§27).

**Does not block:** backend, Employee Web, HR/Admin Web, foundation work, or online-only
mobile/terminal flows.

To define before offline registration is implemented:

- what can be queued (geofence arrival/departure? terminal QR scans? manual corrections?)
- what cannot be queued (e.g. anything needing a server decision first)
- which timestamp is authoritative: device clock at the event, or server receipt (and how
  device clock drift is handled)
- retry behaviour (backoff, maximum age of a queued event)
- duplicate prevention (same scan sent twice, same geofence transition from two sources)
- conflict handling (queued event contradicts what the server already has, e.g. an HR
  correction made while the device was offline)
- UI pending state (how the employee or terminal user sees "recorded, not yet confirmed")
- server reconciliation (what the server does with a late event that changes an already
  calculated day)

Related: [ENGINEERING_RULES.md](ENGINEERING_RULES.md) §21 (no fake success) and §26
(offline behaviour must be explicit).

**Decided for what the phone detects (product owner, 2026-12-22, geofencing review):** an
arrival and a trip are kept on the phone until the server answers, each under its own key: no
connection, a server failure or an expired session keeps them; only a refusal drops them. Each
carries the moment it happened, and a retry adds nothing on the server (the same moment, or a
day already running). The server refuses a detected time older than 24 hours
(`RegisterTimeRequest.detectedMaxAge`). Taps (Start work, Finish work) and terminal scans are
still not queued: the rest of this clarification stays open.

---

## PRODUCT-CLARIFY-IOS-ARRIVAL: Arrivals on an iPhone
Status: `OPEN`, decide before the iOS app (geofencing review, 2026-12-22)

**Affects:** automatic registration on iOS. **Does not block:** Android, which works today.

An iPhone reports only entering and leaving a place, never "stayed" (Android's dwell), and
wakes a closed app for about 10 seconds, so the phone can't wait the 5 minutes of D33 itself.
With today's code an arrival on an iPhone is sent only when the app is opened or when the
employee leaves, often hours late: Home and HR's dashboard show them as not started until then.
An iPhone also watches at most 20 places and needs "Always" and Precise Location.

Options:

- **(a) Recommended: the server waits.** On entering, the phone tells the server at once; the
  server registers the start, at the moment of entering, unless the phone reports leaving
  within 5 minutes. Works the same on Android. Needs somewhere to keep the arrivals waiting:
  memory (lost on a restart) or a proposed table for IT.
- **(b) Apple's visits.** iOS reports a stay with its arrival time, but 5 to 15 minutes late
  and less precisely.
- **(c) Start on entering.** Driving past would store starts that can never be removed (actual
  time is never deleted). Not advised.

---

## PRODUCT-CLARIFY-TWO-SCHEDULES: Two schedules for one group
Status: `OPEN` · after V1 (product owner, 2026-10-22: "first do what is possible since it
is the first version")

**Affects:** Create group, the group page, Schedules, rounding of registrations.

**V1 (built):** a group has **one** schedule: working days with their hours (which may
differ per day), one break length and one set of attendance rules. "Add schedule" on a
group that already has one edits it. Teams with other hours (e.g. early and late shift)
are separate groups; an employee in several groups chooses where their hours come from.

**Wanted later:** two schedules for one group. Rounding needs exactly one start and one
finish per employee per day, so the product must say **which schedule applies**:

- **Each employee has one** (HR assigns schedule A or B): possible within the ERD (the
  employee's `tblUserSchedule` rows), but a per-employee choice inside a group.
- **By period of the year** (summer / winter): needs dates on a schedule; the ERD has
  none, so an ERD gap for IT.
- **Alternating weeks** (rotation): needs a rotation; not in the ERD, an ERD gap for IT.
- **The employee chooses each day** when starting work.

---

## PRODUCT-CLARIFY-COMPANY-LIST: What the company list columns count
Status: `OPEN` · implemented with the interpretation below, easy to change

**Affects:** HR/Admin Companies list (Figma `153:35` / `153:804`), columns "Employees" and
"Last updated".

Current interpretation (in `CompanyRepository.listCompanies`):

- **Employees** = users with a `tblUserCompany` membership in the company and
  `userMFD = 0`. This **includes inactive users** and **includes HR/Admin users** who are
  members. Should it count only active users? Only users whose credential group is
  "Employee"?
- **Last updated** = the latest `tblEventLog.eventLogTimestamp` whose `companyID` is the
  company, or "—" when there is none. Should every event referencing the company count
  (e.g. an employee being added), or only changes to the company record itself? The
  displayed day also depends on the timezone of `eventLogTimestamp` (ERD GAP-02).

---

## PRODUCT-CLARIFY-EMPLOYEES-LIST: Company context and the Type/Policy columns
Status: `RESOLVED (2026-10-07)` except the final switcher design and Policy (below)

Decisions:

1. **Company context.** HR/Admin always works inside a **currently selected company**.
   The Employees screen shows that company's employees only
   (`tblUser → tblUserCompany → tblCompany`), never all companies mixed. Until the final
   company switcher is designed, a **development-only** selector sets the current company.
   No company is hardcoded. *Still open:* the design of the production company switcher
   (Figma has none yet).
2. **Type** = the user's groups (`tblUser → tblUserGroup → tblGroup`), e.g. Blue collar /
   White collar. One group: show it. Several: show all their names, comma-separated, with
   no invented priority. Confirm real usage against production `tblGroup` rows at
   DB-VERIFY-01.
3. **Policy** → split out as PRODUCT-CLARIFY-EMPLOYEE-POLICY.

Still blocked on this page: **Location** (ERD GAP-11), shown as "—". **Onboarding** is no
longer blocked (GAP-04 resolved): it shows Activated / Not activated (ONB-03a).

---

## PRODUCT-CLARIFY-EMPLOYEE-POLICY: Meaning of the Employees "Policy" column
Status: `OPEN` · does **not** block the Employees flow

There is no `tblPolicy`, and none will be created. What the product called "policy" is
spread across `tblGroup`, `tblScheduleType`, `tblSchedule`, `tblUserSchedule`,
`tblRoundingRule`, `tblScheduleRoundingRule`, `tblGeofence` and `tblTimeRegType`. Which
of these the Figma column (values "Office" / "Field") should summarise is undefined.

Until it is defined, the column is **omitted** from the Employees list. No fake or
derived policy value is shown or persisted.

---

## PRODUCT-CLARIFY-PASSWORD-POLICY: Password rules
Status: `OPEN` · development defaults in place, does not block

Defined once in `server/jitan_api/lib/src/auth/password_policy.dart`: at least **8
characters** (12+ recommended to the employee), not only spaces, at most **256
characters** (only a guard against abuse; Argon2id has no 72-byte limit). Letters,
numbers, symbols and any Unicode are allowed; no composition rules. Passwords are used
exactly as typed (never trimmed). Open: a breached-password check, and whether HR/Admin
accounts need stricter rules.

---

## PRODUCT-CLARIFY-SESSION-LIFETIME: How long a device stays signed in
Status: `OPEN` · development default in place, does not block

A session from onboarding (or later sign-in) lasts **30 days** by default
(`JITAN_SESSION_LIFETIME_DAYS`). There is no refresh yet: when it expires the employee
signs in again with code + password. Open: the lifetime for mobile, Terminal and
Employee Web; whether activity extends it; whether HR/Admin need shorter sessions.
Revoking a single device needs storage (GAP-05).

---

## PRODUCT-CLARIFY-TRANSLATION-MAINTENANCE: Who maintains translations
Status: `OPEN` · operational, does not block development

Who enters and maintains non-English rows in `tblTranslation` in production, and how (an
admin screen, IT scripts, an export/import for translators)? English is built into the
apps and maintained in code (`builtInEnglish`).

---

## DESIGN-CLARIFY-ONBOARDING: Gaps between Figma and the agreed onboarding flow
Status: `OPEN` · development choices in place, does not block

The Employee app follows Figma `01 — Employee App` (flow: scan → confirm → registration
method → permissions → 06B Language → 07 Set password → Ready) except where Figma
conflicts with decisions already taken:

1. **"03 Employee identifier" is skipped.** The temporary onboarding QR already identifies
   the employee, so the code screen isn't needed.
2. **Join copy** follows the updated Figma (`4:10`): "Scan your setup QR", a temporary
   onboarding QR from HR/Admin, "Scan onboarding QR".
3. **"Set this later" removed** from "07 Set password": the password is mandatory (ONB-01).
4. **Job title on "04 Account found" omitted.** The ERD has no job title.
5. **Ready summary** says "Allow location in Settings to use automatic registration"
   (warning colour) instead of "Required permissions configured" when automatic
   registration was chosen but location was refused. A refusal never blocks onboarding.
6. **Home** is a placeholder ("Hello, {name}") until the Today screens are built.
7. **Password hint** on 07 Set password and Auth / 07 reads "At least 8 characters (12+
   recommended)" where Figma shows "At least 8 characters": the password policy recommends
   12+ to the employee (PRODUCT-CLARIFY-PASSWORD-POLICY), and these screens have no
   "Password rules" note to say it (Change password does). Please confirm or adjust.

Resolved by Figma: 06B Language (languages from `tblLanguage`, own name + name in the UI
language from `language.name.<code>` translations, so new languages need only data),
"Already activated? Sign in" (Welcome), Onboarding Error / 02 "Contact HR/Admin" as an
instruction.

---

## DESIGN-CLARIFY-AUTH: Sign-in and recovery: open questions
Status: `OPEN` · small, does not block

Built from the approved Figma frames: Auth / 01–07 and 06B, Profile / Password & web login
/ Change password / Sign out, Admin / Employees — Employee details, Reset account access
modal and its disabled state. Resolved and removed from this list: Auth / 01 layout,
recovery refused, disabled reset, mobile Change password, Welcome "Sign in" and Sign in
"Set up with my QR" links, language selection.

Still open:

1. **"Password & web login" copy** (mobile `137:20`) says "use your email or employee
   login" and "Jitan will send a reset link to your verified contact method". Jitan has no
   email, and V1 recovery is HR/Admin-assisted, so the app shows: "Use your employee code
   with this password to sign in to Jitan on a new device" and "If you're signed out
   everywhere, contact HR/Admin to reset your Jitan access". Please update the frame.
2. **Wrong current password** on Change password has no frame: the app shows an inline
   field error "The current password is incorrect." (same style as the other field errors).
3. **Welcome link position**: Figma places "Already activated? Sign in" (top 786) inside
   the "Get started" button area (756–812); the app puts it directly below the button.
4. **Profile / Employee** shows only what exists (identity, code, Password & web login, Sign
   out); the other rows and the bottom navigation come with their features. Home opens
   Profile from a profile icon until the navigation bar exists.

## DESIGN-CLARIFY-PROFILE-LANGUAGE: Employee changes their language after onboarding
Status: `RESOLVED` (2026-11-13): Profile has a Language row and page (Figma `1611:2`,
`1612:244`), approved by the product owner and built: a tap saves it, the check moves once
the server confirmed.

Employees may change their preferred language whenever they want (decision 2026-10-08).
The server endpoint (`PUT /me/language`, audited) and the client
(`LanguagesApi.setCurrentUserLanguage`) are built. Figma has a language choice only in
onboarding (06B, `199:47`); the Employee App Profile (`62:2`) has no Language row. Please
add one (e.g. reusing the 06B list) so the app can expose it.

## DESIGN-CLARIFY-TEMPORARY-QR: Gaps after the temporary-QR decision (2026-10-08)
Status: `OPEN` · small, does not block

Implemented from Figma: Temporary onboarding QR (`153:1214`), Temporary password recovery
QR (`207:111`), Temporary QR expired (`207:215`, shown when the countdown ends), the reset
next-step line (`207:225`), Onboarding / 02B Scan temporary QR (`211:2`, with the
verification progress in the camera frame), 03B QR verified and connected (`212:2`),
Onboarding Error / 01 Invalid QR ("This isn't a valid Jitan temporary QR."), Auth / 06,
06B, 06C, 07. Onboarding was redrawn in the phone style on 2026-11-13 (Figma `1591:356`):
03B is no longer a screen of its own; "Is this you?" says "Setup QR verified" instead
(product owner, 2026-11-13).

Still open:

1. **Reset account access** (`196:136`, `207:97`): the subtitle and the third bullet still
   say "scan their existing QR" / "allow account recovery with the existing QR". Per the
   decision that recovery never uses the permanent QR, the app says "The employee will need
   a temporary recovery QR to set a new password." and "allow recovery with a temporary
   recovery QR" (the frame's own red line already says so). Please update the two texts.
2. **Onboarding with an expired/used QR or a recovery QR** has no own frame; the app uses
   the Onboarding Error layout (as "01 Invalid QR") with copy taken from Auth / 06C.
3. **Which QR for an employee who has not set a password**: see PRODUCT recovery rules in
   ERD_GAPS (CLARIFY-13): Employee details offers the onboarding QR only to employees who
   never activated; after Reset account access only the recovery QR is offered.
4. **Auth / 06B Recovery refused** (`199:4`) still has the older subtitle and camera text
   ("Ask HR/Admin to reset your Jitan access, then scan the QR they show you", "Scan the QR
   shown by HR/Admin"), while 06 and 06C were updated to the temporary recovery QR. The app
   keeps the 06 texts on 06B, so the recovery screen doesn't change wording when a QR is
   refused; 06B's own red line and "Account reset required" note are as in Figma. Please
   update the frame (found in the emulator visual review, 2026-10-08).

## PRODUCT-CLARIFY-LAST-COMPANY: Removing an employee's last company
Status: `SETTLED BY DESIGN` (2026-10-08)

The company HR/Admin is working in ("Current company" in Figma `207:292`) cannot be
removed in its own context, so an assigned employee keeps at least one company.
New employees may be saved before their first company is assigned (decision below).
Removing someone from Jitan
altogether is not part of assignment management (that would be disabling the employee).

## PRODUCT-CLARIFY-EMPLOYEE-COMPANY-LATER: Save before assigning a company
Status: `CONFIRMED` (product owner, 2026-11-27)

HR may save an employee with no company and link one later. The employee form also
offers "Create it here" without discarding the employee draft, then selects the newly
created company. The warning "Choose at least one company" applies to the later link
dialog; it does not block employee creation.

An unassigned employee is a normal `tblUser` without an active `tblUserCompany` link;
no schema change is needed. Such employees appear under All companies with global
employee-view permission. Global employee-create permission is required to save them.
Opening their row offers the first-company link, requiring global assignment permission
and permission in the destination company. Creation and linking are audited transactions.
Groups retain the existing schedule synchronization rules. Account setup becomes
available after linking a company through the usual employee details flow.

Deploy the updated API and HR web build together: the web uses `POST /employees` and
`POST /companies/{companyId}/employees/{userId}/link` for this flow.

## PRODUCT-CLARIFY-BROWSER-SETUP: Administration without mobile onboarding
Status: `CONFIRMED` (product owner, 2026-11-27)

External administrators need browser access without installing the employee app,
scanning a QR, choosing a registration method, or recording time. Account activation
and access assignment are separate. The existing temporary onboarding credential can
be copied as a browser setup link; the person confirms their identity and chooses
their own password. Recovery links use the existing separate recovery flow after HR
resets access. Both retain the original expiry, replacement and single-use rules.

The link stores its credential in the URL fragment, not the server request path/query.
It is a credential to share directly with the intended person. Completion does not
replace the HR user's browser session. The recipient signs in with code and password.
HR still assigns an access group under Companies, groups and access / Access; setup
never grants privileges, schedules, time-registration records or a mobile device.
V1 access remains the existing module-based model (HR/Admin rights across companies).
No new database tables, account-type flags or permission bypasses are introduced.

## PRODUCT-CLARIFY-VISITOR-PHOTO: A visitor's face photo
Status: `RESOLVED` (product owner, 2026-12-17): **a visitor's photo is kept one week.** The
roadmap (§29) lists a face photo, and the tablet's drawing has a photo step (Figma `1757:63`).
Built as drawn: step 3 of 3, "A photo for reception", which the visitor may skip. The photo
(a JPEG of at most 300 KB) is stored in the proposed `tblVisit.visitPhoto`, shown only to HR
in the visit's side panel (`GET /visitors/{id}/photo`, `no-store`), and never after one week
from arrival (`VisitRules.photoKeptFor`): the server clears it at start and every hour, and
reads leave an older one out meanwhile. The visit itself stays. The tablet keeps the photo
only until it is sent. Clearing a photo is not audited: no person does it, and the check-in
already is. **Removing it earlier** (product owner, 2026-12-17): a visitor who asks has it
removed by HR, with Remove photo in the visit's side panel (Figma `1760:2`, `1760:103`);
`DELETE /visitors/{id}/photo`, audited as `visitor.photo_removed` under HR's name. The visit
stays.

Also open for visitors: how long visits themselves are kept (HR sees everyone still inside and
the visits of any period they choose, up to a year at a time; nothing is removed).

## PRODUCT-CLARIFY-VAN-TRIP: A van trip with several people counted once
Status: `PARKED` (product owner, 2026-11-11): not in this version. IT: "we only need distance
and time between locations" (D46), so every person's trip counts. Revisit only if the
kilometres are later used per van (invoicing or vehicle costs).

D24 says the project report counts "each van trip once", and the approved Figma footer
(`1515:2`) says "A van trip with several people on board counts once." Jitan can't tell
yet that several people travelled in the same van: each employee's trip is their own
"Activity – Transport" row, and a switch at a vehicle terminal stores the same row for each
person, with nothing linking them to the van (`tblEventLog.deviceID` is set only on scans).
Guessing it from "same route, same time" would invent a rule (§35).

Until this is decided, the project report counts every person's trip and its kilometres,
and its footer leaves the van sentence out. Question for the product owner: should a van
trip count once, and how does Jitan know who was in the van (for example: only trips
switched at the same vehicle terminal within a few minutes)?

## PRODUCT-CLARIFY-OVERTIME: What counts as overtime
Status: `OPEN` (2026-12-17)

The V10.2 Dashboard proposal had a Worked / Planned / Overtime switch on By group
(Figma `1787:459`). Jitan has no overtime rule: registered time beyond the day's plan,
beyond the week's, only above a threshold, only when approved, or something else. The
ERD has no overtime type or setting, and the hours report already leaves overtime out.
Guessing would invent a business rule (§35).

Until this is decided, By group shows hours registered of planned and the switch is left
out (product owner, 2026-12-17); Over and under plan shows each person's difference
against plan, which is not overtime. Question for the product owner: what makes an hour
overtime, per day or per week, and does it need HR's approval?

## PRODUCT-CLARIFY-CUSTOM-ROUNDING: Direction plus editable minutes
Status: `CONFIRMED` (product owner, 2026-11-27)

Replace the proposed rounding combinations with separate No rounding / Up / Down
and minutes controls, independently for start and finish. Intervals longer than an
hour are explicitly allowed. Implementation bounds: 1?1440 whole minutes (one day).
Blank, zero and out-of-range intervals cannot advance or save. No rounding stores
no rule. The existing midnight-based grid, actual-time preservation, schedule
synchronization and audited transactions remain in effect. No schema change.
The schedule-options endpoint now advertises all supported minute values; deploy
the updated API with the HR web build so the form and calculation agree.


### Create group always reaches review (2026-11-27)

The Group step always continues to Hours, regardless of whether selected employees
keep their existing hours. Entered hours continue to Rules and Review; the explicit
Set hours later action goes to Review without hours. Creation happens only on
Review. This supersedes the previous shortcut that created the group on step one.
Existing employee schedule-source choices are preserved. GAP-15 still applies on
the fixed production schema: storing new group hours needs an employee belonging
to no other group; independent group schedule storage remains development-only.
Employee picker ink is painted on its own clipped Material surface, and nested
scroll views use independent scroll positions to avoid hover artifacts outside the list.


### Typed time picker with suggestions (2026-11-27)

Group and schedule hours accept compact time entry (830 becomes 08:30), with
15-minute dropdown suggestions. Suggestions do not restrict manually entered
minutes. Start/Finish labels remain visible, keyboard Enter commits the value,
and Escape dismisses the menu. Invalid text is retained for correction. Valid
same-day ranges show elapsed hours and minutes before breaks; existing backend
validation, schedule assignment, rounding and break rules are unchanged.
