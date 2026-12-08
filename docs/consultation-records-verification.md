# Consultation records — verification handoff

## Development status

Baseline `c44ebe1`; verified local pre-policy revision `73778bf` on
`feature/instructor-cancellation` passed all 35 Flutter tests. The revised
calendar-day cancellation policy and counteroffer implementation need a new
analyzer run, Flutter tests and Firebase emulator verification. Direct cancellation
requires two or more Philippine calendar days of notice. Today/tomorrow
cancellations require both participants to acknowledge an emergency.
Rescheduling retains the three-hour cutoff and requires a 10–300 character reason.
The lead confirmed instructor-only notes.

## Run on an existing Flutter development machine

From the repository root, using the branch with both patches:

```sh
flutter pub get
flutter analyze
flutter test --reporter expanded
```

Focused tests, if debugging:

```sh
flutter test test/book_consultation_screen_test.dart test/review_attachment_test.dart --reporter expanded
flutter test test/instructor_history_test.dart test/direct_instructor_cancellation_test.dart test/booking_change_test.dart --reporter expanded
firebase emulators:exec --project demo-hiraya --only auth,firestore,storage "node test/firebase_auth_emulator_test.mjs --storage"
```

The last command requires Firebase CLI, Node.js and a compatible Java runtime.
It uses local disposable fixtures, not production data. Consult README for
local account provisioning and emulator configuration. Record analyzer output
and the full failure stack for any failing test. Review any Firebase rule changes
with the lead before deploying to an authorized development project.

## Manual acceptance tests

Use disposable test users: one student, the assigned instructor, and an unrelated
instructor. Use a non-sensitive PDF/PNG/JPEG below 10 MB. For direct cancellation,
choose a confirmed appointment more than three hours in the future. Do not use
real student records or private session details in a recording.

| ID | Action | Expected result | Actual |
|---|---|---|---|
| A01 | Student enters a topic, opens picker, cancels picker | Topic retained; no attachment selected | Not run |
| A02 | Select file, remove it, submit | Booking succeeds without an attachment | Not run |
| A03 | Select valid file, book | Filename and attachment reference saved | Not run |
| A04 | Simulate failed upload, retry/remove file | Topic retained; no duplicate booking | Not run |
| A05 | Assigned instructor opens file on Android | Correct file opens in installed viewer | Not run |
| A06 | Assigned instructor downloads file on web | Correct filename and bytes downloaded | Not run |
| A07 | Student, unrelated instructor or signed-out account attempts Storage read | Access denied (not merely hidden button) | Not run |
| A08 | Revoke assigned instructor auth link in emulator/test project | Previously allowed attachment read denied | Not run |
| H01 | Confirm booking; complete with private notes | Completed status, notes document saved; slot removed from queue | Not run |
| H02 | Force close/restart actual Firebase-backed app; sign in if necessary; open History | Same topic, notes and attachment remain accessible | Not run |
| H03 | Student and unrelated instructor attempt sessionNotes read | Permission denied; no notes in student history | Not run |
| H04 | Open older completed booking without notes or attachment | Fallback displays; no crash | Not run |
| C01 | Open confirmed consultation; submit empty/short reason | Validation; booking unchanged | Not run |
| C02 | Direct cancel with valid reason; retry/double-click | Canceled; slot unlocked/out of queue; exactly one student alert | Not run |
| C03 | Student opens Bookings and Alerts | Canceled status and reason visible; alert can be marked read | Not run |
| C04 | Attempt direct cancel within cutoff or after completion | Action disabled or refused; no state changes | Not run |
| C05 | Student or unrelated instructor attempts direct cancel | Firestore denies write | Not run |
| C06 | Approve/decline existing mutual cancellation | Existing workflow continues; both participant alerts persist | Not run |

In Firebase mode, use `flutter run -d chrome` or the Android device configured by
the lead. For a UI-only rehearsal use `--dart-define=USE_MOCK=true`; mock mode
resets at process restart and cannot prove persistence or Firebase permissions.

## Remaining coordination

- Rendel's notification interface has not been supplied. Existing notifications
  are written in the same Firestore transaction as a direct cancellation and
  through the existing in-app repository flow. Do not introduce an independent
  duplicate alert or assume the external notification contract. Ask for the
  branch/API, payload, delivery responsibility and retry/deduplication behavior.
- Storage rules authorize downloads through `authProfiles` plus the saved
  booking. Firebase Storage permits two Firestore document access calls per
  request, so a third lookup of `users` would break that design. The client now
  checks the active instructor and saved booking with server reads before
  downloading, but that is not a server-side guarantee against a raw API client.
  Revoke the `authProfiles` link (or disable the account with proper token
  revocation) when access is withdrawn; coordinate any stronger server-side
  authorization redesign with the lead. Do not report `users.active=false`
  alone as revoking raw Storage access.
- Verify against the actual configured Firebase development project only with
  project lead approval. Record booking upload, completion with notes, and
  reopening History after an actual restart. Attach real analyzer/test results
  and demo evidence to the draft PR before marking it ready for review.


## Revised booking policy acceptance checks

- Confirm regular instructor cancellation at least two Philippine calendar days out.
- Confirm today/tomorrow cannot be canceled directly by either role.
- Initiate an emergency request; verify the original slot stays reserved until the other participant approves. Test decline and self-approval rejection.
- Reject a regular request that reaches the protected window before approval; decline and submit a fresh emergency request if warranted.
- Propose a reschedule; verify the original and candidate slots remain reserved. Counter with another time as the recipient; verify the old candidate is released, original retained, and acceptance required from the first proposer.
- Reject stale approval of a replaced proposal, conflicting slots, and requests after the applicable cutoff.
- Repeat on Firebase with updated rules in an emulator before deployment. Verify session notes stay instructor-only.
