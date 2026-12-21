# Time-registration engine: requirements vs the ERD

Analysis of 2026-10-08, updated 2026-10-13 with the storage decisions (D1–D16). Sources: the agreed rounding
requirements, ROADMAP §15–19 and §23, Figma `HR / Policies` (`215:28` Rounding interval
options, `216:*` Effective date / Scheduled change), [ERD.jpg](database/ERD.jpg),
[ERD.md](database/ERD.md) and [ERD_GAPS.md](database/ERD_GAPS.md).

## ERD version check (resolved 2026-10-09)

A newer diagram was reported to add `tblSchedule.companyID` and
`tblUserSchedule.userCompanyID`. IT's development database has **neither** (CLARIFY-14
resolved): **schedules are global and reusable, and a schedule assignment is user-wide**,
applying in every company the employee works for. All junction tables, including
`tblUserSchedule` and `tblScheduleRoundingRule`, have Active/MFD.

## Confirmed product requirements

These are decided (product, 2026-10-08 and 2026-10-12). They say **what** Jitan must do;
**how** the fixed database stores each one is a separate question, listed under
"Database implementation questions for IT" below.

**Rounding**

1. Start and finish rounding are **configured separately**.
2. **Actual registration times are always preserved**; a rounded value never overwrites
   them.
3. **Historical approved records never change** when rounding policies change.
4. HR/Admin can **schedule when a new policy becomes effective** (for the MVP, changes apply
   immediately: D12).
5. Scheduled-time tolerance is **inclusive** (±15 min around 08:00 includes 07:45 and 08:15)
   and belongs to the **schedule** (`tblSchedule.scheduleMarginMin`, product decision
   2026-10-08; IT still to confirm the column's meaning, CLARIFY-03).
6. Rounding applies the same way to geofencing, Terminal QR and manual registration.

**Breaks**

7. HR/Admin **configure break durations**; nothing is hardcoded. Examples: White collar
   45 minutes, Blue collar 30 minutes.
8. Breaks use the existing schedule types (`tblScheduleType`, e.g. "Break") **where the ERD
   supports it**.

**Time corrections**

9. HR/Admin correct registrations **directly from Time records**: missing or incorrect
   start and finish times.
10. **A reason is required** for every correction.
11. **The original registration data is preserved.**
12. **Every correction is audited.**
13. Resolving an issue in Time records **also resolves the corresponding exception** (there is
    no separate Exceptions screen: D14).

**Database restrictions**

14. The existing ERD and IT's database schema are not changed. No columns, tables or
    relationships are invented.
15. Anything the existing schema cannot support is **discussed with IT first**, and is not
    built until IT confirms how it is stored.

**Status:** the pure rounding calculation is built and tested
(`server/jitan_api/lib/src/time_registration/rounding/`). Nothing is stored or read for it
yet. How everything is stored is now decided (D1–D16 below); corrections, breaks per group
and registration storage are **not built yet**.

## Decisions 2026-10-12/13 (storage and behaviour)

Decided by the product owner after talking with IT, question by question. They say how
the requirements above are stored **in the existing ERD**; nothing here adds a table or
column. The ERD comes first: where Figma asks for something the ERD can't store, Figma
changes.

| # | Topic | Decision |
|---|---|---|
| D1 | ERD | The ERD is complete. What it doesn't hold is either not needed or asked of IT. There is no policy table and none is needed: HR creates **schedules** (the word "policy" is dropped). |
| D2 | Schedules per group | Schedules are set **per employee group**, never per employee. An employee gets their group's schedules as `tblUserSchedule` rows. A group's schedules are the ones its members have who are **only in that group** (D3b). A new member gets them copied from those members. |
| D2b | How a save is stored (2026-10-20) | Saving a group's work hours or breaks creates **fresh** `tblSchedule` rows (each day: a "Work – start" and a "Work – finish" row, both holding the day's window, e.g. 08:00–16:30, with their own tolerance and rounding rule; a break row holds its usual start and end) and gives them to the employees only in the group **and** to employees in several groups whose current schedule of that kind is the group's (they follow it). Old links and rows nobody uses are switched off (`Active = 0, MFD = 1`), never changed or deleted. Saving identical values changes nothing. Each created or switched-off row is audited (`schedule.created`, `schedule.deactivated`). |
| D2d | Schedules follow group changes (2026-10-20) | After every change of an employee's groups (Manage assignments, or Add employee with a group): **one group**: the employee gets that group's schedule (what its other employees only in it have; when those differ nothing is picked and the employee keeps what they had); **no group**: no schedule; **several groups**: the schedule is kept while it still belongs to one of them, otherwise switched off and HR chooses with **"Schedules come from"** (`…/assignments/schedule-source`, audited `employee.schedule_source.changed`). Returning to a schedule reactivates the old link. Concurrency (review M6, M9, 2026-11-16): every membership change first takes a shared lock on the groups concerned (a schedule save locks its group for update), then the employees in ID order, so a save and a join run one after the other, and a group deactivated meanwhile is refused. |
| D2e | V1 limits accepted (2026-10-21) | For the first version a group's schedule stays **derived from its employees** (D2). Accepted limits: an empty group can't hold a schedule ("Add an employee who is only in Drivers first"); differing employees are shown, not guessed; a group saved at the exact moment someone joins may leave that person on the previous rows until the next save. Later option (not V1): read the group of each schedule row from the `schedule.created` events in `tblEventLog` (`groupID` + `scheduleID`), which needs IT to confirm event-log rows are never deleted. |
| D2c | Empty group | HR can link a schedule to a group only when the group has at least one member who is only in that group ("Add an employee who is only in Blue collar first"). |
| D3 | Several groups | An employee may be in several groups, but their schedules come from **one** of them, chosen by HR. |
| D3b | Finding a group's schedules | Only members who are in that group **alone** count. A group whose members are all also in other groups is treated as empty. Its only member keeps their own rows when they join or leave another group, as long as nobody outside the group has those rows: they are taken as the group's hours, not dropped (review M5, 2026-11-16). A reactivated employee is brought in line with their groups again (review M4). |
| D4 | Actual and rounded time | Every registration is stored as **two `tblTimeReg` rows**, told apart by type: the actual time (never changed) and the rounded time. Approved records therefore keep their rounded time when a rule changes later. |
| D5 | Registration method | Each employee uses one method (geofence or Terminal QR), and can also register **manually** in the app, with a reason. The method is part of the "actual" type. |
| D5b | Registration types | `tblTimeRegType` rows: Start/Finish – actual – Geofence/QR/Manual (6), Start/Finish – rounded (2), Start/Finish – corrected (2). Listed in [reference_data.sql](database/reference_data.sql). |
| D6 | Reason | Every time entered by hand (by the employee or by HR) has `timeRegManualEntry = 1` and a **required** reason in `timeRegComment` (max 500 characters). |
| D7 | HR corrections are rounded | HR's corrected time is treated as an actual time and rounded with the same rules ("Start – corrected" 08:07 → new "Start – rounded" 08:00). |
| D8 | After a correction | The old rounded row is set `timeRegActive = 0` with `timeRegWhenModified`; the actual row stays active as history; the newest active rounded row counts. Nothing is deleted. Each change is audited in `tblEventLog` (actor, target, `timeRegID`). |
| D9 | Time zone | `timeRegTimestamp` is stored in **UTC**. The workplace time zone (Europe/Brussels) is set once in the server configuration; schedules are compared in that local time. |
| D10 | Start vs finish rule | `tblScheduleType` has **"Work – start"** and **"Work – finish"**. A working day is two `tblSchedule` rows, each with its own rounding rule (`tblScheduleRoundingRule`) and tolerance. `roundingRuleRoundUp` means what its name says: **1 = round up, 0 = round down** (updated 2026-10-20, see D11a). |
| D11a | Rounding (updated 2026-11-27) | HR chooses, **separately for the start and the finish**: **Up**, **Down** or **No rounding**, and an editable whole-minute interval, including intervals over 60 minutes (product owner, 2026-11-27). The implementation accepts 1?1440 minutes (up to one day). The grid remains anchored to midnight; for example, Up every 7 minutes moves 08:04 to 08:10. Example: arrives 08:04, start Up every 15 → 08:15; Up every 30 → 08:30; Down every 15 → 08:00. Stored as one `tblRoundingRule` per start/finish row (`roundingRuleValueInMin`, `roundingRuleRoundUp` 1 = up, 0 = down); no rule = no rounding. **No "Nearest"** (not needed; it would have needed two rules per row). Replaces "favours the company / the employee". The actual time is always kept; payable time effects need an approved business policy. |
| D11b | Tolerance (updated 2026-10-21) | **Attendance only, one-sided, never changes a time.** **Arrival tolerance** (`scheduleMarginMin` of the "Work – start" row): arriving more than that many minutes after the scheduled start is **late** (start 08:00, tolerance 1: 08:01 on time, 08:02 late). **Leaving tolerance** (`scheduleMarginMin` of the "Work – finish" row): leaving more than that many minutes before the scheduled finish is an **early departure** (finish 16:30, tolerance 5: 16:25 within tolerance, 16:24 early). The status is calculated from the actual time, not stored. Replaces snapping to the scheduled time. |
| D12 | When changes apply | A schedule or rule change applies **immediately** when HR saves it. "Schedule for a later date" is removed from Figma for the MVP (no field for a future date). |
| D13 | Breaks | Automatic. HR creates a Break schedule per group (e.g. White collar 45 min, Blue collar 30 min, examples only). Its length (stop − start) is deducted from the working day; the employee never registers a break. |
| D13a | Short days | (Product owner, 2026-12-21.) The break comes off only a day of **more than 4 hours** (rounded finish − rounded start − travel; 4 hours exactly keeps it). A shorter day keeps every minute, even over the break's time. While the day runs, the part of the break passed comes off once the day is over 4 hours. Time away still replaces the break (D34). One rule for the total, the running total, the split and the project report (`BreakRule`, jitan_models). |
| D14 | Exceptions | Problems (e.g. missing finish) are **calculated** from the registrations and shown in **Time records**, where HR fixes them; a complete day has no problem. **No separate Exceptions screen**, no "dismiss" state. |
| D15 | Lookup rows | IT writes and runs the default-data script. Jitan keeps its own version, [reference_data.sql](database/reference_data.sql), to advise IT. |
| D16 | Company and project | When registering, the employee **may** choose a company and project; if not, Jitan uses the employee's **default company and default project**. Waits for IT's ERD update with projects and default companies (GAP-03); nothing is built for it before. |
| D17 | Two kinds of project | Each company has **client projects** (work for a customer; the employee's default) and **internal projects** (e.g. cleaning the workshop or office). Part of IT's ERD update (D16). |
| D18 | Two terminals | **Workshop terminal** for Blue collar employees; **front-desk terminal** for White collar employees and visitors. Both work the same: the employee scans their Terminal QR (`userQRcode`) and the default project applies; they can choose another project. Waits for GAP-09 (terminals) and GAP-10 (visitors). **Visitors don't register on any terminal in this version; maybe in a later one** (product owner, 2026-11-01). The workshop's tablets have their own kind, **Workshop terminal**, next to Office and Vehicle; it works like an office one (product owner, 2026-11-11). |
| D20 | Van terminals | Besides the workshop and front-desk terminals, **vans** have a terminal for workers at external (client) companies. It works like the workshop terminal: scan the QR code, client project by default, switch possible, no visitors. Waits for GAP-09. |
| D21 | External projects | External (client) projects come from **SAP**, each with the client's **address**. The employee picks one in the morning; leaving the company and arriving at the client are registered by geofence (the project address is a known workplace), or manually with a reason when automatic registration is off. Needs IT's ERD update for projects and an SAP import (IT). |
| D22 | Transport | A working day is a **sequence of activities**, each clocked in and out: internal work, **transport**, a client project, transport again. "Clock out X + clock in Y" at the same moment is one switch (D19). **Transport** is an activity like a project: its time is recorded but **not working time**; it is paid or charged **per kilometre** (D23, D26). Geofencing can switch by itself (leaving the company's area → Transport; arriving at the project address → the project); otherwise the employee switches on the terminal or in the app. Only the day's first start and last finish are rounded. |
| D23 | Kilometres | **Calculated, never stored:** for each transport, the driving distance of the **normal route** from where the employee was before (e.g. the company) to where they arrive (e.g. the project's address), from `tblAddress.addressCoordinates` via **Mapbox Directions** (product owner, 2026-11-01; only the two coordinates are sent, and each pair is kept in memory, not stored). The actual route is not tracked (privacy; "time tracking without the tracking"). A work-related detour is an HR correction with a reason. |
| D24 | Reports | **Employee monthly report** (days, hours, transports, kilometres, totals) and **project report** (the employees who worked on it, their hours, its transports and kilometres, each person's trip counted; counting a shared van trip once is parked, PRODUCT-CLARIFY-VAN-TRIP, 2026-11-11). Both are **calculated when opened**, never stored. HR downloads them (Excel/CSV or PDF); the file payroll or invoicing keeps is the record. Rule: store a calculated value only if recalculating later would give a different answer that may not change (rounded times: yes, D4; kilometres between fixed addresses: no). |
| D25 | Van journey (example) | 07:45–08:00 load the van at Almeco (internal work) · 08:00–09:00 transport to customer X · 09:00–16:30 customer project "ProjectXYZ" · 16:30–17:15 transport back. Working hours 7:45 (minus the group's break); transport 1:45 is not working time, paid or charged per km. |
| D26 | Who gets the kilometres | It depends on the **agreement with the client company**: charged to the customer per van trip, or paid to the employee per trip (or both). The agreement comes with the project from SAP; Jitan records the trips once and both reports show them, the agreement deciding which counts. Part of IT's projects update. **Blue collar kilometres are always paid to the employee** (product owner, 2026-11-01), so for them the agreement only says whether the customer is charged as well. |
| D27 | Workers on a project | Each project shows the employees who worked on it or chose it (also who rode in the van). IT will add what's needed to the ERD with the projects update. |
| D37 | How a switch is stored | A switch adds **one row of its own** to `tblTimeReg` (type "Activity – …", with `projectID` and `companyID`). Start and Finish rows never change, so the day's times, rounding and corrections stay as they are, and registering keeps working on a database without the proposed tables. Only the day's first start and last finish are rounded (D22). (Product owner approved building on proposed tables, 2026-10-31.) |
| D38 | Default project | Nothing to set: someone with **one** current project has that one; with **several**, the one used last; with **none**, work starts without a project and HR sees those days (product owner, 2026-10-31). A completed project no longer counts. A client project starts as On site. A company chosen in the app lasts for that day. |
| D39 | Travel by employee group | Whether transport is working time is set **per employee group**, one switch on the group's page, off by default: White collar travel counts as work, Blue collar travel doesn't and is paid or charged per kilometre (product owner, 2026-10-31; this refines D22). Someone in several groups: it counts when **any** of their groups says so. Transport is always recorded either way. A transport still running isn't subtracted until it ends. |
| D40 | Automatic trips and kilometres | On Automatic, a trip is known **when the employee enters the next geofence**, not when they leave: e.g. they start at Almeco, leave, and enter the geofence of a client project they are assigned to. The trip runs from the moment they left to the moment they entered, and its kilometres are the normal route between those two locations (D23). The trip back works the same way. Returning to the place they left is no trip. This refines D22: leaving alone doesn't start Transport, because at that moment Jitan doesn't know where they are going (rule §10). The route itself is not tracked, only the two locations. A client's geofence comes from the **project's location**, so a client project needs a location with a geofence, and an employee's phone watches their company's locations and the locations of their own projects, not every location (Android allows 100 per app) (product owner, 2026-11-01). The time away question after one hour can still appear during a long drive, before they arrive. |
| D41 | One scan toggles | At a terminal the first scan of the day checks in and the next checks out. Scanning again within **one minute** changes nothing ("You're already checked in"), so a double scan can't end someone's day (product owner, 2026-11-01). **Changed 2026-12-18 (product owner, Figma `1803:2`):** a later scan by someone who can choose a project registers nothing and asks "Check out, or change project?", whatever the time or schedule. "Check out" sends the same scan again (`checkOut: true`) and finishes the day at the scan's moment; it never starts a day. No answer changes nothing: they stay checked in and the next scan asks again. With no project to choose (activities not set up, or no active project) a later scan checks out at once, as before. "Stop working on it" switches to work on no project; they stay checked in. Projects are closed in SAP, never at the tablet. |
| D42 | No offline scanning (first version) | A tablet can't check a QR without the server, so with no connection it says "Jitan can't be reached. Nothing was registered." Scans are not queued; the employee can still register in the app (product owner, 2026-11-01). This overrides the general rule that terminals queue events, for this version. |
| D43 | Projects live from SAP (2026-11-10) | Product owner. Projects stay in **SAP** and Jitan reads them live through SAP's API, server side only; Jitan keeps no project tables. SAP gives **only the projects**: no list of employees per project. **The employee picks the project** (in the app or at a terminal), so HR assigns nobody and `tblUserProject` is not needed. A registration stores SAP's project number (proposed `tblTimeReg.projectReference`, replacing `projectID`). Supersedes the project tables for D16, D21 and D27: who worked on a project comes from the registrations. Which fields SAP's API gives and how Jitan connects is still to agree with IT. |
| D44 | A registration's project and company (2026-11-10) | Product owner. **Every project is a `tblAddress` row** of location type **Project location**, named `<SAP project number> <project name>` in `addressLogicalName` (unique; the number keeps the link to SAP if SAP renames the project). Client projects carry the client site's coordinates; internal projects the company's workshop coordinates and get **no geofence** of their own (the workshop's geofence recognises arrival). A registration points to its project through `tblTimeReg.addressID`. **A project has no company** (`tblAddress` has none): the day counts for the default company (`tblUserCompany.userCompanyDefault`), and switching company, a project's type, status, dates, description and assigned employees are left out of this version (SAP holds them). Every employee can pick every active project, the one used last first; it is also the project a day starts on. Old registrations keep their row, so they never move. **Projects come from SAP and HR changes nothing about them in Jitan** (product owner, 2026-12-16): HR's Projects page only shows them; the SAP connection is not built yet and its details are asked of IT (CLARIFY-17). No `tblTimeReg.companyID` or `projectReference` is asked of IT. Replaces D37's `projectID`/`companyID`. Built 2026-11-10: HR's Projects page (Figma `1512:2`, `1512:114`, `1512:305`), the phone's Choose a project (`1512:502`), the website's Projects page and switch (`1513:79`, `1513:176`), and the tablet. **A workshop that moves takes its internal projects along** (2026-12-15): an internal project is known by its workshop's coordinates, with no link to it, so when HR changes a workshop's address or pin, the projects at its old pin get the new address and pin in the same transaction, each audited as `project.changed`. A rename or another area moves nothing; a client site keeps its own address; while another workplace still has its pin at the old spot the projects stay with that one. |
| D45 | Lookup rows asked of IT one by one (2026-11-10) | Product owner. Projects, transport, kilometres and travel counting as work **stay in version 1**. The lookup rows they need are asked of IT **one at a time** by the product owner (BACKLOG ROWS-01); each feature works once IT has added its row. (Replaces the same day's decision to move them to version 2.) Audit rows are always written; without IT's `tblEventType` rows they carry no event name. |
| D46 | Payroll is separate (IT and product owner, 2026-11-10) | IT: "The payroll process is separate from this project; we only need distance and time between locations." Jitan **records what happened, it doesn't decide pay**. Every employee's trips are recorded the same way (from, to, start, end; distance from the route API). Home, Period and reports show **work time and travel time side by side** (e.g. "7h 10m worked · 50m travel"); no total leaves travel out or adds it in. **Dropped:** travel counting as work per group (D39: the group switch, `tblGroup.groupTravelIsWork`, the "Travel" schedule row) and who gets the kilometres (D26). A trip still needs the "Activity – Transport" registration type. **2026-12-21:** travel is shown on each trip, time and km ("45 min · 36 km" on Period's Transport line), the same for every group; Home shows the worked total alone. White collar travel is paid as time and blue collar travel in km, decided by payroll; Jitan knowing it per group would need `tblGroup.groupTravelIsWork` from IT (not asked yet). |
| D48 | Jitan completes its own fixed lists (2026-11-12) | Product owner. HR can't judge Jitan's internal names, so nobody is asked: the first request after the server starts by someone who may manage the lists (HR or Admin) adds exactly the missing names of the six fixed lists (registration and schedule types, days, kinds of place, terminal kinds, audit names), each audited under that person, in one transaction (`FixedListSetup`). Nothing is renamed or removed; repeating it does nothing. The Lists page leaves the menu; if adding fails (e.g. the database account may not add rows), the Dashboard's Needs attention shows "Jitan's setup isn't finished" and opens it. Access roles and languages stay real choices, made on the employee. |
| D49 | Home follows the registration method (2026-11-12) | Product owner. "If Jitan already knows, don't ask the worker": the phone offers **three** methods, Automatic, QR at a Jitan Terminal and In the app (still saved only on the phone, GAP-07; a stored "QR / manual" counts as In the app). Home's main action follows it: **Automatic** has no button ("Jitan starts your day when you arrive at work"), only a quiet "Start work now" / "Finish work now"; **QR** shows **Show my QR** (opens the QR tab) with "Start / Finish in the app instead"; **In the app** keeps Start work and Finish work with the corrections "Forgot to start?" / "Finished earlier?". Automatic without location access (or with the geofences refused) can't register, so Home shows the buttons until it can. A time registered from a quiet link is a manual registration as before (D5, D30). Figma `1585:2`, `1588:2`, `1589:2`. |
| D50 | Period's timeline (2026-11-13) | Product owner. A day's timeline keeps its stamps (time, dot, line) and shows what the day went on (each activity with its project or place) and the break. The automatic break (D13) is shown at the schedule's usual time and says it comes from the schedule, only on a finished day or today once its time came, and never after the finish; time away (D34) is shown at its real times as one line that replaces the break. Display only: `GET /me/period` sends each day's activities and the schedule's break from existing rows, the totals stay the server's. |
| D51 | How old a time "as it happened" may be (2026-11-16) | Product owner, review H1. A time sent as it happened (`entry=now`) is refused when it is older than **5 minutes** if the employee tapped it (Start, Finish, a switch of activity) and **24 hours** if the phone detected it (arriving, leaving, a trip): the leaving time is sent when the employee answers "What happened?", an hour later or the next morning. An older time goes as a change with a reason, which HR approves (D30, D31). The terminal refuses scans older than 2 minutes (D42). Constants in `RegistrationAge`. |
| D52 | Only day shifts: 05:00–19:00 (2026-11-16) | Product owner. Jitan registers times from **05:00 to 19:00** workplace time, both included. A start, finish, change with a reason, terminal scan, switch of activity or trip outside that is not registered (400 `outside_working_hours`); the phone, website and tablet say to see HR. HR's own corrections are not limited: HR fixes such a day (a finish after 19:00 leaves the day open, so it shows as a missing finish). This also keeps rounding from moving a time past midnight (review L2). Constants in `WorkingHours`. |
| D53 | Where a trip chosen by hand leaves from and arrives (2026-12-16) | Product owner. The employee is never asked where they leave from; Jitan uses what it already knows. A Transport the employee chooses carries their project (or nothing), not the place they were at, so: **(1)** it leaves from where they were, the place of the activity before it, not from the project it carries; **(2)** when that activity is the one a start opened (the project used last, D38) or work on a client's project in-house, they were at the place that **Start** was registered at; **(3)** a trip with only the **Finish** after it arrives at the place the Finish was registered at. **(4)** a trip back to work on a client's project in-house arrives where they stay until they travel again: the place of the Finish, of other work they switch to, or the place the phone gives the next trip. A Start or Finish registered by hand has no place, and the trip then stays without a distance (rule §10: nothing is guessed). A day finished and started again uses the start and finish around each trip. The place the phone gives an automatic trip (D40) always wins. Calculated when asked, as all kilometres (D23); nothing stored, no database change. `TripKilometres.tripsOf`. |
| D47 | A day still running in the totals (2026-11-11) | Product owner. The Dashboard, the hours report and the project report count today's **worked time so far** for someone still working: from the rounded start until now, without the part of the break already passed (or the time away), finished travel and a trip under way, exactly as the phone's Home shows it. **Planned counts the whole day.** So mid-morning a person reads "Planned 8h, worked 3h 30m". Calculated when asked, never stored; at the finish the registered (rounded) time takes over. Days to review stay out until fixed. |
| D19 | Switching project during the day | The employee switches project in the **app or at a terminal**, with no rules per group. The working day continues; only the project changes from that moment. One server action serves both. |
| D28 | Setting a group's schedule | HR sets a group's **whole schedule in one wizard** (2026-10-20): group → working days and hours → break → attendance rules (tolerance, rounding) → review, saved **once**, hours and break in one transaction (`PUT /schedules/groups/{id}`). **Every schedule has a break**; HR only chooses its **length** (15/30/45/60 min). Jitan places it in the **middle of each working day**: start = (day start + day finish − length) / 2, whole minutes (08:00–16:30, 30 min → 12:00–12:30). Only the length counts (D13: deducted automatically); the stored time exists because a `tblSchedule` row is a time from–to, and is not shown to HR. A break as long as the working day is refused. |
| D31 | Employee corrections need HR approval (2026-10-22) | Product owner: approval only if no ERD change is needed, and none is. An employee's corrected time is stored as its **actual** row only (reason in `timeRegComment`, manual entry), with **no rounded row**: it does not count, and the day shows **Pending review**. **Approve**: HR's "Start/Finish – corrected" row at that time plus its rounded row (D7), so it counts; the employee's row stays as history. **Reject**: the employee's row is set `timeRegActive = 0` (kept). Audited: `time.correction.requested`, `time.correction.approved`, `time.correction.rejected`. HR's own corrections count at once (`time.corrected`). **Mark as non-work** (Figma `273:166`): the day's active rows are switched off (kept), the reason on its rounded rows, audited `time.marked_non_work`; a day without any registration cannot be marked (no row to hold it, GAP-16). |
| D30 | When a reason is asked (2026-10-22) | Product owner. At launch every method works: geofence, Terminal QR, and **manual** for employees who don't want location tracking. A manual start or finish comes in one of three ways: **tapped when it happens** ("Start work" at 08:00): no reason, `timeRegManualEntry = 0` (like a scan); **corrected afterwards** (forgot to register: at 10:00 enters "started 08:00"): a **reason is required**, `timeRegManualEntry = 1`; **first day** ("When did you arrive?" right after onboarding, Figma `22:2`): no reason, allowed only while the employee has no registration yet, `timeRegManualEntry = 1`. D6 now reads: a reason is required for a time **corrected** by the employee or by HR. |
| D29 | Every group has work hours (**reversed** later on 2026-10-21: employees and hours are optional in Create group) | Product owner, 2026-10-21. **Create group** (Figma 1340:160, 1352:2, 1352:175) saves the name, the employees and the work hours and break **together, in one transaction** (`POST /groups`, `CreateGroupRequest`). The ERD keeps a group's hours on the employees whose only group it is (`tblUserSchedule`; there is no group–schedule link), so step 2 needs **at least one chosen employee who is in no other group**; Continue stays disabled until then. Tolerance is 0 and there is no rounding at creation; HR changes them later with Edit work hours. Consequence: HR cannot create an empty group and fill it later. |
| D32 | Leaving a workplace (geofencing, 2026-10-31) | Product owner. After leaving, Jitan waits **1 hour**, the same for everyone in V1, with the day running; coming back in time changes nothing and asks nothing. After that hour Jitan asks "What happened?". Where the hour is stored is open (GAP-06, CLARIFY-04); until then it is one constant in the code. |
| D33 | Arriving at a workplace (geofencing, 2026-10-31) | Product owner. Arrival counts after **5 minutes** inside; the actual time saved is the moment of entering. Arrival on a day **with no schedule** also starts the day by itself; HR can see and correct it. |
| D34 | Answers to "What happened?" (2026-10-31) | Product owner. **Finished work:** the finish is the time they left, saved as actual and rounded as usual. **Break / personal:** the time away is not work and replaces the automatic break that day (never both); HR sees it and can correct it. **Travelling for work:** the employee enters the travel time themselves with a reason and it waits for HR (D31), because travelling is work for white collar and transport for blue collar, and the ERD holds no such setting in V1. **Other:** the employee writes a reason, it goes to HR, and the time away does not count unless HR approves. |
| D34b | How the answers are stored (2026-10-31) | Every answer stores a finish at the time they left, so the day can never lose it. A start after it (coming back) reopens the day; the minutes from a finish to the next start are time away and replace the automatic break. **Travelling / Other** add the employee's own finish time with a reason, waiting for HR (D31): approved, it closes that part of the gap. No new table or column. |
| D35 | No answer (2026-10-31) | Product owner. Jitan never guesses: the day stays open and shows as missing finish, fixed through the existing flow (D30, D31). |
| D36 | Workplaces (2026-10-31) | Product owner. A company has **one address**, shared by its blue collar employees (workplace) and white collar employees (offices). So V1 has one geofence per address and no geofence per employee group. |

**Still open**

- Projects (client/internal) and default companies: IT's ERD update (D16, D17, GAP-03).
  How a project switch (D19) is stored depends on it.
- Terminals and visitors (D18): GAP-09, GAP-10.
- Language codes for languages other than English (English is built in): decided when
  they are added.
- Access roles: HR and Admin have the same rights in V1; more roles later (CLARIFY-10).
- The configuration tables in the 2026-10-12 `ERD.jpg` are not in IT's creation script
  (2026-10-13).

**Figma changes these decisions need** (Figma follows the ERD): "Policy" becomes
"Schedule"; remove "Schedule for a later date" (D12); remove the Exceptions screen and show
problems in Time records (D14); add a reason field to the employee's manual registration
(D5, D6); add a company/project choice to registration, defaulted (D16, once IT's ERD
update exists). The halfway setting is removed; HR chooses "favours the company" or "favours the employee" instead (D11a).

## The tables involved

| Table | What it holds |
|---|---|
| `tblScheduleType` | Work – start, Work – finish, Break (D10, D13) |
| `tblSchedule` | One period on one weekday: type, start/stop hour and minute, `scheduleMarginMin` (tolerance, D11b), Active/MFD. Global: no company |
| `tblDays` | Weekdays |
| `tblUserSchedule` | Employee ↔ schedule, Active/MFD; filled per group (D2) |
| `tblRoundingRule` | `roundingRuleValueInMin` (grid, D11a), `roundingRuleRoundUp` (1 = round up, 0 = round down, D11a), Active/MFD |
| `tblScheduleRoundingRule` | Schedule ↔ rounding rule, Active/MFD |
| `tblTimeReg` | One row per time: actual, rounded or corrected (D4–D8), user, address (NULL for a manual entry without a location), type, UTC timestamp (D9), manual flag, reason, when modified, Active/MFD |
| `tblTimeRegType` | The 10 registration types (D5b) |
| `tblEventLog` | Audit of every change (actor, target, `timeRegID`, `scheduleID`, …) |

## Requirement by requirement

| # | Requirement | How it is stored | Status |
|---|---|---|---|
| R1 | Rounding grid of 15, 30 or 60 minutes | `roundingRuleValueInMin` (D11a) | **Decided** |
| R1b | Separate start and finish rounding | "Work – start" / "Work – finish" schedule rows, each with its rule (D10) | **Decided** |
| R1c | Halfway rounding | Dropped: rounding is up or down (D11a) | **Dropped** |
| R2 | Actual time preserved | "… – actual – …" row, never changed (D4) | **Decided** |
| R3 | Rounded time calculated automatically | `RoundingCalculator` (built) writes the "… – rounded" row (D4) | **Decided**; calculator built, storage not built |
| R4 | Tolerance separate from rounding | `scheduleMarginMin`, inclusive (D11b) | **Decided** |
| R5 | Same rules for geofence, QR and manual | The rule comes from the schedule, not the method (D5, D7) | **Decided** |
| R6 | Approved records never change | Rounded time is stored, not recalculated (D4) | **Decided** |
| R7 | HR manages schedule types, schedules, rounding rules | Existing tables, soft delete, audited | **Decided** |
| R8 | Configurable breaks per group | Break schedule rows per group (D2, D13) | **Decided** |
| R9 | HR corrections with reason, original kept, audited | D6–D8 | **Decided** |
| R10 | Fixing a day resolves its problem | Problems are calculated (D14) | **Decided** |
| R11 | Policy from a future date | Not in the MVP (D12) | **Dropped for the MVP** |
| R12 | Company and project per registration | Employee's choice or defaults (D16) | **Waits for IT's ERD update** |

## Further findings

1. **What rounds.** Only the first start and last finish of a work session round, not
   every event (a workplace change mid-session is not a boundary, roadmap §15).
2. **Multi-company employees:** schedules have no company; an employee's schedules apply
   in every company. A registration's company comes from D16.
3. **Time zone:** Belgium only for now (D9). A workplace outside Belgium would need its
   time zone stored somewhere: a question for IT then.

## What can be built now

- **Done:** `RoundingCalculator` and `RoundingPolicy` (pure, tested).
- **Next, with no open question** (the rounding calculator, built for nearest rounding, is changed to up/down rounding with phase 2, D11a): schedule types, schedules and rounding rules for HR
  (D2, D10–D13); registrations stored as actual + rounded rows (D4–D9); HR corrections
  and the employee's manual registration with reason (D5–D8); problems in Time records
  (D14). Each still goes slice by slice, with its Figma screens updated first.
- **Waits:** company/project on registrations (D16, IT's ERD update); access-role
  permissions (CLARIFY-10/11).
