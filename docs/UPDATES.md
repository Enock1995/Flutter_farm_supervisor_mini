# Publishing updates and retiring old versions

## What users see
- **New version on Google Play:** a "New version available" box with Later / Update. Update downloads in the background and
  shows a RESTART bar when ready. "Later" hides the box for 2 days.
- **Obsolete version:** a blocking "Update required" box with one button. The app cannot be used until it is updated.

## Each time you publish an update
1. In `pubspec.yaml` raise the number after the plus: `version: 1.0.1+2` (build number 2). Build and upload the bundle to Play.
2. When the update is live on Play (not before), edit `app-config.json` on your website and upload it to
   `https://www.sect.co.zw/agricassistzw/app-config.json`:
   `{ "latest_build": 2, "min_build": 1, "message": "" }`
3. Users on older builds get the friendly update prompt.

## Making old versions obsolete (WhatsApp style)
After most users have updated (for example 3 to 4 weeks later), raise `min_build`:
`{ "latest_build": 2, "min_build": 2, "message": "Please update to keep using AgricAssist ZW." }`
Anyone on build 1 then sees the blocking screen.

It also happens automatically: if Google Play has had an update waiting for a user for more than 45 days, that user is
forced to update, even if you never edit the file.

## Safety rules built in
- Blocking only happens when Google Play confirms an update really exists for that user. A wrong number in the file cannot lock out someone who is already current.
- If the file cannot be downloaded, nothing happens (users are not blocked).
- Keep `min_build` less than or equal to `latest_build`, and never above the newest build that is live on Play.

## Testing (important)
In-app updates only work for installs that came from Google Play. They do NOT work with `flutter run` or a sideloaded APK.
1. Upload build 1 to the Internal testing track and install it from the testing link on a phone.
2. Upload build 2 to the same track and wait until it is available.
3. Open build 1: you should see the update box. Then set `min_build` to 2 in the JSON to test the blocking screen.
The Play "update priority" field can only be set through the Play Developer API, so this app uses the JSON file instead.
