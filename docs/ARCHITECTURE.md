# Giorga - Prediction & Rewards App Architecture

## Table of Contents
1. [Executive Summary](#executive-summary)
2. [High-Level Architecture](#high-level-architecture)
3. [Database Schema](#database-schema)
4. [API Contracts](#api-contracts)
5. [Slot System Design](#slot-system-design)
6. [Flame vs WebView Decision](#flame-vs-webview-decision)
7. [MVP Roadmap](#mvp-roadmap)
8. [Legal Risk Analysis](#legal-risk-analysis)

---

## Executive Summary

**Giorga** is a free-to-play prediction and rewards application combining:
- Daily football match predictions (up to 10 matches/day)
- Free slot game with limited daily spins
- Points-based reward system (no real money)

**Key Constraints:**
- One ticket per user per day (no accumulation)
- 20 free spins per day
- Points redeemable for merch/gift cards (not cash)
- Client-side deterministic slot outcomes (acceptable for F2P)

---

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              CLIENT LAYER                                    │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │                     Flutter Mobile App (iOS/Android)                  │   │
│  ├──────────────────────────────────────────────────────────────────────┤   │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  │   │
│  │  │   Auth UI   │  │ Predictions │  │  Slot Game  │  │ Leaderboard │  │   │
│  │  │   Module    │  │   Module    │  │   (Flame)   │  │   Module    │  │   │
│  │  └─────────────┘  └─────────────┘  └─────────────┘  └─────────────┘  │   │
│  │                                                                       │   │
│  │  ┌───────────────────────────────────────────────────────────────┐   │   │
│  │  │              State Management (Riverpod / Bloc)                │   │   │
│  │  └───────────────────────────────────────────────────────────────┘   │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
                                      │
                                      │ HTTPS/WSS
                                      ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                              BACKEND LAYER                                   │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌─────────────────────────────────────────────────────────────────────┐    │
│  │                        Firebase Services                             │    │
│  ├─────────────────────────────────────────────────────────────────────┤    │
│  │                                                                       │    │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐                   │    │
│  │  │  Firebase   │  │  Firestore  │  │   Cloud     │                   │    │
│  │  │    Auth     │  │  Database   │  │  Functions  │                   │    │
│  │  └─────────────┘  └─────────────┘  └─────────────┘                   │    │
│  │                                                                       │    │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐                   │    │
│  │  │   Cloud     │  │  Firebase   │  │   Remote    │                   │    │
│  │  │  Scheduler  │  │   Storage   │  │   Config    │                   │    │
│  │  └─────────────┘  └─────────────┘  └─────────────┘                   │    │
│  │                                                                       │    │
│  └─────────────────────────────────────────────────────────────────────┘    │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
                                      │
                                      │ HTTPS
                                      ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                           EXTERNAL SERVICES                                  │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌─────────────────────────┐        ┌─────────────────────────┐             │
│  │   Football-Data.org    │        │    API-Football         │             │
│  │   (Primary - Free)     │        │   (Backup - RapidAPI)   │             │
│  │                        │        │                         │             │
│  │  • Daily fixtures      │        │  • Fallback source      │             │
│  │  • Match results       │        │  • Additional leagues   │             │
│  │  • Team data           │        │                         │             │
│  └─────────────────────────┘        └─────────────────────────┘             │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

### Component Responsibilities

| Component | Responsibility |
|-----------|----------------|
| **Flutter App** | UI, local state, slot game rendering, offline caching |
| **Firebase Auth** | User authentication (email, Google, Apple) |
| **Firestore** | Real-time data sync, user profiles, tickets, leaderboards |
| **Cloud Functions** | API endpoints, business logic, ticket settlement |
| **Cloud Scheduler** | Cron jobs for fixture fetching, result settlement |
| **Remote Config** | Feature flags, slot configuration, daily limits |
| **Football APIs** | External match data source |

### Data Flow Diagrams

#### 1. Daily Fixture Flow
```
┌──────────────┐     ┌──────────────┐     ┌──────────────┐     ┌──────────────┐
│   Cloud      │────▶│   Cloud      │────▶│  Football    │────▶│  Firestore   │
│  Scheduler   │     │  Function    │     │    API       │     │  (fixtures)  │
│  (6AM UTC)   │     │ fetchFixtures│     │              │     │              │
└──────────────┘     └──────────────┘     └──────────────┘     └──────────────┘
                                                                      │
                                                                      ▼
                     ┌──────────────┐     ┌──────────────┐     ┌──────────────┐
                     │    Admin     │────▶│   Cloud      │────▶│   Active     │
                     │   Console    │     │  Function    │     │   Matches    │
                     │              │     │ selectMatch  │     │  (max 10)    │
                     └──────────────┘     └──────────────┘     └──────────────┘
```

#### 2. Ticket Submission Flow
```
┌──────────────┐     ┌──────────────┐     ┌──────────────┐     ┌──────────────┐
│   Flutter    │────▶│   Cloud      │────▶│  Validation  │────▶│  Firestore   │
│    App       │     │  Function    │     │  • 1 ticket  │     │  (tickets)   │
│              │     │ submitTicket │     │  • Match open│     │              │
└──────────────┘     └──────────────┘     │  • User auth │     └──────────────┘
                                          └──────────────┘
```

#### 3. Settlement Flow
```
┌──────────────┐     ┌──────────────┐     ┌──────────────┐
│   Cloud      │────▶│   Cloud      │────▶│  Football    │
│  Scheduler   │     │  Function    │     │    API       │
│ (every 30m)  │     │ settleTickets│     │  (results)   │
└──────────────┘     └──────────────┘     └──────────────┘
                            │
                            ▼
┌──────────────┐     ┌──────────────┐     ┌──────────────┐
│ Leaderboard  │◀────│   Points     │◀────│   Match      │
│   Update     │     │  Calculation │     │   Results    │
└──────────────┘     └──────────────┘     └──────────────┘
```

---

## Database Schema

### Firestore Collections

```
firestore/
├── users/
│   └── {userId}
│       ├── profile (subcollection)
│       └── transactions (subcollection)
├── matches/
│   └── {matchId}
├── activeMatches/
│   └── {date_YYYYMMDD}
├── tickets/
│   └── {ticketId}
├── leaderboards/
│   └── {period_type}
├── slotSessions/
│   └── {sessionId}
├── rewards/
│   └── {rewardId}
└── config/
    └── app
```

### Document Schemas

#### users/{userId}
```typescript
interface User {
  id: string;                    // Firebase Auth UID
  email: string;
  displayName: string;
  avatarUrl: string | null;

  // Points & Stats
  totalPoints: number;           // Lifetime points
  availablePoints: number;       // Spendable points
  footballPoints: number;        // Points from predictions
  slotPoints: number;            // Points from slots

  // Daily Limits (reset at midnight UTC)
  dailyTicketUsed: boolean;
  dailySpinsRemaining: number;   // Default: 20
  lastActiveDate: string;        // YYYY-MM-DD format

  // Metadata
  createdAt: Timestamp;
  updatedAt: Timestamp;
  isAdmin: boolean;
  isBanned: boolean;

  // Stats
  stats: {
    totalPredictions: number;
    correctPredictions: number;
    totalSpins: number;
    biggestSlotWin: number;
    currentStreak: number;       // Consecutive correct days
    bestStreak: number;
  };
}
```

#### users/{userId}/transactions/{transactionId}
```typescript
interface Transaction {
  id: string;
  type: 'FOOTBALL_WIN' | 'SLOT_WIN' | 'BONUS_SPIN' | 'REWARD_REDEMPTION' | 'ADMIN_GRANT';
  amount: number;                // Positive for credit, negative for debit
  balance: number;               // Balance after transaction
  description: string;
  referenceId: string | null;    // ticketId, sessionId, or rewardId
  createdAt: Timestamp;
}
```

#### matches/{matchId}
```typescript
interface Match {
  id: string;                    // External API match ID

  // Teams
  homeTeam: {
    id: string;
    name: string;
    logo: string;
  };
  awayTeam: {
    id: string;
    name: string;
    logo: string;
  };

  // Competition
  league: {
    id: string;
    name: string;
    country: string;
    logo: string;
  };

  // Schedule
  kickoffTime: Timestamp;
  date: string;                  // YYYY-MM-DD

  // Status
  status: 'SCHEDULED' | 'LIVE' | 'FINISHED' | 'POSTPONED' | 'CANCELLED';

  // Result (null until finished)
  result: {
    homeScore: number;
    awayScore: number;
    winner: '1' | 'X' | '2';     // 1=Home, X=Draw, 2=Away
  } | null;

  // Metadata
  fetchedAt: Timestamp;
  settledAt: Timestamp | null;
  source: 'football-data' | 'api-football';
}
```

#### activeMatches/{date_YYYYMMDD}
```typescript
interface ActiveMatchesDay {
  date: string;                  // YYYY-MM-DD
  matchIds: string[];            // Max 10 matches selected by admin

  // Points configuration for this day
  pointsConfig: {
    correctPrediction: number;   // Default: 100
    bonusAllCorrect: number;     // Default: 500 (if all picks correct)
  };

  // Status
  isLocked: boolean;             // True after first match kicks off
  isSettled: boolean;            // True after all matches settled

  // Admin
  selectedBy: string;            // Admin userId
  selectedAt: Timestamp;
}
```

#### tickets/{ticketId}
```typescript
interface Ticket {
  id: string;

  // Owner
  userId: string;
  userDisplayName: string;

  // Date
  date: string;                  // YYYY-MM-DD

  // Predictions (array of picks)
  picks: Array<{
    matchId: string;
    prediction: '1' | 'X' | '2'; // 1=Home, X=Draw, 2=Away

    // Denormalized for display
    homeTeam: string;
    awayTeam: string;
    kickoffTime: Timestamp;

    // Result (filled after settlement)
    result: '1' | 'X' | '2' | null;
    isCorrect: boolean | null;
  }>;

  // Status
  status: 'PENDING' | 'SETTLED' | 'CANCELLED';

  // Results (filled after settlement)
  correctCount: number | null;
  totalPicks: number;
  pointsAwarded: number | null;

  // Metadata
  submittedAt: Timestamp;
  settledAt: Timestamp | null;
}
```

#### leaderboards/{period_type}
```typescript
// period_type: 'daily_YYYYMMDD' | 'weekly_YYYYWW' | 'alltime'

interface Leaderboard {
  id: string;
  type: 'daily' | 'weekly' | 'alltime';
  period: string;                // Date or week identifier

  // Top 100 entries (denormalized for fast reads)
  entries: Array<{
    rank: number;
    userId: string;
    displayName: string;
    avatarUrl: string | null;

    footballPoints: number;
    slotPoints: number;
    totalPoints: number;         // footballPoints + (slotPoints * 0.5)
  }>;

  // Metadata
  lastUpdatedAt: Timestamp;
  totalParticipants: number;
}
```

#### slotSessions/{sessionId}
```typescript
interface SlotSession {
  id: string;
  userId: string;

  // Session data
  date: string;                  // YYYY-MM-DD
  spinsUsed: number;
  pointsWon: number;

  // Spin history (for audit/replay)
  spins: Array<{
    spinNumber: number;
    timestamp: Timestamp;
    betAmount: number;           // In points (for buy bonus)
    reels: number[][];           // Final reel positions
    winAmount: number;
    winLines: number[];          // Which lines won
    features: {
      wildCount: number;
      scatterCount: number;
      freeSpinsTriggered: boolean;
      bonusBought: boolean;
    };
  }>;

  // Metadata
  startedAt: Timestamp;
  lastSpinAt: Timestamp;
}
```

#### rewards/{rewardId}
```typescript
interface Reward {
  id: string;

  // Details
  name: string;
  description: string;
  imageUrl: string;
  category: 'MERCH' | 'GIFT_CARD' | 'IN_APP';

  // Cost
  pointsCost: number;

  // Availability
  isActive: boolean;
  stockRemaining: number | null; // null = unlimited

  // Metadata
  createdAt: Timestamp;
  updatedAt: Timestamp;
}
```

#### config/app
```typescript
interface AppConfig {
  // Slot configuration
  slot: {
    dailyFreeSpins: number;      // Default: 20
    basePointsPerSpin: number;   // Points cost for bonus buy
    rtp: number;                 // Return to player (e.g., 0.96)
    maxWinMultiplier: number;    // Max win cap
  };

  // Football configuration
  football: {
    maxMatchesPerDay: number;    // Default: 10
    pointsPerCorrect: number;    // Default: 100
    bonusAllCorrect: number;     // Default: 500
  };

  // Leaderboard
  leaderboard: {
    footballWeight: number;      // Default: 1.0
    slotWeight: number;          // Default: 0.5
  };

  // Feature flags
  features: {
    slotsEnabled: boolean;
    predictionsEnabled: boolean;
    rewardsEnabled: boolean;
  };

  // Maintenance
  maintenance: {
    isEnabled: boolean;
    message: string;
  };
}
```

### Firestore Indexes

```
// Composite indexes required:

// Tickets by user and date
tickets: userId ASC, date DESC

// Tickets pending settlement
tickets: status ASC, date ASC

// Leaderboard entries
leaderboards: type ASC, totalPoints DESC

// User transactions
users/{userId}/transactions: createdAt DESC

// Active matches by date
activeMatches: date DESC, isSettled ASC
```

### Security Rules (Firestore)

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    // Helper functions
    function isAuthenticated() {
      return request.auth != null;
    }

    function isOwner(userId) {
      return request.auth.uid == userId;
    }

    function isAdmin() {
      return isAuthenticated() &&
             get(/databases/$(database)/documents/users/$(request.auth.uid)).data.isAdmin == true;
    }

    // Users collection
    match /users/{userId} {
      allow read: if isAuthenticated();
      allow write: if isOwner(userId) || isAdmin();

      match /transactions/{transactionId} {
        allow read: if isOwner(userId);
        allow write: if false; // Only Cloud Functions
      }
    }

    // Matches - read only for users
    match /matches/{matchId} {
      allow read: if isAuthenticated();
      allow write: if isAdmin();
    }

    // Active matches
    match /activeMatches/{dateId} {
      allow read: if isAuthenticated();
      allow write: if isAdmin();
    }

    // Tickets
    match /tickets/{ticketId} {
      allow read: if isAuthenticated() &&
                    (resource.data.userId == request.auth.uid || isAdmin());
      allow create: if false; // Only via Cloud Functions
      allow update, delete: if false;
    }

    // Leaderboards - public read
    match /leaderboards/{leaderboardId} {
      allow read: if true;
      allow write: if false; // Only Cloud Functions
    }

    // Slot sessions
    match /slotSessions/{sessionId} {
      allow read: if isAuthenticated() &&
                    resource.data.userId == request.auth.uid;
      allow write: if false; // Only Cloud Functions
    }

    // Rewards catalog
    match /rewards/{rewardId} {
      allow read: if true;
      allow write: if isAdmin();
    }

    // App config
    match /config/app {
      allow read: if true;
      allow write: if isAdmin();
    }
  }
}
```

---

## API Contracts

### Cloud Functions HTTP Endpoints

All endpoints require Firebase Authentication token in header:
```
Authorization: Bearer <firebase_id_token>
```

---

### Authentication

#### POST `/auth/register`
Create new user profile after Firebase Auth signup.

**Request:**
```json
{
  "displayName": "string",
  "avatarUrl": "string | null"
}
```

**Response (201):**
```json
{
  "success": true,
  "data": {
    "userId": "string",
    "displayName": "string",
    "totalPoints": 0,
    "availablePoints": 0
  }
}
```

---

### Football Predictions

#### GET `/matches/active`
Get today's active matches for predictions.

**Query Params:**
- `date` (optional): YYYY-MM-DD, defaults to today

**Response (200):**
```json
{
  "success": true,
  "data": {
    "date": "2025-01-15",
    "isLocked": false,
    "matches": [
      {
        "matchId": "12345",
        "homeTeam": {
          "id": "33",
          "name": "Manchester United",
          "logo": "https://..."
        },
        "awayTeam": {
          "id": "34",
          "name": "Liverpool",
          "logo": "https://..."
        },
        "league": {
          "name": "Premier League",
          "country": "England",
          "logo": "https://..."
        },
        "kickoffTime": "2025-01-15T20:00:00Z",
        "status": "SCHEDULED"
      }
    ],
    "pointsConfig": {
      "correctPrediction": 100,
      "bonusAllCorrect": 500
    }
  }
}
```

#### POST `/tickets/submit`
Submit daily prediction ticket.

**Request:**
```json
{
  "date": "2025-01-15",
  "picks": [
    {
      "matchId": "12345",
      "prediction": "1"
    },
    {
      "matchId": "12346",
      "prediction": "X"
    }
  ]
}
```

**Response (201):**
```json
{
  "success": true,
  "data": {
    "ticketId": "ticket_abc123",
    "status": "PENDING",
    "totalPicks": 2,
    "submittedAt": "2025-01-15T10:30:00Z"
  }
}
```

**Error Responses:**
- `400`: Invalid picks or missing required matches
- `403`: Daily ticket already used
- `409`: Matches already locked (kicked off)

#### GET `/tickets/history`
Get user's ticket history.

**Query Params:**
- `limit`: number (default: 20, max: 100)
- `cursor`: string (pagination cursor)

**Response (200):**
```json
{
  "success": true,
  "data": {
    "tickets": [
      {
        "ticketId": "ticket_abc123",
        "date": "2025-01-15",
        "status": "SETTLED",
        "picks": [...],
        "correctCount": 8,
        "totalPicks": 10,
        "pointsAwarded": 800,
        "submittedAt": "...",
        "settledAt": "..."
      }
    ],
    "nextCursor": "string | null"
  }
}
```

#### GET `/tickets/{ticketId}`
Get specific ticket details.

**Response (200):**
```json
{
  "success": true,
  "data": {
    "ticketId": "ticket_abc123",
    "date": "2025-01-15",
    "status": "SETTLED",
    "picks": [
      {
        "matchId": "12345",
        "prediction": "1",
        "homeTeam": "Manchester United",
        "awayTeam": "Liverpool",
        "result": "1",
        "isCorrect": true
      }
    ],
    "correctCount": 8,
    "totalPicks": 10,
    "pointsAwarded": 800
  }
}
```

---

### Slot Game

#### GET `/slots/status`
Get user's current slot status.

**Response (200):**
```json
{
  "success": true,
  "data": {
    "dailySpinsRemaining": 15,
    "dailySpinsTotal": 20,
    "availablePoints": 5000,
    "todayWinnings": 250,
    "config": {
      "bonusBuyCost": 1000,
      "freeSpinsCount": 10
    }
  }
}
```

#### POST `/slots/spin`
Execute a slot spin.

**Request:**
```json
{
  "spinType": "FREE | BONUS_BUY",
  "clientSeed": "string"
}
```

**Response (200):**
```json
{
  "success": true,
  "data": {
    "spinId": "spin_xyz789",
    "reels": [
      [3, 1, 5, 2, 4],
      [1, 2, 3, 4, 5],
      [5, 4, 3, 2, 1]
    ],
    "symbols": [
      ["WILD", "CHERRY", "BELL", "SEVEN", "BAR"],
      ["CHERRY", "SEVEN", "BELL", "BAR", "SCATTER"],
      ["BELL", "BAR", "WILD", "SEVEN", "CHERRY"]
    ],
    "winAmount": 150,
    "winLines": [
      {
        "line": 1,
        "symbols": ["CHERRY", "CHERRY", "CHERRY"],
        "multiplier": 5,
        "amount": 50
      }
    ],
    "features": {
      "wildCount": 2,
      "scatterCount": 1,
      "freeSpinsTriggered": false,
      "freeSpinsRemaining": 0
    },
    "newBalance": {
      "dailySpinsRemaining": 14,
      "availablePoints": 5150,
      "todayWinnings": 400
    }
  }
}
```

**Error Responses:**
- `403`: No spins remaining
- `402`: Insufficient points for bonus buy

#### POST `/slots/claim-free-spins`
Claim triggered free spins.

**Response (200):**
```json
{
  "success": true,
  "data": {
    "freeSpinsAwarded": 10,
    "multiplier": 2
  }
}
```

---

### Leaderboards

#### GET `/leaderboards/{type}`
Get leaderboard data.

**Path Params:**
- `type`: `daily` | `weekly` | `alltime`

**Query Params:**
- `date`: YYYY-MM-DD (for daily)
- `week`: YYYY-WW (for weekly)
- `limit`: number (default: 100)

**Response (200):**
```json
{
  "success": true,
  "data": {
    "type": "daily",
    "period": "2025-01-15",
    "entries": [
      {
        "rank": 1,
        "userId": "user123",
        "displayName": "TopPredictor",
        "avatarUrl": "https://...",
        "footballPoints": 900,
        "slotPoints": 500,
        "totalPoints": 1150
      }
    ],
    "userRank": {
      "rank": 42,
      "footballPoints": 600,
      "slotPoints": 200,
      "totalPoints": 700
    },
    "totalParticipants": 1523
  }
}
```

---

### User Profile

#### GET `/users/me`
Get current user profile.

**Response (200):**
```json
{
  "success": true,
  "data": {
    "userId": "user123",
    "email": "user@example.com",
    "displayName": "Predictor123",
    "avatarUrl": "https://...",
    "totalPoints": 15000,
    "availablePoints": 12500,
    "footballPoints": 10000,
    "slotPoints": 5000,
    "stats": {
      "totalPredictions": 150,
      "correctPredictions": 95,
      "accuracy": 0.633,
      "totalSpins": 500,
      "biggestSlotWin": 2500,
      "currentStreak": 3,
      "bestStreak": 12
    },
    "dailyStatus": {
      "ticketUsed": true,
      "spinsRemaining": 8
    }
  }
}
```

#### PATCH `/users/me`
Update user profile.

**Request:**
```json
{
  "displayName": "string",
  "avatarUrl": "string | null"
}
```

---

### Rewards

#### GET `/rewards`
Get available rewards catalog.

**Response (200):**
```json
{
  "success": true,
  "data": {
    "rewards": [
      {
        "rewardId": "reward_001",
        "name": "Team Jersey",
        "description": "Official team jersey of your choice",
        "imageUrl": "https://...",
        "category": "MERCH",
        "pointsCost": 50000,
        "stockRemaining": 10
      }
    ],
    "userPoints": 12500
  }
}
```

#### POST `/rewards/{rewardId}/redeem`
Redeem a reward.

**Response (200):**
```json
{
  "success": true,
  "data": {
    "redemptionId": "redemption_xyz",
    "reward": {
      "name": "Team Jersey",
      "pointsCost": 50000
    },
    "newBalance": 2500,
    "status": "PROCESSING",
    "estimatedDelivery": "2025-01-25"
  }
}
```

---

### Admin Endpoints (Protected)

#### POST `/admin/matches/select`
Select matches for a day.

**Request:**
```json
{
  "date": "2025-01-16",
  "matchIds": ["12345", "12346", "12347"],
  "pointsConfig": {
    "correctPrediction": 100,
    "bonusAllCorrect": 500
  }
}
```

#### POST `/admin/matches/fetch`
Manually trigger fixture fetch.

#### POST `/admin/settlements/run`
Manually trigger ticket settlement.

#### POST `/admin/users/{userId}/grant-points`
Grant bonus points to user.

**Request:**
```json
{
  "amount": 1000,
  "reason": "Compensation for issue"
}
```

---

## Slot System Design

### Overview

The slot game is a simplified 5-reel, 3-row video slot inspired by modern providers (ELK/Pragmatic) but designed for free-to-play mechanics.

### Reel Configuration

```
┌─────────────────────────────────────────────────┐
│                                                  │
│   ┌─────┐  ┌─────┐  ┌─────┐  ┌─────┐  ┌─────┐  │
│   │  7  │  │ BAR │  │WILD │  │ 🍒  │  │ 🔔  │  │  Row 1
│   └─────┘  └─────┘  └─────┘  └─────┘  └─────┘  │
│   ┌─────┐  ┌─────┐  ┌─────┐  ┌─────┐  ┌─────┐  │
│   │ 🍒  │  │  7  │  │ 🍒  │  │ 🔔  │  │SCAT │  │  Row 2  ◀── Main payline
│   └─────┘  └─────┘  └─────┘  └─────┘  └─────┘  │
│   ┌─────┐  ┌─────┐  ┌─────┐  ┌─────┐  ┌─────┐  │
│   │ 🔔  │  │ 🍒  │  │ BAR │  │WILD │  │  7  │  │  Row 3
│   └─────┘  └─────┘  └─────┘  └─────┘  └─────┘  │
│                                                  │
│   Reel 1   Reel 2   Reel 3   Reel 4   Reel 5   │
│                                                  │
└─────────────────────────────────────────────────┘
```

### Symbol Table

| Symbol | ID | Name | Frequency Weight | 3-Match | 4-Match | 5-Match |
|--------|-----|------|------------------|---------|---------|---------|
| 💎 | 0 | DIAMOND | 5 | 50x | 100x | 500x |
| 7️⃣ | 1 | SEVEN | 8 | 25x | 50x | 200x |
| 🍀 | 2 | CLOVER | 12 | 15x | 30x | 100x |
| 🔔 | 3 | BELL | 15 | 10x | 20x | 75x |
| 🍒 | 4 | CHERRY | 18 | 5x | 10x | 50x |
| 🍋 | 5 | LEMON | 20 | 3x | 5x | 25x |
| 🍇 | 6 | GRAPE | 22 | 2x | 3x | 15x |
| ⭐ | 7 | WILD | 6 | - | - | 1000x |
| 🎰 | 8 | SCATTER | 4 | - | - | - |

### Special Symbols

#### WILD (⭐)
- Substitutes for ALL symbols except SCATTER
- Can appear on reels 2, 3, 4 only
- 5 WILDs in a row = 1000x jackpot (rare)
- Expands to fill entire reel during Free Spins

#### SCATTER (🎰)
- Does not need to be on payline
- 3+ anywhere triggers Free Spins:
  - 3 Scatters = 10 Free Spins
  - 4 Scatters = 15 Free Spins
  - 5 Scatters = 25 Free Spins
- During Free Spins, Scatters retrigger

### Paylines (10 lines)

```
Line 1:  [1][1][1][1][1]  (middle row)
Line 2:  [0][0][0][0][0]  (top row)
Line 3:  [2][2][2][2][2]  (bottom row)
Line 4:  [0][1][2][1][0]  (V shape)
Line 5:  [2][1][0][1][2]  (^ shape)
Line 6:  [1][0][0][0][1]  (top dip)
Line 7:  [1][2][2][2][1]  (bottom dip)
Line 8:  [0][0][1][2][2]  (diagonal down)
Line 9:  [2][2][1][0][0]  (diagonal up)
Line 10: [1][0][1][0][1]  (zigzag)
```

### Reel Strips

Each reel has a virtual strip of 100 positions with weighted symbol distribution:

```typescript
// Reel strip generation (simplified)
const REEL_STRIPS = {
  reel1: generateStrip({
    DIAMOND: 3, SEVEN: 6, CLOVER: 10, BELL: 14,
    CHERRY: 17, LEMON: 20, GRAPE: 24, WILD: 0, SCATTER: 6
  }),
  reel2: generateStrip({
    DIAMOND: 4, SEVEN: 7, CLOVER: 11, BELL: 14,
    CHERRY: 17, LEMON: 19, GRAPE: 22, WILD: 4, SCATTER: 2
  }),
  reel3: generateStrip({
    DIAMOND: 5, SEVEN: 8, CLOVER: 12, BELL: 15,
    CHERRY: 18, LEMON: 18, GRAPE: 18, WILD: 4, SCATTER: 2
  }),
  reel4: generateStrip({
    DIAMOND: 4, SEVEN: 7, CLOVER: 11, BELL: 14,
    CHERRY: 17, LEMON: 19, GRAPE: 22, WILD: 4, SCATTER: 2
  }),
  reel5: generateStrip({
    DIAMOND: 3, SEVEN: 6, CLOVER: 10, BELL: 14,
    CHERRY: 17, LEMON: 20, GRAPE: 24, WILD: 0, SCATTER: 6
  }),
};
```

### Free Spins Bonus

```
┌────────────────────────────────────────────────────────┐
│                    FREE SPINS MODE                      │
├────────────────────────────────────────────────────────┤
│                                                         │
│  Trigger: 3+ Scatter symbols anywhere                  │
│                                                         │
│  Features:                                              │
│  • Wilds expand to fill entire reel                    │
│  • 2x multiplier on all wins                           │
│  • Retrigger possible (3+ Scatters = +5 spins)         │
│  • Max 50 free spins per bonus round                   │
│                                                         │
│  Buy Bonus Option:                                      │
│  • Cost: 1000 points                                   │
│  • Instant trigger with 10 free spins                  │
│  • Same features as natural trigger                    │
│                                                         │
└────────────────────────────────────────────────────────┘
```

### RNG Implementation (Client-Side)

Since this is free-to-play, client-side deterministic RNG is acceptable:

```typescript
// Provably fair implementation using client + server seed
class SlotRNG {
  private seed: string;

  constructor(serverSeed: string, clientSeed: string, nonce: number) {
    // Combine seeds for deterministic but unpredictable results
    this.seed = sha256(`${serverSeed}:${clientSeed}:${nonce}`);
  }

  // Generate number 0-99 for each reel position
  generateReelPosition(reelIndex: number): number {
    const hash = sha256(`${this.seed}:reel:${reelIndex}`);
    return parseInt(hash.substring(0, 8), 16) % 100;
  }

  // Get final reel result
  spin(): number[][] {
    const result: number[][] = [];

    for (let reel = 0; reel < 5; reel++) {
      const position = this.generateReelPosition(reel);
      const strip = REEL_STRIPS[`reel${reel + 1}`];

      // Get 3 visible symbols (position, position+1, position+2)
      result.push([
        strip[position % 100],
        strip[(position + 1) % 100],
        strip[(position + 2) % 100],
      ]);
    }

    return result;
  }
}
```

### Win Calculation

```typescript
interface WinResult {
  totalWin: number;
  winLines: WinLine[];
  features: {
    scatterCount: number;
    freeSpinsTriggered: boolean;
    freeSpinsAwarded: number;
  };
}

function calculateWin(reels: number[][], baseBet: number = 10): WinResult {
  const winLines: WinLine[] = [];
  let scatterCount = 0;

  // Count scatters (anywhere on reels)
  for (let reel = 0; reel < 5; reel++) {
    for (let row = 0; row < 3; row++) {
      if (reels[reel][row] === SYMBOLS.SCATTER) {
        scatterCount++;
      }
    }
  }

  // Check each payline
  for (let lineIndex = 0; lineIndex < PAYLINES.length; lineIndex++) {
    const line = PAYLINES[lineIndex];
    const symbols = line.map((row, reel) => reels[reel][row]);

    const winLine = evaluatePayline(symbols, lineIndex, baseBet);
    if (winLine) {
      winLines.push(winLine);
    }
  }

  // Calculate free spins trigger
  const freeSpinsAwarded = scatterCount >= 3
    ? FREE_SPINS_TABLE[scatterCount]
    : 0;

  return {
    totalWin: winLines.reduce((sum, wl) => sum + wl.amount, 0),
    winLines,
    features: {
      scatterCount,
      freeSpinsTriggered: freeSpinsAwarded > 0,
      freeSpinsAwarded,
    },
  };
}
```

### Points Economy

```
┌─────────────────────────────────────────────────────────┐
│                   POINTS FLOW                            │
├─────────────────────────────────────────────────────────┤
│                                                          │
│  EARNING POINTS:                                         │
│  ┌─────────────────────────────────────────────┐        │
│  │ Football correct prediction    → +100 pts   │        │
│  │ All predictions correct (day)  → +500 bonus │        │
│  │ Slot win (per spin)           → 0-5000 pts  │        │
│  │ Daily login bonus             → +50 pts     │        │
│  │ Streak bonus (7 days)         → +200 pts    │        │
│  └─────────────────────────────────────────────┘        │
│                                                          │
│  SPENDING POINTS:                                        │
│  ┌─────────────────────────────────────────────┐        │
│  │ Buy Bonus (Free Spins)        → -1000 pts   │        │
│  │ Redeem Rewards (varies)       → -X pts      │        │
│  └─────────────────────────────────────────────┘        │
│                                                          │
│  LEADERBOARD WEIGHTING:                                  │
│  ┌─────────────────────────────────────────────┐        │
│  │ Total Score = Football × 1.0 + Slots × 0.5  │        │
│  └─────────────────────────────────────────────┘        │
│                                                          │
└─────────────────────────────────────────────────────────┘
```

---

## Flame vs WebView Decision

### Recommendation: **Flutter Flame**

### Comparison Matrix

| Criteria | Flutter Flame | WebView + PixiJS |
|----------|--------------|------------------|
| **Performance** | ⭐⭐⭐⭐⭐ Native | ⭐⭐⭐ JS overhead |
| **Integration** | ⭐⭐⭐⭐⭐ Native Flutter | ⭐⭐ Bridge complexity |
| **Bundle Size** | ⭐⭐⭐⭐ +2-3MB | ⭐⭐⭐ +5-8MB (WebView) |
| **Dev Experience** | ⭐⭐⭐⭐ Dart ecosystem | ⭐⭐⭐ Separate JS codebase |
| **Debugging** | ⭐⭐⭐⭐⭐ Flutter DevTools | ⭐⭐ Cross-platform debugging |
| **State Sharing** | ⭐⭐⭐⭐⭐ Native | ⭐⭐ postMessage bridge |
| **Animations** | ⭐⭐⭐⭐ Good | ⭐⭐⭐⭐⭐ Excellent |
| **Asset Pipeline** | ⭐⭐⭐⭐ Flutter assets | ⭐⭐⭐ Separate management |
| **Memory** | ⭐⭐⭐⭐ Efficient | ⭐⭐⭐ WebView overhead |
| **Hot Reload** | ⭐⭐⭐⭐⭐ Yes | ⭐⭐ Partial |

### Detailed Reasoning

#### Why Flame Wins for This Project

1. **Single Codebase**
   - No context switching between Dart and JavaScript
   - Shared business logic, models, and state
   - One build system, one test suite

2. **Native Performance**
   ```
   Flame: 60 FPS consistent on mid-range devices
   WebView: 45-60 FPS with potential stutters during animations
   ```

3. **Seamless State Management**
   ```dart
   // Direct Riverpod/Bloc integration
   class SlotGame extends FlameGame with HasGameRef {
     void onSpin() {
       final userState = ref.read(userProvider);
       if (userState.spinsRemaining > 0) {
         // Execute spin with direct state access
       }
     }
   }
   ```

4. **Simplified Architecture**
   ```
   Flame Approach:
   ┌────────────────────────────────────────┐
   │           Flutter App                   │
   │  ┌─────────────────────────────────┐   │
   │  │    Flame Game (slot widget)     │   │
   │  │    Direct state access          │   │
   │  │    Native gestures              │   │
   │  └─────────────────────────────────┘   │
   └────────────────────────────────────────┘

   WebView Approach:
   ┌────────────────────────────────────────┐
   │           Flutter App                   │
   │  ┌─────────────────────────────────┐   │
   │  │         WebView Bridge          │   │
   │  │    postMessage ↔ MethodChannel  │   │
   │  │  ┌───────────────────────────┐  │   │
   │  │  │    PixiJS Application    │  │   │
   │  │  │    Separate state         │  │   │
   │  │  │    JS event handlers     │  │   │
   │  │  └───────────────────────────┘  │   │
   │  └─────────────────────────────────┘   │
   └────────────────────────────────────────┘
   ```

5. **Memory Efficiency**
   - WebView adds ~30-50MB base memory
   - Flame uses existing Flutter engine

6. **Consistent UX**
   - Native touch handling
   - Proper back button behavior
   - System UI integration

#### When WebView Would Be Better

WebView + PixiJS would be preferable if:
- You had an existing web slot game to port
- You needed shader-heavy VFX (WebGL shaders)
- Your team had more JS/WebGL expertise than Dart
- Cross-platform web deployment was required

#### Flame Implementation Approach

```dart
// Simplified slot architecture
class SlotGameWidget extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GameWidget(
      game: SlotGame(),
      overlayBuilderMap: {
        'ui': (context, game) => SlotUIOverlay(game: game),
        'win': (context, game) => WinAnimationOverlay(game: game),
      },
    );
  }
}

class SlotGame extends FlameGame {
  late List<ReelComponent> reels;
  late SpinButtonComponent spinButton;

  @override
  Future<void> onLoad() async {
    // Load sprite sheets
    final symbols = await images.load('symbols.png');

    // Create reels
    for (int i = 0; i < 5; i++) {
      reels.add(ReelComponent(index: i, symbols: symbols));
      add(reels[i]);
    }

    // Add UI components
    add(spinButton);
  }

  Future<void> spin(SpinResult serverResult) async {
    // Animate all reels with staggered timing
    await Future.wait([
      for (int i = 0; i < 5; i++)
        reels[i].spinTo(
          serverResult.reels[i],
          delay: Duration(milliseconds: i * 150),
        ),
    ]);

    // Show win animations
    if (serverResult.totalWin > 0) {
      overlays.add('win');
    }
  }
}
```

---

## MVP Roadmap

### Phase 1: Foundation
**Goal:** Core infrastructure and authentication

```
┌─────────────────────────────────────────────────────────────┐
│  PHASE 1: FOUNDATION                                        │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Backend:                                                    │
│  □ Firebase project setup                                   │
│  □ Firestore database + security rules                      │
│  □ Firebase Auth (email/password)                           │
│  □ Cloud Functions boilerplate                              │
│  □ User registration/profile endpoints                      │
│                                                              │
│  Frontend:                                                   │
│  □ Flutter project setup                                    │
│  □ Navigation structure                                     │
│  □ State management (Riverpod)                              │
│  □ Auth screens (login, register)                           │
│  □ Basic home screen shell                                  │
│                                                              │
│  DevOps:                                                     │
│  □ CI/CD pipeline (GitHub Actions)                          │
│  □ Firebase environments (dev, staging, prod)               │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Phase 2: Football Predictions
**Goal:** Complete prediction system

```
┌─────────────────────────────────────────────────────────────┐
│  PHASE 2: FOOTBALL PREDICTIONS                              │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Backend:                                                    │
│  □ Football-Data.org API integration                        │
│  □ Fixture fetching Cloud Function (scheduled)              │
│  □ Match selection admin endpoint                           │
│  □ Ticket submission endpoint + validation                  │
│  □ Settlement Cloud Function (scheduled)                    │
│  □ Points calculation logic                                 │
│                                                              │
│  Frontend:                                                   │
│  □ Active matches screen                                    │
│  □ Match card component                                     │
│  □ Prediction selector (1/X/2)                              │
│  □ Ticket submission flow                                   │
│  □ Ticket history screen                                    │
│  □ Settlement results display                               │
│                                                              │
│  Admin:                                                      │
│  □ Basic admin panel (web or in-app)                        │
│  □ Match selection interface                                │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Phase 3: Slot Game
**Goal:** Fully functional slot with animations

```
┌─────────────────────────────────────────────────────────────┐
│  PHASE 3: SLOT GAME                                         │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Backend:                                                    │
│  □ Slot spin endpoint (seed generation)                     │
│  □ Daily spin limit tracking                                │
│  □ Spin result logging                                      │
│  □ Points crediting                                         │
│                                                              │
│  Frontend (Flame):                                           │
│  □ Flame game setup                                         │
│  □ Symbol sprite sheet creation                             │
│  □ Reel component with spin animation                       │
│  □ Win line highlighting                                    │
│  □ Win amount animation                                     │
│  □ Sound effects integration                                │
│  □ Free spins bonus mode                                    │
│  □ Buy bonus flow                                           │
│                                                              │
│  Polish:                                                     │
│  □ Particle effects                                         │
│  □ Screen shake on big wins                                 │
│  □ Ambient animations                                       │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Phase 4: Leaderboards & Social
**Goal:** Competitive features

```
┌─────────────────────────────────────────────────────────────┐
│  PHASE 4: LEADERBOARDS & SOCIAL                             │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Backend:                                                    │
│  □ Leaderboard aggregation functions                        │
│  □ Daily/weekly/all-time calculations                       │
│  □ Ranking algorithm with weighting                         │
│  □ Scheduled leaderboard updates                            │
│                                                              │
│  Frontend:                                                   │
│  □ Leaderboard screen                                       │
│  □ Tab switcher (daily/weekly/all-time)                     │
│  □ User rank display                                        │
│  □ Profile cards for other users                            │
│  □ Pull-to-refresh                                          │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Phase 5: Rewards & Polish
**Goal:** Monetization-ready and polished

```
┌─────────────────────────────────────────────────────────────┐
│  PHASE 5: REWARDS & POLISH                                  │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Backend:                                                    │
│  □ Rewards catalog management                               │
│  □ Redemption endpoint                                      │
│  □ Inventory tracking                                       │
│  □ Redemption fulfillment workflow                          │
│                                                              │
│  Frontend:                                                   │
│  □ Rewards catalog screen                                   │
│  □ Reward detail view                                       │
│  □ Redemption flow                                          │
│  □ Order history                                            │
│                                                              │
│  Polish:                                                     │
│  □ Onboarding flow                                          │
│  □ Push notifications                                       │
│  □ Offline support                                          │
│  □ Analytics integration                                    │
│  □ Crash reporting                                          │
│  □ Performance optimization                                 │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Phase 6: Launch Preparation
**Goal:** Store-ready application

```
┌─────────────────────────────────────────────────────────────┐
│  PHASE 6: LAUNCH PREPARATION                                │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Compliance:                                                 │
│  □ Privacy policy                                           │
│  □ Terms of service                                         │
│  □ Age verification (if required)                           │
│  □ GDPR compliance                                          │
│                                                              │
│  Store:                                                      │
│  □ App store assets (screenshots, video)                    │
│  □ Store listing optimization                               │
│  □ Beta testing (TestFlight, Internal Track)                │
│  □ Review submission                                        │
│                                                              │
│  Operations:                                                 │
│  □ Monitoring dashboards                                    │
│  □ Alerting setup                                           │
│  □ Support workflow                                         │
│  □ Content moderation plan                                  │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

---

## Legal Risk Analysis

### Why This Is NOT Gambling

This application is structured to avoid classification as gambling under most jurisdictions. Here's the detailed analysis:

### The Three Elements of Gambling

For an activity to be legally classified as gambling, it typically requires ALL THREE elements:

| Element | Traditional Gambling | Giorga App |
|---------|---------------------|------------|
| **1. Consideration** | Real money wagered | ❌ No money involved |
| **2. Chance** | Random outcome | ✅ Present (slots) |
| **3. Prize** | Monetary reward | ❌ No cash prizes |

**Giorga fails the gambling test on TWO elements** - no consideration (money in) and no monetary prizes (money out).

### Detailed Risk Analysis

#### 1. NO MONETARY CONSIDERATION

```
┌─────────────────────────────────────────────────────────────┐
│                    CONSIDERATION ANALYSIS                    │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ✅ SAFE: Free-to-play model                                │
│     • No purchase required to play                          │
│     • Daily spins are FREE (20/day)                         │
│     • Predictions are FREE (1 ticket/day)                   │
│     • No "pay to win" mechanics                             │
│                                                              │
│  ✅ SAFE: Points-only economy                               │
│     • Points have NO cash value                             │
│     • Points cannot be purchased with money                 │
│     • Points cannot be transferred between users            │
│     • Points cannot be cashed out                           │
│                                                              │
│  ⚠️  CAUTION: Bonus Buy feature                             │
│     • Uses EARNED points only (not purchased)               │
│     • Clearly labeled as "for entertainment"                │
│     • Document that points have no monetary value           │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

#### 2. NO MONETARY PRIZES

```
┌─────────────────────────────────────────────────────────────┐
│                      PRIZE ANALYSIS                          │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ✅ SAFE: Points-based rewards                              │
│     • Winners receive POINTS, not cash                      │
│     • Points are entertainment currency only                │
│                                                              │
│  ⚠️  MODERATE RISK: Physical rewards (merch)                │
│     • Merch has tangible value                              │
│     • MITIGATION: High point thresholds                     │
│     • MITIGATION: Branded/custom items (low resale value)   │
│     • MITIGATION: "Prize" vs "Reward" language              │
│                                                              │
│  ⚠️  HIGHER RISK: Gift cards                                │
│     • Direct monetary equivalent                            │
│     • MITIGATION: Low denominations only ($5-25)            │
│     • MITIGATION: High point requirements (100K+)           │
│     • MITIGATION: Limited redemption frequency              │
│     • CONSIDER: Remove from initial launch                  │
│                                                              │
│  ❌ NEVER: Cash prizes                                       │
│     • Would convert to gambling                             │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Jurisdiction-Specific Considerations

#### United States
- **Federal**: No federal law prohibits free-to-play games
- **State**: Some states (WA, UT) have stricter definitions
- **Recommendation**: Include state-by-state geo-blocking capability

#### European Union
- **GDPR**: Data protection compliance required
- **Country-specific**: Belgium, Netherlands have strict rules
- **Recommendation**: Legal review for each target market

#### United Kingdom
- **Gambling Commission**: May scrutinize slot-style games
- **Social Gaming**: Generally permitted without real prizes
- **Recommendation**: Clearly differentiate from real gambling

### Protective Measures to Implement

```
┌─────────────────────────────────────────────────────────────┐
│                  LEGAL SAFEGUARDS                            │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  1. CLEAR DISCLAIMERS                                       │
│     □ "This is a FREE game with NO real money gambling"     │
│     □ "Points have NO cash value"                           │
│     □ "Rewards are for entertainment purposes only"         │
│     □ Display on app load and in-game                       │
│                                                              │
│  2. TERMS OF SERVICE                                        │
│     □ Explicitly state non-gambling nature                  │
│     □ Prohibit point selling/trading                        │
│     □ Reserve right to modify/delete points                 │
│     □ No guarantee of reward availability                   │
│                                                              │
│  3. TECHNICAL CONTROLS                                      │
│     □ No real money integration (no IAP for gameplay)       │
│     □ No point-to-cash conversion                           │
│     □ No user-to-user point transfers                       │
│     □ Daily/weekly play limits                              │
│                                                              │
│  4. RESPONSIBLE GAMING                                      │
│     □ Session time reminders                                │
│     □ Self-exclusion option                                 │
│     □ Links to problem gambling resources                   │
│     □ "Take a break" prompts                                │
│                                                              │
│  5. AGE RESTRICTIONS                                        │
│     □ 18+ age gate (conservative approach)                  │
│     □ Age verification at registration                      │
│     □ Store listing as 17+ / PEGI 18                        │
│                                                              │
│  6. AUDIT TRAIL                                             │
│     □ Log all point transactions                            │
│     □ Log all reward redemptions                            │
│     □ Maintain records for regulatory inquiry               │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### App Store Compliance

#### Apple App Store
- **Guideline 5.3.3**: Contests must be free to enter
- **Guideline 5.3.4**: Gambling apps require licensing
- **Giorga Status**: ✅ Compliant as free-to-play entertainment

#### Google Play Store
- **Gambling Policy**: Real-money gambling requires approval
- **Simulated Gambling**: Allowed with age rating
- **Giorga Status**: ✅ Compliant as simulated gambling (18+)

### Recommended Legal Actions

1. **Pre-Launch Legal Review**
   - Engage gaming/entertainment lawyer
   - Review in primary target markets
   - Document compliance rationale

2. **Ongoing Compliance**
   - Monitor regulatory changes
   - Maintain clear audit logs
   - Regular policy review

3. **Risk Mitigation**
   - Start with merch-only rewards (no gift cards)
   - Add gift cards only after legal review
   - Build geo-blocking infrastructure early

### Summary: Legal Risk Matrix

| Risk Area | Level | Mitigation |
|-----------|-------|------------|
| Gambling Classification | LOW | No money in/out |
| App Store Rejection | LOW | Clear free-to-play model |
| Regulatory Action | LOW-MEDIUM | Disclaimers + compliance |
| Gift Card Prizes | MEDIUM | Delay or remove |
| User Lawsuits | LOW | Clear ToS |
| Reputation | LOW | Responsible gaming features |

---

## Appendix

### A. Football API Comparison

| Feature | Football-Data.org | API-Football (RapidAPI) |
|---------|------------------|------------------------|
| Free Tier | 10 calls/min | 100 calls/day |
| Coverage | Major leagues | 800+ leagues |
| Live Scores | Yes | Yes |
| Historical | Limited | Extensive |
| Reliability | High | High |
| **Recommendation** | Primary | Backup |

### B. Firebase Pricing Estimate (MVP)

| Service | Free Tier | Est. Cost at 10K MAU |
|---------|-----------|---------------------|
| Auth | 50K MAU | $0 |
| Firestore | 1GB storage | ~$10/mo |
| Functions | 2M invocations | ~$5/mo |
| Hosting | 10GB | $0 |
| **Total** | - | ~$15-25/mo |

### C. Flutter Package Recommendations

```yaml
dependencies:
  # State Management
  flutter_riverpod: ^2.4.0

  # Firebase
  firebase_core: ^2.24.0
  firebase_auth: ^4.16.0
  cloud_firestore: ^4.14.0
  cloud_functions: ^4.6.0

  # Game Engine
  flame: ^1.14.0
  flame_audio: ^2.1.0

  # UI
  flutter_animate: ^4.3.0
  cached_network_image: ^3.3.0

  # Utils
  freezed_annotation: ^2.4.0
  json_annotation: ^4.8.0

dev_dependencies:
  build_runner: ^2.4.0
  freezed: ^2.4.0
  json_serializable: ^6.7.0
```

---

*Document Version: 1.0*
*Last Updated: 2025-01-15*
*Author: Architecture Team*
