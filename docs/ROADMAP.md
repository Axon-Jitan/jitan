# Jitan — Development Roadmap

> Status: source-of-truth roadmap. No calendar dates — ordered by dependency. **Current
> phase and build order: [section 44](#44-development-phases-build-order).**
> Platform priority: **Android first**, iOS after Android is stable.

## Product Description

**Jitan** is a workforce time-registration platform for white-collar and blue-collar employees.

Tagline: **Time tracking without the tracking.**

Core principle:

> **If Jitan already knows, don't ask the worker.**

Jitan is designed to reduce the amount of manual time registration employees need to perform.

Employees can register work through:

- automatic geofencing
- QR scanning at a Jitan Terminal
- manual time entry or correction

Jitan supports:

- office workers
- field workers
- employees moving between companies or worksites
- workers using company vans
- employees staying at hotels during projects
- shared terminals at offices/workshops/vans
- visitors
- HR/Admin workforce management

### User-facing applications

1. **Employee Android app** — first mobile priority
2. **Employee iOS app** — after Android is stable
3. **Employee Web app**
4. **HR/Admin Web app**
5. **Jitan Terminal** — shared tablet/kiosk

Backend is a separate **Dart backend/API**; **Flutter** is used for the client applications.
Database is **MySQL**, already provided externally.

---

## 1. Technical Architecture

```text
Android / iOS Employee App
Employee Web
HR/Admin Web
Jitan Terminal
        ↓
      HTTPS
        ↓
    Jitan Dart API
        ↓
       MySQL
```

Flutter clients must **never connect directly to MySQL**.

The backend controls:

- authentication
- employee/company access
- QR token generation
- time-registration logic
- geofence processing
- rounding
- work-session calculations
- policies
- exceptions
- audit logging
- reports
- visitor handling

---

## 2. Repository / Project Structure

```text
jitan/
│
├── apps/
│   ├── employee_mobile/
│   ├── employee_web/
│   ├── admin_web/
│   └── terminal/
│
├── packages/
│   ├── jitan_ui/
│   ├── jitan_models/
│   ├── jitan_api_client/
│   └── jitan_core/
│
└── server/
    └── jitan_api/
```

### `apps/employee_mobile`

Flutter mobile application. First target **Android**, then **iOS**. Both share as much Flutter code as possible.

### `apps/employee_web`

Flutter Web application for employees.

### `apps/admin_web`

Single HR/Admin Flutter Web application. HR and Admin use the **same screens for V1**; permissions can differ later.

### `apps/terminal`

Flutter tablet application for:

- employee QR scans
- visitor registration
- visitor check-out

### `packages/jitan_ui`

Shared UI components: buttons, text fields, cards, modals, colors, typography, tables, loaders, dialogs.

### `packages/jitan_models`

Shared models:

```text
User
Company
Address
Geofence
TimeRegistration
Schedule
RoundingRule
Policy
Terminal
Visitor
Event
```

### `packages/jitan_api_client`

Shared API client used by all Flutter applications.

### `packages/jitan_core`

Shared non-authoritative client-side helpers. Final payroll/time calculation is always done by the backend.

---

## 3. Development Phase — Foundation

Get the entire system architecture running before building advanced features.

### Backend foundation

Build the Dart API application with:

- environment configuration
- MySQL connection pool
- JSON serialization
- request validation
- error handling
- logging
- authentication middleware
- authorization middleware
- health endpoints

```text
GET /health
GET /health/database
```

The database health endpoint verifies:

```text
Dart API → MySQL → SELECT 1
```

Then verify a real Jitan query such as:

```text
GET /companies
```

---

## 4. Authentication

### Employee Web login

Primary login:

```text
Employee code
+
Password
```

Example:

```text
SBW
********
```

No employee email is required.

### QR Web login

Alternative login inspired by WhatsApp/GitHub:

```text
Web browser
→ Sign in with Jitan app
→ temporary QR appears
→ employee scans it with authenticated mobile app
→ mobile asks employee to approve browser
→ browser signs in
```

The QR represents the **browser session**, not the employee.

### Password management

Employees can:

- set password during onboarding
- change password
- reset forgotten password

HR/Admin must never see employee passwords. Passwords are securely hashed on the backend.

---

## 5. Companies

HR/Admin can:

- see all companies
- add company
- edit company
- disable company
- soft-delete company

Company fields:

- company name
- country
- timezone

No company code is required.

---

## 6. Primary Workplace + Geofencing

The primary workplace is configured during company creation.

Fields:

- workplace name
- address
- coordinates
- geofence radius

Example:

```text
Almeco office
Mouscron, Belgium
50 m
```

Geofence radius is configurable. UI range approximately:

```text
25 m → 200 m
```

with:

```text
50–100 m recommended
```

Additional workplaces can later be added under **Locations**.

---

## 7. Employee Management

Employees belong to a company.

```text
Disan Ssebowa → Almeco
```

PCA employees must not appear when HR is managing Almeco.

Employee fields:

- first name
- last name
- employee code
- employee type
- location
- work policy
- phone (optional)
- active status

---

## 8. Employee Creation

### Manual

Popup: `Add Employee` with fields.

### Bulk import

Excel / CSV:

```text
Upload → preview → validate → correct errors → import
```

Validation examples:

- duplicate employee code
- missing first name
- unknown policy
- invalid data

---

## 9. Employee Onboarding QR

HR/Admin generates the onboarding QR. The employee **does not generate it**.

```text
HR creates employee
→ HR generates onboarding QR
→ employee opens Jitan
→ scans QR
→ Jitan identifies employee/company
→ onboarding begins
```

The QR is:

- employee-specific
- temporary
- one-time use
- invalidated after activation

---

## 10. Employee Mobile App — Android First

First mobile platform: **Android**. Once Android is stable, produce **iOS** from the same Flutter codebase.

Platform-specific work remains for:

- background location
- permissions
- geofencing
- notifications
- secure storage
- app lifecycle handling

**On an employee's own tablet** (product owner, 2026-12-22; Figma section `1919:81`): the same
app, not the Terminal. A tablet is a screen whose shortest side is at least 600; `TabletFrame`
lays out every page. In landscape the tab bar becomes a rail on the left (`EmployeeNavRail`), Home
shows today's timeline and This week beside it (`HomeDayPane`, from the day already loaded), and
Period shows the month with the chosen day's details on the right. Upright, pages sit in a centred
column with the tab bar under it. Sign in, setup, My QR and Profile are centred. No new API.

---

## 11. Mobile Onboarding

```text
Welcome
→ scan employee onboarding QR
→ confirm account
→ choose language
→ choose registration method
→ location permission if needed
→ notifications
→ set password
→ ready
```

---

## 12. Language Support

Jitan may eventually support 50+ languages. Schema already has:

```text
tblLanguage
tblTranslation
tblUserLanguage
```

The mobile app should:

- load selected language
- remember user preference
- support fallback language

---

## 13. Registration Methods

- **Automatic** — geofence-based
- **QR** — employee shows personal QR to a Jitan Terminal
- **Manual** — employee enters or corrects times manually

Admin/HR controls which methods are available; the employee chooses among available methods.

---

## 14. Automatic Geofencing

One of the most important parts of Jitan.

**Geofencing review (2026-12-22).** Closed in the phone and the server: arrivals are kept until
the server answers, like trips; no arrival time is guessed; overlapping places keep their own
moments; "What happened?" comes only for a day known to be running, and a leaving not answered
the day before is still asked about ("yesterday at 17:00") while that day is open, up to 24
hours; signing out stops watching; losing the location permission stops watching; the phone
watches the nearest places it can and reloads them every few hours, also in the background; a
second Start or Finish sent as it happened adds nothing on the server. Open: arrivals on an
iPhone (PRODUCT-CLARIFY-IOS-ARRIVAL).

**A faked location (product owner, 2026-12-22).** When the phone enters a place it asks whether
its location came from an app that fakes it (Android's mock locations; iPhones from iOS 15 tell
too, older ones never). The answer is kept with the moment of entering and sent with the
arrival (`RegisterTimeRequest.locationFaked`). Nothing is refused: the server stores the start
as usual and adds the audit event `time.location_may_be_faked` on the same registration (a
fixed audit name Jitan completes itself, D48; no schema change). HR's day panel shows "Location
may be faked" in amber under the Start or Finish and in what happened (Figma `1922:2`); HR
decides, with Correct time if needed. Until the audit name exists in `tblEventType` (the first
HR visit after a start adds it) such an event has no type and shows nothing.

```text
Employee enters geofence
→ dwell/accuracy validation
→ Jitan detects arrival
→ work session starts
```

On leaving:

```text
leave geofence
→ do NOT immediately finish work
→ mark temporary away
→ start threshold timer
```

If the employee returns:

```text
return before threshold → continue same work session
```

If the employee enters another recognized work location:

```text
leave Almeco → enter PCA → work session continues
```

If no recognized destination appears and the threshold expires, ask the employee:

```text
Finished work?
Break/personal?
Travelling for work?
Other?
```

---

## 15. Work Session Engine

Jitan must distinguish between a `location session` and a `work session`.
Moving between workplaces must not automatically end the workday.

Backend maintains:

```text
TimeEvent
WorkSession
```

Each event contains:

```text
employee
event type
source
actual timestamp
registered timestamp
location
comment
```

---

## 16. Actual vs Registered Time

Fundamental rule.

```text
Actual arrival:       08:03
Registered start:     08:00

Actual departure:     16:22
Registered finish:    16:30
```

Never overwrite the actual detected time. Keep both.

---

## 17. Rounding Rules

Backend applies schedule-based rounding. Schema contains:

```text
tblRoundingRule
tblScheduleRoundingRule
```

Rules include:

- rounding value in minutes
- round up/down behavior
- schedule relationship

Example:

```text
scheduled start = 08:00
rounding window = ±15 min
```

Arrival `08:03` becomes `08:00` registered, while `08:03` remains in the audit trail.

---

## 18. Schedules

Schema supports:

```text
tblSchedule
tblScheduleType
tblDays
tblUserSchedule
```

Schedules define planned start, planned end, margin, day, schedule type.

These feed planning, rounding, employee calendar and reports.

---

## 19. Policies

> **Decision 2026-10-12:** there is no separate policy concept. HR creates **schedules**
> (work start, work finish, break, with their rounding and tolerance) per employee group;
> see section 44, phase 2.

Policies combine:

- employee scope
- break duration
- short-exit threshold
- start rounding
- end rounding
- available registration methods

Examples: `Office`, `Field`, `QR-only`.

---

## 20. Employee Home

```text
You're working
Since 08:00
Almeco
Registered today: 4h 18m
```

States: working · temporarily away · needs confirmation · day complete

**Home as a clock (product owner, 2026-12-19; Figma `1836:2`).** Every state of the day
shows the same clock, 280 across: the hands at the time now, the planned day on the rim of
a 12-hour face, open where the break is. What the day came to is the line under it
("4h 18m of 8h 00m · + 42m travel"). Nothing is in a box except what is tapped: the
project is a plain row with "Switch", "Today" is the client and internal split with "See
the whole day" (Period on today), and "This week" is the total with a ring per day. The
moments of the day are in Period, not on Home. The button and the tab bar stay where they
are; a screen that holds more scrolls under them. One spacing: 24 between blocks.

**Switch in one tap (product owner, 2026-12-19; Figma `1848:2`).** "What are you working
on?" shows the choices first, plain on the page: the recent projects (the one they are on
marked "Now"), Transport, and "Search all projects". One tap switches and goes back to
Home; there is no button and no "What are you doing there?" step. Jitan works out what a
project means for the time: a project of our own is internal work; a client project is on
site, or in-house while the phone is at one of our own workplaces (the phone knows that
only on Automatic; otherwise on site, as at the Terminal). The tapped row says "Saving…"
and the others step back; a switch that wasn't saved leaves a red note at the bottom.
Only "Search all projects" has a chevron, because only it opens another page; there the
typed letters are bold in the matches and a tap on one switches.

**The whole day (product owner, 2026-12-19; Figma `1854:2`).** Period's day and a day's
details speak Home's language: the total stands on the page, not in a box; under it the
same split bar as on Home when the day was mixed; then the timeline; 24 between blocks.
`GET /me/period` carries each day's split (`MyPeriodDay.breakdown`, the server's numbers,
the same calculation as Home's; none for a past day without a finish). A day with little
to show has a small moving clock in the room that is left, drawn by the app from Home's
clock face: with a time missing, the dark line grows from the start towards the planned
finish and an amber dot pulses where the missing time should be; with nothing registered,
an empty face with one quiet dot going round. It stands still when the phone asks for less
motion. A missing finish is added the same way as a forgotten start: the time page, a
reason, and it waits for HR.

**The week (product owner, 2026-12-19; Figma `1857:2`).** Period's week shows the total on
the page, the same ring per day as "This week" on Home instead of the bar chart, and the
days as plain rows with a thin line between them; a row opens its day, so it keeps its
chevron. 24 between blocks.

**Entering a time (product owner, 2026-12-19; Figma `1858:2`).** "When did you arrive?",
"When did you finish?" and a past day's missing time are one design: Home's clock under the
title, its hands at the time being typed and its rim the planned day; the time on the page
with a thin line under it (red when the time is still to come) instead of a white box; the
reason is the only field. A time sent to HR is shown until HR approves it, never as counted:
grey in the day's timeline with "Waiting for HR" in amber, the day as sent as a still grey
clock on top of the day's page, and amber in Home's "08:00 – 16:30". Red stays for errors.
Every day clock sits on top, under the day's line: the moving ones of a missing time and of
a day with nothing registered too.

**The month, and Period's switch (product owner, 2026-12-19; Figma `1869:2`).** Day, Week and
Month are plain words on the page: the chosen one dark with a short dark line under it, which
slides to the word that is tapped, and one thin line under the row; the grey pill is gone. The
month shows its total on the page with a thin line of how far the month is and "of 176h
planned" under it. The calendar has no box: a thin ring only on the days with time, so the
month fills as it goes; today is the one dark disc; a day that needs the employee has an amber
ring and number; what is still to come is only its number. The legend is gone: each day that
needs the employee is a row to tap under the month ("Wednesday 21 · Finish missing"), and
there is none when nothing needs them.

**My QR (product owner, 2026-12-19; Figma `1872:2`).** The QR sits on a white face from margin
to margin, as Home's clock sits on its white disc, with the name and employee code centred
under it; the two stand in the middle of the room between the title and the tab bar, so no
empty block is left under the code. The line under the title says what a scan does now: "to
start your day" before the day started, "to finish your day" while working, and the general
sentence otherwise. While it loads the face holds a grey square, and without a QR (none yet,
or not loaded) the three corner squares of a QR in light grey, so every state has one shape.

**Profile (product owner, 2026-12-19; Figma `1875:2`).** Profile and its pages Registration
method, Location access and Language show their lists as plain rows on the page, from margin
to margin with a thin line between them; the white boxes are gone (`PhoneListCard.plain`).
Profile has the employee's initials on a white disc above the name, the one white shape on the
page, and "Sign out" as a plain dark line under the rows. 8 under a title on every page with a
back button (the sign-in and setup pages too, 2 more than before), 24 between blocks. Change
password follows (Figma `1877:2`): its three passwords stand on a thin line that turns dark
where you type and red where something is wrong (`PasswordField.lined`); the setup, sign-in and
recovery pages keep the white field until they are redrawn. The Sign out sheet (Figma `1878:4`)
has its question and line at the margin and a dark button, not a red one: nothing is lost by
signing out. Sign in (Figma `1879:2`, 2026-12-21) puts the employee code and the password on the
same thin lines; its error pages are unchanged. The last setup step and "Set a new password" after a recovery scan
(Figma `1880:2`) follow, so no page in the phone app has a password in a white box any more.
Welcome, Join your workplace and You're ready (Figma `1881:20`, `1882:2`, 2026-12-21): the picture
fills the room from the words down to 24 above the button, or above Ready's summary, which is plain
rows on the page (`FillingIllustration`), so no page has an empty block; on a small phone it keeps
210 and the page scrolls. The three pictures are drawn tall (2 : 3, 1024 × 1536) for this room, the
same person in each; the tick on his phone on Ready is ink, as brand colours only.
"Is this you?" (Figma `1887:33`): the initials on a 120 white disc (`PhoneInitials`, shared with
Profile), the name and "company · code" under it, centred in the room, no box; "Setup QR verified"
in ink.
The registration method step (Figma `1889:35`): plain rows, each with a line icon in ink on a soft
round space (`PhoneRowIcon`: location, QR code, phone), the lines between them starting where the
words start. The permissions step (Figma `1891:30`) follows: location and a bell, the note 24 under
the rows. The language step (Figma `1892:39`) has the plain rows of Profile → Language, without icons.
The setup and recovery scans (Figma `1893:20`): one dark camera window, radius 24, filling the room
(`RoomFill`, at least 300 on a small phone), soft rounded corners around a 240 square in its middle and
the hint 20 under it; the line under the window 16 below it. 8 under every page title, the large ones too.

The error pages (Figma `1894:4`, `1894:48`, `1894:90`): only the back arrow at the top; the message
stands centred in the room (`PhoneCentredMessage`): an 88 sign, 24, the title centred, 8, what
happened, 12, what to do; the button and link stay at the bottom. Brand colours only: vermilion on its
light tint for a dead end, ink on warm grey for "wait" and "try again" (amber no longer used here).

Profile → Registration method and Location access (Figma `1896:2`): as the setup steps, each method
has its line icon in ink on a soft round space and the line between rows starts where the words start.
On Location access the two settings stay plain value rows; each promise of "How Jitan uses it" has its
icon (location pin, eye struck through, clock).

Brand colours only on the phone (Figma `1897:2`): Switch's "Now" is ink, not green; on a day's timeline
Started keeps its vermilion dot and Finished and a time HR confirmed have a full ink dot (no green, no
blue). Amber stays only where something waits for HR.

The scan window in a bright room (Figma `1898:29`, seen live on the emulator): a soft ink shade (45 %)
lies over the camera everywhere but the 240 square; the corners are warm white and the hint stands in
warm white on a small ink pill, so both read on any picture. Brand colours only.

Home's clock has a seconds hand (product owner, 2026-12-21): thin (1.8), vermilion like the centre
dot, 0.66 of the radius with a short tail. Only the clock ticks each second (`HomeClock` keeps the
time going from Home's refresh); with "reduce motion" on the phone it is left out and the clock keeps
still. The Period and time-entry clocks have no seconds hand.

Period → Day before anything is registered today (Figma `1900:214`, `1900:436`, seen live on the
emulator): instead of "0h 00m" and one line over half an empty page, the quiet empty clock
(`DayClock.nothing`) stands centred in the room with "Registered today", "Not started yet" and the
day's plan under it (`PeriodNothingYet`); on a day off "Nothing planned today". No button: Home stays
the place to start. On a small phone the clock shrinks, and is left out below 96.

Home's project and the day's split, calmer (Figma `1901:254`, product owner 2026-12-21): the project
is one row tapped as a whole to switch: the name, "Client · On site · since 10:12" and the switch
sign in ink on a soft round space (`PhoneRowIcon`); the white Switch box is gone. 24 under it the
split: no "Today" heading, a 4 bar and one line, "Client 3h 05m · Internal 1h 13m" with the figures
in ink, and "Whole day ›" at its end (`DaySplitBar(compact: true)`); by project the rows, then
"Whole day ›" at the right. Period's split is unchanged.

Fixes found on the emulator (2026-12-21):
- **The split counts the same window as the total** (D22, D47). Home, Period and the project report
  count each activity from the rounded start up to the rounded finish (or now), on one minute grid
  from the start, so the parts add up to the total and no seconds are lost per part. Before, the
  first activity counted from the actual start (11:19 instead of 11:30). Only an activity opened by
  the start reaches back to the rounded start; a day started on nothing does not give that time to
  its first activity (`ActivitySplit.of(first:, opened:)`, `ActivityMinutes.onGrid`).
- **A finish before the start is refused** on the employee's own "Finished earlier?" too, as it
  already was for HR: the server answers on the time field, and the phone says "This is before
  your start at 11:19." at once and sends nothing.
- The break comes off only a day of more than 4 hours (D13a, product owner 2026-12-21). Before, a
  short day lost the whole break when finished (11:30–12:00 showed 0h 00m beside a 30 min split);
  now the total, the running total, the split and the project report all keep a short day whole
  (`BreakRule`).

Finish work asks first when it is early (Figma `1903:79`, product owner 2026-12-21; one tap ended a
day at 12:14 by mistake). On a normal day Finish stays one tap. More than 30 minutes before the
planned finish, or on a day with nothing planned, a small sheet like Sign out asks "Finish work at
12:48?" with the planned finish and what is worked so far; "Keep working" sends nothing
(`EarlyFinish`, `askToFinishEarly`). The same for "Finish work now" and "Finish in the app instead".

Done with the project ≠ done with the day (product owner, 2026-12-21; Figma `1906:4`, `1906:47`, `1904:4`):
- **Done with the project:** Switch → "No project · Done with this project · your day goes on" (only
  while on a project): work on no project, as the tablet's "Stop working on it". Home's row then says
  "No project", "Work · since 12:40", and opens Switch for the next project.
- **Done with the day:** Finish work, unchanged.
- **Back after the day is done:** the finished Home keeps the last project, "Last project · until
  12:41" with a chevron. It opens the project list (nothing is Now, no Transport or No project);
  the project chosen starts the day again, then switches (`SwitchActivityScreen(startFirst:)`). The
  time between is time away (D34). The start already stores the last project (D38), so a switch
  to what they are already on now changes nothing (it was saved twice), and of two activity lines
  in the same minute only the later one shows.

Travel as time and km, on its trip (product owner, 2026-12-21; Figma `1911:3`): white collar travel
is paid as time, blue collar travel in km, and payroll decides (D46). With no change in IT's
database, every trip shows both on its Transport line in Period, "45 min · 36 km" (time to the next
activity, `ActivityEntry.minutes`; distance as before). Home shows only the worked total: the
"+ 42m travel" beside it is gone. Period also no longer shows a registration that was switched off.
Later, to ask IT: `tblGroup.groupTravelIsWork`, so Jitan itself knows which one counts per group.

Period's split with three kinds of work (Figma `1912:115`, product owner 2026-12-21): one row per
kind, name and time, as the split by project; spread across one line, every label was cut off on a
phone. Two kinds stay spread across the line (Figma `1897:192`). Home does the same (Figma `1921:3`,
product owner 2026-12-22): three kinds are rows, with "Whole day ›" under them at the right; two
kinds stay on one line.

HR's day panel, improved (Figma `1914:3`, product owner 2026-12-21): the worked time first and large
("Counted", or "Counted so far" while the day runs, with "of 8h planned · started 07:58"), then
the same split as the phone (`TimeRecordDay.breakdown`, kinds or projects, from `ActivitySplit` on
the server), then one card with start, finish ("Still working" while open), time away and travel
("1 trip · not in worked time", "6 min · 4 km"). A finish followed by a new start is one line, "Time
away until 12:41 · 33 min"; a registration says "Started · QR" or "Finished · In the app".

---

## 21. Employee Personal QR

Every employee has a personal QR, distinct from the onboarding QR and the web-login QR.
Used only for **Jitan Terminal time registration**.

---

## 22. Employee Period / Calendar

Views: `Today`, `Week`, `Month`.

Month calendar states: Worked · Planned · Needs attention.

Employee can click a day to see details.

---

## 23. Missing Time Corrections

Example — missing finish time. Employee enters:

```text
Actual finish
Comment
```

The comment is required or strongly encouraged depending on policy.

```text
Actual finish: 16:22
Comment: Forgot to scan before leaving.
```

Jitan then calculates:

```text
Registered finish: 16:30
```

The comment is preserved in the audit trail.

---

## 24. Employee Web App

- login
- QR browser login
- Home
- My QR
- Period (calendar, day detail, missing-time correction)
- Profile (password/web login, registration method, notifications, privacy, sign out)

---

## 25. Employee Privacy / Security

Employee can manage:

- registration method
- active web sessions
- trusted devices
- data export request
- privacy notice

These open as modals.

---

## 26. Jitan Terminal

Shared tablet application supporting two user types:

```text
Employees
Visitors
```

---

## 27. Employee Terminal Flow

```text
Welcome
→ I am an employee
→ scan employee personal QR
```

Successful outcomes: `Checked in`, `Checked out`.

A later scan the same day asks **"Check out, or change project?"** (product owner, 2026-12-18,
Figma `1803:2`): Check out ends the day at the scan's moment; Change project opens their
projects, where "No project" leaves them checked in on none. Without an answer
nothing changes and the next scan asks again. Someone with no project to choose is checked out at
once. Checking in stays 10 seconds, and a touch stops the countdown so there is time to tap
Change. Projects are closed in SAP, never at the tablet (D41).

**"What are you working on?"** (product owner, 2026-12-18, Figma `1824:2`): the choices are the
screen. One large tile each, three across: their five most recent projects, Transport, and "No
project" while they are on one. What they are on is not a tile: it is the line under the
question ("Disan · on Cooling towers since 08:02") and the Keep button. The touched tile says
"Saving…" and the rest step back until the server answers. "Search all projects" opens an
ordinary field with Cancel and the matches two across, the typed letters bold, so eight show
above the keyboard. A line along the bottom edge shows the 30 seconds the question waits.

The result ("You're now working on …", "You've stopped working on …") stays 10 seconds and has
**Undo**, so a mis-tap is put right without scanning again: `POST /terminal/switch/undo` switches
the mistaken activity row off (`timeRegActive = 0, timeRegMFD = 1`; never deleted), audited as
`time.activity.switch_undone`, only while it is still their latest activity and never what the
day started on. They are then on what they were on before, from when that began, and the
question is there again.

Grouped errors:

- Couldn't read QR
- Employee account problem
- Already registered
- Registration not allowed
- Terminal/network problem

---

## 28. Terminal Management

HR/Admin manages terminal devices.

Terminal types: `Office`, `Vehicle`.

Examples: `Almeco Reception`, `Workshop Entrance`, `Van 01`, `Van 02`.

Fields:

- terminal name
- type
- company
- location or vehicle
- online/offline
- last seen
- QR enabled
- pairing code

---

## 29. Visitors

Visitor fields:

- full name
- phone number
- person to meet
- number plate
- company (optional)
- face photo
- arrival time
- departure time

```text
Visitor registration → photo → check in → success
Visitor check-out → identify visit → check out
```

---

## 30. HR/Admin Web

HR and Admin use the same screens for V1.

```text
Dashboard
Companies
Employees
Locations
Terminals
Policies
Time Records
Exceptions
Reports
```

---

## 31. Dashboard

Rebuilt 2026-12-18 (Figma V11 `1799:2`, Customise `1801:2`, phone `1801:969`) in three
levels, every number from `GET /dashboard?from=&to=`:

- **Today, live.** **Right now**: a ring of everyone scheduled today (working, finished,
  not started), who is not in yet and who started late, where people are and how they
  registered. **Today's timeline**: each person's day against their plan (work, travel,
  a vermilion tick where a planned start passed with no registration, the now line), those
  who need attention first, with Group, Project, Place and Status filters. **Needs you**
  (corrections waiting, days to review, not set up, access reset, no group or schedule,
  schedule to choose, times added afterwards; the heading is the sum of the counts) beside
  **Birthdays, next 7 days** (only with `JITAN_DEV_BIRTHDAYS`).
- **The period**, with its picker on its heading. **Worked vs planned** across the width:
  cumulative, or bars by day, week or month regrouped from the server's bars, with below or
  above plan, travel counted apart (D46), new people and visitors. **Over and under plan**
  as a diverging chart (the four most over and under) beside **By group** (or company).
  **Hours by project** beside **Where hours were worked** (on projects or not: Jitan does
  not guess where the rest was worked).
- **The company, as it is now.** **Around the company**: employees, set up, inactive,
  workplaces, project locations, each tablet's scans today and when it was last seen,
  visitors. **Recent changes** by HR and Admin from `tblEventLog`, in words, only about
  what the signed-in person may see.

Every row opens what it counted (Time records, Employees, Reports). Cards fold, and
**Customise** switches cards off; both are kept in the browser (no table for a person's
page settings). A card with nothing in it is left out. Left out on purpose: finished early
(needs a rule), overtime (PRODUCT-CLARIFY-OVERTIME), kilometres driven (the Dashboard asks
for no driving distances), registration methods as links (Time records cannot filter on
them).

---

## 32. Time Records

Columns: employee · date · registered time · actual time · total hours · source · status

Filters: company · employee · period · status

**Customise** (2026-12-18, Figma `1807:2`, `1807:1251`): HR chooses the columns, kept in the
browser like the Dashboard's cards. Employee always shows; Counted, Worked and Status are on
by default. Off by default: actual times, planned, late or left early (minutes beyond the
schedule's tolerance), over or under plan, how registered, corrected (by HR or by hand), the
not-a-work-day reason, time away, transport, trips, kilometres, employee code, company, group
and project (the day's most recent activity that isn't travel). The server sends every number
(`plannedMinutes`, `lateMinutes`, `leftEarlyMinutes`, `projectName`, `groups`). A phone keeps
its own columns; the button shows from 1000 px wide. When the chosen columns don't fit, each
keeps a readable width and they slide sideways together, rows and column names alike, while
Employee and the open action stay in place: a soft fade at the edge with more beyond it, a thin
bar under the column names, a trackpad swipe, Shift with the wheel, or a drag.

---

## 33. Day Detail

```text
Actual event timeline
Registered timeline
Rounding
Source
Location
```

Example:

```text
07:58 arrival
08:00 registered start

16:31 departure
16:30 registered finish
```

---

## 34. Corrections

HR/Admin can correct a time record. A correction requires a `comment` and preserves:

```text
original values
corrected values
who changed it
when
```

---

## 35. Exceptions

> **Decision 2026-10-13 (D14):** no separate Exceptions screen. Problems such as a missing
> start or finish are calculated from the registrations and shown in **Time records**,
> where HR fixes them; a complete day has no problem. No stored states, no dismiss.

Types: missing start · missing end · unfinished workday · conflicting registration · correction request

States: open · pending · resolved

HR can: resolve · dismiss · open day · set missing time

---

## 36. Reports

- registered hours
- planned hours
- overtime
- needs review
- company totals
- attendance
- weekly totals

Exports: `CSV`, `Excel`

**Customise** (2026-12-18, Figma `1807:1713`): the Employees table's columns, kept in the
browser. On by default: planned, worked, difference, kilometres, to review. Off by default:
days worked, days late (`daysLate`, as Time records marks them), days with no registration,
days missing a finish, corrected days, travel time, trips, trips without distance, time away
(`awayMinutes`), company and group. Exports keep their own columns; the Projects tab has no
Customise yet.
Columns that don't fit slide sideways as in Time records, Employee staying in place.

---

## 37. Event Logging / Audit

Use the flexible `tblEventLog` to record important actions:

- company created
- employee created
- policy changed
- employee activated
- time corrected
- exception resolved
- schedule changed
- user/company relationship changed

---

## 38. Active + MFD

For master/configuration data:

```text
Active
MFD
```

MFD = **Marked For Deletion**.

```text
MFD = false → normal record
MFD = true  → hidden from Jitan UI, still retained in database
```

No physical SQL delete for normal business objects.

---

## 39. Android Development Priority

Build and validate before iOS:

- background location
- geofencing
- permissions
- notification handling
- app resume/background behavior
- secure token storage
- battery behavior

Android is the reference mobile implementation.

---

## 40. iOS Phase

Once Android behavior is stable:

- configure iOS project
- permissions
- background location
- notification permissions
- secure Keychain storage
- geofencing behavior
- App Store signing/build setup

UI code is largely shared.

---

## 41. Offline Handling

Mobile and Terminal tolerate temporary connectivity loss.

```text
record event locally → queue it → sync when internet returns
```

Local storage: SQLite. Store:

- employee identity
- current policy
- geofences
- current work session
- unsynced events

---

## 42. Backend API Modules

```text
auth/
companies/
employees/
onboarding/
devices/
languages/
locations/
geofences/
schedules/
policies/
time_registration/
work_sessions/
terminals/
visitors/
exceptions/
reports/
events/
```

Implementation note (2026-10-09): `policies` is not a module, because there is no policy
table; its parts live in `schedules`, `geofences` and `employees` (groups). `events` is
built as `audit/` (the `tblEventLog` writer). The modules that exist today are listed in
[CLAUDE.md](../CLAUDE.md#server-structure).

Each module contains:

```text
controller / endpoint
service
repository
models
validation
```

---

## 43. Deployment

Development does not require Docker. Production uses a standalone Linux executable
without requiring Docker, Dart or Flutter on the VM. Target: Ubuntu 26.04 x64 on
Hyper-V. Follow [IT's configuration contract](DEPLOYMENT_CONFIGURATION.md), recorded
2026-10-16: `/etc/jitan/app.env`, configurable address/port and direct HTTPS using
IT's certificate/key paths. Settings change on restart, without rebuilding.

```text
Hyper-V
↓
Linux VM
↓
HTTPS (executable; optional IT-managed reverse proxy)
↓
Dart backend
+
Flutter Web builds
↓
MySQL
```

The Dart API runs as a Linux `systemd` service.

The target is for the executable to serve the API and embedded compiled web assets,
preserving IT's executable-only update procedure agreed 2026-10-16. Keep the same
installed executable path, systemd service and external configuration; stop, replace,
restart and verify. Separate web assets would require agreement with IT on the update
procedure. An IT-managed reverse proxy remains optional. This updates
the earlier assumption that Nginx must serve the frontend and terminate HTTPS.

The network test (`dev/network-smoke/`) implements the listener/configuration contract
only. Full API configuration integration and web hosting are pending; see DEPLOY-01 in
[BACKLOG.md](BACKLOG.md). Database credentials and TLS private keys stay server-side.

---

## 44. Development phases (build order)

Updated 2026-10-13 with the decisions in [TIME_ENGINE_ANALYSIS.md](TIME_ENGINE_ANALYSIS.md).

**How we move:** one phase at a time, in this order. A phase is **done** when its slices
work end to end (screen → API → database → audit → tests) and its Figma screens match.
The next phase starts only after that. The only exception: a phase that is **blocked by
IT** is skipped and resumed as soon as IT unblocks it; the skip is recorded here.

**Before each phase with screens:** the designer updates the Figma screens for that phase.
Server work of the phase may start while that happens.

| Phase | What | Needs | Status |
|---|---|---|---|
| 1 | **Foundation and people**: API foundation, database, development identity, companies list, employees (add, details, assignments), onboarding with temporary QR, Android app onboarding, sign-in, recovery, translations, read-only registration list | — | **Done** (2026-10-12) |
| 2 | **Employee groups and schedules (HR)**: HR creates, renames and deactivates **employee groups** (`tblGroup`; deactivate only when no employee is in the group; audited), then schedule types (Work – start, Work – finish, Break), work hours per weekday with rounding and tolerance for start and finish, automatic breaks, linked to an employee group and given to its members; changes apply immediately; audited. Server first, then the HR screens | Figma: Employee groups and Schedules screens updated | **Done**: groups and schedules end to end, one schedule per group in V1 |
| 3 | **Registrations**: every start and finish saved as actual time + rounded time (rounded with the employee's schedule), in UTC; the working day as a sequence of activities; Employee app: start and finish, and manual registration with a required reason | Phase 2 | **Done** (2026-10-22): actual and rounded rows, Employee app start and finish, corrections. Offline queueing waits for PRODUCT-CLARIFY-OFFLINE |
| 4 | **Automatic registration (geofencing)**: workplaces with geofences, the app registers start and finish by itself (only for employees who allowed it) | Phase 3; decision on the short-exit threshold | **In progress**: decisions D32–D36 taken; HR Locations done (LOC-01); phone detection built, needs a real phone (LOC-02); "What happened?" built (2026-10-31, D34). Left: seeing leaving on a real phone |
| 5 | **Time records (HR)**: day view with actual and rounded times, method (Geofence / QR / Manual), problems such as missing start or finish, corrections with a required reason and full history. No separate Exceptions screen | Phase 3; Figma: Time records screens updated | **Done**: Time records, Fix, Review, corrections with reason and history |
| 6 | **Employee views**: Home with today's status, period / calendar of own registrations | Phase 3 | **Done** (2026-10-26): Today, Period, Day details, My QR |
| 7 | **Reports (hours)**: employee monthly report (days, hours, totals), calculated when opened, download as Excel/CSV or PDF for payroll | Phase 5 | **Done** (2026-10-31): monthly hours per employee, Excel and CSV (REP-01). PDF, transports and kilometres later |
| 8 | **Projects and transport**: client projects (in-house and on site) and internal projects, default company and project, switching project in the app, transport as an activity (not working time), kilometres calculated from addresses, projects from SAP, project report, kilometres by client agreement | **IT**: projects and default company in the ERD, SAP connection | **In progress** on IT's ERD (D44, 2026-11-10): projects are `tblAddress` rows (HR Projects page, Choose a project on the phone, website and tablet), activities and transport are `tblTimeReg` rows, project report done (REP-02, 2026-11-11). Waiting: SAP's API (D43); a project's company, status, dates and assignments are left out of this version |
| 9 | **Terminals**: workshop, front-desk and van terminals (scan, start, switch project, finish), terminal pairing and management. **Visitors** were left out (2026-11-01) and are built since 2026-12-16 on a proposed table in the local database only (GAP-10); the face photo is kept a week (2026-12-17) | **IT**: terminals in the ERD | **Done** on IT's device tables (GAP-09, 2026-11-10): pairing, scan, start, switch project, finish, HR's Terminals page. Last seen is kept in memory |
| 10 | **HR/Admin sign-in and permissions**: sign-in for the HR web app, production permission check over credential groups (HR and Admin have the same rights in V1, access to all companies) | — | **Done** (2026-10-31): sign-in (AUTH-02), and IT gives access in its own tables |
| 11 | **Dashboard, Employee Web, iOS** | Phases 5–10 | Dashboard **done** (2026-10-31, rebuilt in three levels with Customise 2026-12-18); Employee Web **done** (2026-11-01, without what needs GAP-05); iOS to do |
| 12 | **Before production**: security checklist (database certificate check, no unencrypted database connection, sign-in attempt limit), verification against IT's database, QA, Linux deployment following IT's configuration contract (DEPLOY-01) | IT's database and server | To do. IT's VM already runs the network-test executable (2026-10-16) |

The **core time engine, rounding and audit trail** receive the most careful testing.

### Milestones

**Milestone 1** (phase 1, done)

> HR adds an employee → generates a temporary QR → the employee activates Jitan on Android
> → sets a password → is signed in.

**Milestone 2** (phases 2–5)

> HR creates the schedules of a group → an employee registers start and finish (manually or
> automatically) → Jitan saves the actual and the rounded time → HR sees the day in Time
> records and corrects it with a reason.

**MVP (final)**

> Android + HR/Admin + projects and transport + terminals + visitors + reports all work end
> to end, verified on IT's database.
