# Giorga

Free-to-play prediction & rewards app with football predictions and slot games.

## Features

- **Football Predictions**: Daily match predictions (up to 10 matches/day)
- **Slot Game**: Free spins with Wild, Scatter, and Free Spins bonus
- **Leaderboards**: Daily, Weekly, and All-time rankings
- **Rewards**: Redeem points for merch and gift cards

## Tech Stack

- **Frontend**: Flutter (iOS + Android)
- **Game Engine**: Flutter Flame
- **Backend**: Firebase (Auth, Firestore, Cloud Functions)
- **Football API**: Football-Data.org

## Project Structure

```
giorga/
├── lib/
│   ├── main.dart
│   ├── core/
│   │   ├── config/          # Router, theme
│   │   └── services/        # Auth service
│   ├── features/
│   │   ├── auth/            # Login, register
│   │   ├── predictions/     # Match predictions
│   │   ├── slots/           # Slot game (Flame)
│   │   ├── leaderboard/     # Rankings
│   │   ├── rewards/         # Rewards catalog
│   │   └── profile/         # User profile
│   └── shared/
│       ├── models/          # Data models
│       ├── widgets/         # Shared widgets
│       └── providers/       # Shared providers
├── functions/               # Firebase Cloud Functions
│   └── src/
│       └── index.ts
├── firestore.rules          # Security rules
├── firestore.indexes.json   # Database indexes
└── docs/
    └── ARCHITECTURE.md      # Full architecture docs
```

## Setup

### Prerequisites

- Flutter 3.16+
- Node.js 18+
- Firebase CLI
- Football-Data.org API key (free)

### 1. Flutter Setup

```bash
flutter pub get
```

### 2. Firebase Setup

```bash
# Install Firebase CLI
npm install -g firebase-tools

# Login to Firebase
firebase login

# Create a new Firebase project or use existing
firebase projects:create giorga-app

# Initialize Firebase in the project
firebase init

# Set Football API key
firebase functions:config:set football.apikey="YOUR_API_KEY"
```

### 3. Run Locally

```bash
# Start Firebase emulators
firebase emulators:start

# Run Flutter app
flutter run
```

### 4. Deploy

```bash
# Deploy Firestore rules and indexes
firebase deploy --only firestore

# Deploy Cloud Functions
cd functions && npm run deploy

# Build and release Flutter app
flutter build apk --release
flutter build ios --release
```

## Configuration

### Football-Data.org API

1. Register at [football-data.org](https://www.football-data.org/)
2. Get your free API key
3. Set it in Firebase config:
   ```bash
   firebase functions:config:set football.apikey="YOUR_KEY"
   ```

### Environment Variables

Create `lib/core/config/env.dart`:

```dart
class Env {
  static const footballApiKey = String.fromEnvironment('FOOTBALL_API_KEY');
}
```

## Game Mechanics

### Predictions

- 1 ticket per user per day
- Up to 10 matches selected by admin
- Points awarded for correct predictions
- Bonus points for all correct

### Slots

- 20 free spins per day
- 5x3 reel grid, 10 paylines
- Wild symbol (substitutes all except Scatter)
- Scatter symbol (triggers Free Spins)
- Buy Bonus: 1000 points for 10 free spins

### Points

| Action | Points |
|--------|--------|
| Correct prediction | +100 |
| All predictions correct | +500 bonus |
| Slot wins | Variable |
| Buy Bonus | -1000 |

### Leaderboard Scoring

```
Total Score = Football Points × 1.0 + Slot Points × 0.5
```

## Legal

**This is NOT gambling.**

- No real money wagering
- No cash prizes
- Points have no monetary value
- For entertainment only

See `docs/ARCHITECTURE.md` for full legal analysis.

## License

Private - All rights reserved.
