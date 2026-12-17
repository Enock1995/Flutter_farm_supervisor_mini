# Task reminders

## What it does
Every open task in the **Farm Calendar** gets a reminder on its date (default 7:00 am). High-priority tasks also get a reminder
the evening before (6 pm). Completing or deleting a task removes its reminder. Settings are in **Profile > Task reminders**
(on/off, time, evening-before, and a "Send a test reminder" button).

To get a vaccination or spray reminder, add a task for it in the calendar (category Livestock, Spraying, ...).

## How it works
- Reminders are scheduled on the phone. Nothing is sent to a server.
- Android 13+ asks the farmer for permission once; the app explains why first. If they say no, Profile shows how to turn it on.
- They survive a phone restart.
- Only the next 60 days (and at most 120 reminders) are scheduled. Opening the app refreshes them.
- Logging out or deleting the account removes that user's reminders.
- They are "inexact": Android may deliver a reminder a few minutes late to save battery. This avoids the special exact-alarm permission,
  which Google Play restricts.

## Test it
1. Install, log in, open Profile > Task reminders, tap **Send a test reminder** (a notification should appear).
2. In Profile set "Remind me at" to about 3 minutes from now.
3. Add a calendar task for TODAY. Wait: you should get the reminder.
4. Complete the task before the time on a second task: no reminder should appear.
5. Restart the phone with a task scheduled for later today: the reminder should still appear.

## Known limits
- Some phone brands (Tecno, Infinix, itel, Xiaomi) have aggressive battery managers that can block reminders if the app is
  force-stopped or "battery optimised". Tell users: do not force-stop the app, and allow notifications / auto-start for AgricAssist ZW.
- Smart suggestions in the calendar are not reminded (they are regenerated each time). Only tasks the farmer saves are.
- A task whose reminder time has already passed today gets no reminder for today.
