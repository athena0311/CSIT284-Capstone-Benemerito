# Class Schedule: A Class Timetable and Reminder App

## Project Overview

**Problem.** Students often keep their class schedules in screenshots or printed forms, which makes it hard to see at a glance which class is next, where it is, and how much time is left.

**Intended users.** College students who follow a weekly class schedule.

**Purpose.** Class Schedule is a Flutter app that stores classes in Cloud Firestore, shows the current and next class, presents a weekly timetable, and can remind students before a class starts.

## Project Objectives

1. Keep a student's weekly class schedule in one place.
2. Show the current class, the next class, and each day's classes at a glance.
3. Let users add, edit, and delete classes, with input validation.
4. Sync schedule changes live through a cloud database.
5. Provide weekly reminders before each class on mobile devices.

## Student Information

- **Full Name:** Athena Benemerito
- **Course:** CSIT284 - G01
- **Year and Section:**  BSIT - 3 

## Features

- **Today view:** "In class now" with a progress bar, "Up next" with a countdown, and a "Done" mark on finished classes. It refreshes every 30 seconds.
- **Day and week navigation:** week selector, previous/next buttons, swipe gestures, and a "Today" shortcut.
- **Class management:** add, view, edit, and delete classes, with delete confirmation.
- **Validation:** all text fields are required, and the end time must be after the start time.
- **Weekly timetable:** Monday to Saturday grid from 7 AM to 6 PM, color-coded by subject code.
- **Class reminders:** weekly repeating notifications 5, 10, 15, or 30 minutes before class (Android/iOS; see Known Limitations).
- **Responsive layout:** two columns on screens 900 px and wider.

## Technologies Used

| Area | Technology |
|---|---|
| Language | Dart (SDK 3.13 or later) |
| Framework | Flutter (3.44 or later), Material 3 |
| Database | Cloud Firestore (`cloud_firestore` 7.2.0) |
| Backend setup | Firebase (`firebase_core` 5.2.0) |
| Notifications | `flutter_local_notifications` 23.0.4, `timezone` 0.11.2 |
| Tools | Git, GitHub, FlutterFire CLI |

## Software Design

### Layered Architecture

```mermaid
flowchart TD
    UI["Screens: Home, Class Form, Timetable"] --> R[ScheduleRepository]
    UI --> N[NotificationService]
    UI --> M[ScheduleItem model]
    R --> M
    N --> M
    R --> DB[(Cloud Firestore)]
    N --> OS[Device notifications]
```

| Folder | Responsibility |
|---|---|
| `lib/models/` | `ScheduleItem` data and time logic |
| `lib/data/` | Firestore access and sample data |
| `lib/services/` | Notification scheduling |
| `lib/screens/` | User interface and screen state (`setState`) |

### Class Diagram

```mermaid
classDiagram
    class ScheduleItem {
        +String id
        +String subject
        +String subjectCode
        +String instructor
        +String room
        +int dayOfWeek
        +String startTime
        +String endTime
        +int reminderMinutesBefore
        +fromMap(id, map) ScheduleItem
        +toMap() Map
        +startMinutes int
        +endMinutes int
        +timeRange String
        +color Color
    }
    class ScheduleRepository {
        <<singleton>>
        +watchAll() Stream
        +newId() String
        +save(item)
        +delete(id)
        +seedIfEmpty(items)
    }
    class NotificationService {
        <<singleton>>
        +init()
        +requestPermission() bool
        +scheduleWeekly(items)
        +cancelAll()
    }
    ScheduleRepository ..> ScheduleItem
    NotificationService ..> ScheduleItem
```

### Data Model

Firestore collection `schedules`, one document per class:

| Field | Type | Notes |
|---|---|---|
| `subject`, `subjectCode`, `instructor`, `room` | string | |
| `dayOfWeek` | number | 1 = Monday, 7 = Sunday |
| `startTime`, `endTime` | string | 24-hour `HH:mm` |
| `reminderMinutesBefore` | number | Defaults to 10 |

### Design Patterns

- **Repository:** `ScheduleRepository` holds all Firestore access.
- **Singleton:** the repository and notification service each have one shared instance through a private constructor.
- **Observer:** the home screen subscribes to a Firestore stream and rebuilds when data changes.
- **Factory constructor:** `ScheduleItem.fromMap` builds objects from database records.

### Object-Oriented Principles

- **Encapsulation:** database and notification objects are private fields behind public methods.
- **Abstraction:** screens call `save`, `delete`, and `watchAll` without building Firestore queries.
- **Inheritance and polymorphism:** screens and widgets extend Flutter's `StatelessWidget` or `StatefulWidget` and override `build`.
- **Single responsibility:** modeling, data access, notifications, and UI are kept in separate folders.

## Installation and Setup

**Prerequisites:** Flutter 3.44 or later, Git, and Chrome.

1. Clone the repository.
   ```bash
   git clone [repository URL]
   cd CSIT284-Capstone-Benemerito/capstone_benemerito
   ```
2. Install dependencies.
   ```bash
   flutter pub get
   ```
3. Configure the database. The repository already points to the project's Firebase instance. To use your own, create a Firebase project, enable Cloud Firestore, then run:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   Your Firestore security rules must allow reading and writing the `schedules` collection. Open rules are suitable for testing only.
4. Run the application.
   ```bash
   flutter run -d chrome
   ```

On first run, sample classes are uploaded if the collection is empty.

## Screenshots

Add images to a `screenshots/` folder in the repository root.

| Home (Today) | Weekly Timetable |
|---|---|
| ![Home](screenshots/home.png) | ![Timetable](screenshots/timetable.png) |

| Add / Edit Class | Class Details |
|---|---|
| ![Form](screenshots/form.png) | ![Details](screenshots/details.png) |

## Known Limitations

- The app supports only one section's schedule (BSIT - 3). Users cannot create or switch between schedules for other sections.
- There is no user authentication, so everyone using the same Firebase project shares one schedule.
- Android reminders are not fully configured: core library desugaring and the scheduled-notification receivers are missing. Reminders do not run on web.
- The reminder switch resets to off when the app restarts, and its label always says 10 minutes.
- The time zone is fixed to Asia/Manila, and the header is fixed to "BSIT - 3".
- Overlapping classes are not detected.
- The week selector shows Monday to Friday, and the timetable omits Sunday and hours outside 7 AM to 6 PM.
- Sample data is re-uploaded on launch if all classes have been deleted.
- The automated test is still Flutter's default counter test and does not match this app.

## Future Improvements

- Firebase Authentication with a separate schedule per user.
- Complete Android reminder setup and remember the reminder preference.
- Conflict detection for overlapping classes.
- Configurable section name and time zone.
- Full-week timetable with an adjustable time range.
- Unit and widget tests.
