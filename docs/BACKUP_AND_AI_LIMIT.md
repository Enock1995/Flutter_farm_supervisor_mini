# Backup / restore and the daily AI limit

## Backup and restore (Profile screen)
- **Back up:** creates `AgricAssistZW-backup-YYYY-MM-DD.agricbackup` and opens the share sheet. Save it to Google Drive,
  send it to yourself on WhatsApp, or keep it in Files.
- **Restore:** pick a backup file. The app checks that it is a real, undamaged AgricAssist ZW backup, asks you to confirm,
  replaces ALL data on the phone, then closes. Open the app again and log in.
- If copying fails halfway, the previous data is put back automatically. A safety copy `...before_restore` is also kept
  next to the database.
- Not included: photos (photo diary). They are separate files on the phone.
- A backup contains every account on the phone, including password hashes. Tell users to keep it private.
- A backup from a newer app version cannot be restored into an older app.

Test it: make a backup, add a record, restore the backup, and confirm the new record is gone. Also test restoring on a second phone.

## Daily AI limit
- Each phone can use 20 AI answers per day by default (diagnosis, yield, chat, weather and irrigation advice each count one).
- Only successful answers count. At midnight the count resets.
- Change it at build time: `--dart-define=AI_DAILY_LIMIT=30` (or add `"AI_DAILY_LIMIT": "30"` to env.json).
- Sizing: if the free quota allows N requests per day for your whole project, then about N / limit phones can hit their limit before the project runs out. Check the current free limits in Google AI Studio.
