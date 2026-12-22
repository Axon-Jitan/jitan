# Jitan 0.0.2: installing the update

Hi Chef Kevin,

Here is Jitan 0.0.2, the update for `agapp05`. Everything you need is in this guide. It
should take about ten minutes, and you don't have to change any settings.

## 1. What this is

Jitan 0.0.2 replaces 0.0.1 on `agapp05` (`https://10.1.101.65:8080`), connected to the
development database `jitandev`. **Nothing changes on your side:** no new settings in
`/etc/jitan/app.env`, no change to the database structure, and the certificates stay as
they are.

## 2. What's in the zip

| File | What it is |
|---|---|
| `jitan-server` | The API with the HR website built in (Linux x64). |
| `jitan-first-hr` | Sets up the first HR person (Linux x64). |
| `jitan-employee.apk` | The employee app for the tablet. |
| `install.sh` | Installs the two programs into your existing `jitan` service. |
| `SHA256SUMS` | Checksums of the files above. |
| `IT_INSTALL_GUIDE.md` | This guide. |

Extract the zip into a folder **outside** `/opt/jitan`, for example your home folder.

## 3. Install

In the extracted folder:

```sh
sudo sh install.sh
```

The script:

1. checks the files against `SHA256SUMS`, and stops if one is damaged;
2. checks that the `svc.dart` account, `/etc/jitan/app.env` and the `jitan` service exist;
3. copies the current programs into a backup folder, `/opt/jitan/backup.XXXXXX`;
4. stops the service, puts the new programs in `/opt/jitan`, and starts it again;
5. starts the first-HR setup (section 5).

**If an HR person is already set up, press Ctrl+C at "Employee code".** That leaves
everything as it is; the update is already done by then.

## 4. Check that it works

```sh
curl -k https://10.1.101.65:8080/health/ready
# {"status":"ok","database":"reachable"}
```

Then open `https://10.1.101.65:8080/` in a browser and sign in. The browser warns about
the certificate until it is trusted on that computer (the certificate is your own,
self-signed).

## 5. The first HR person (only if not done yet)

`install.sh` starts this for you. To run it again later:

```sh
cd /opt/jitan
sudo -u svc.dart ./jitan-first-hr
```

With the HR person beside you, enter their employee code, first name and last name. They
choose the access group if there is more than one, and then type their own password,
which isn't shown. On an empty database the tool creates the HR access group and the
module itself. It does everything together or nothing, writes each step to the audit
log, and never overwrites an account that already has a password.

After that, the HR person signs in on the website and sets up everyone else from there.

## 6. The tablet

Install `jitan-employee.apk` over the old app. It keeps the tablet's sign-in.

The app accepts only your `agapp05` certificate, and only from `10.1.101.65`. **If you
replace that certificate, tell us first**, or the app will refuse the server until we
send a new one.

## 7. What's new

- **HR website:**
  - a Dashboard: who is working now, the period, the company;
  - Time records, with each day's detail and corrections;
  - Reports, with kilometres;
  - Projects, Locations with a map, and Terminals.
- **Terminals** use your tables `tblDevice`, `tblDeviceType` and `tblUserDevice`. A
  terminal is a `tblDevice` row, and its tablet signs in as a kiosk user
  (`userKioskMode = 1`) that belongs to no company.
- **Employee app:** redesigned, and on a tablet it uses the whole screen.

## 8. Known limits

- Automatic registration (the phone notices arriving at a place) and trips still need
  testing on a real Android phone. Registering in the app, on the website and at
  terminals works.
- The app still shows the standard Flutter icon and start screen. Jitan's own will come
  in the next version.

## 9. What Jitan writes in `jitandev`

Employees, time registrations, group and schedule changes, and an audit row in
`tblEventLog` for each change.

The first time an HR person opens the website, Jitan also adds the names it needs to six
fixed lists: `tblTimeRegType`, `tblScheduleType`, `tblDays`, `tblLocationType`,
`tblDeviceType` and `tblEventType`.

It never changes the database structure and never deletes rows.

## 10. If something goes wrong

- **The service doesn't stay running.** `install.sh` says so, and names the backup
  folder. To see why:

  ```sh
  sudo journalctl -u jitan -n 50
  ```

  The log names a missing or wrong setting, never its value.
- **To go back to 0.0.1:**

  ```sh
  sudo systemctl stop jitan
  sudo cp -p /opt/jitan/backup.XXXXXX/jitan-server /opt/jitan/backup.XXXXXX/jitan-first-hr /opt/jitan/
  sudo systemctl start jitan
  ```

  Use the folder name `install.sh` printed. The data written by 0.0.2 stays in the
  database.
- **`/health/ready` says the database isn't reachable.** The database's certificate or
  password has probably changed. Nothing in this update touches them.

## 11. Questions for you

1. Is `B6:CB:0A:74:…:83:BF:C4` still the fingerprint of your `agapp05.crt`? It's what the
   server shows today, 22 December. To check:

   ```sh
   openssl x509 -in /etc/jitan/tls/agapp05.crt -noout -fingerprint -sha256
   ```
2. Can phones reach `10.1.101.65:8080` from the office Wi-Fi? And later from outside the
   office, on mobile data?
3. Who will be the first HR person, if that isn't set up yet?

Best installations, and have a nice Christmas and a happy New Year!

Disan

---

## Reference: settings for a new server

`agapp05` already has these. Keep `/etc/jitan/app.env` as it is (`BIND_ADDRESS`, `PORT`,
`TLS_CERT`, `TLS_KEY`, `DB_*`), with these added:

```ini
JITAN_ENV=production
# At least 32 random characters; keep it secret. Changing it signs everyone out.
JITAN_SESSION_SECRET=<output of: openssl rand -base64 48>
# Both SHA-256 fingerprints of the database's TLS certificates, comma-separated.
JITAN_DB_TLS_FINGERPRINTS=<CA fingerprint>,<server certificate fingerprint>
# Optional: driving distances for trips (a Mapbox token without URL restrictions).
JITAN_MAPBOX_TOKEN=<…>
```

- **Database mode:** MySQL's `sql_mode` for Jitan's account must not contain
  `NO_BACKSLASH_ESCAPES`. Jitan refuses to start with it.
- **One process:** run a single `jitan-server`. Temporary QR codes and the sign-in limit
  are kept in its memory.
