import * as functions from "firebase-functions";
import * as admin from "firebase-admin";
import axios from "axios";

admin.initializeApp();

const db = admin.firestore();

// =============================================================================
// CONFIGURATION
// =============================================================================

const FOOTBALL_DATA_API_KEY = functions.config().football?.apikey || "";
const FOOTBALL_DATA_BASE_URL = "https://api.football-data.org/v4";

const POINTS_CONFIG = {
  correctPrediction: 100,
  bonusAllCorrect: 500,
};

// =============================================================================
// SCHEDULED FUNCTIONS
// =============================================================================

/**
 * Fetch daily fixtures from Football-Data.org
 * Runs at 6:00 AM UTC every day
 */
export const fetchDailyFixtures = functions.pubsub
  .schedule("0 6 * * *")
  .timeZone("UTC")
  .onRun(async () => {
    const today = new Date().toISOString().split("T")[0];

    try {
      // Fetch matches from Football-Data.org (free tier supports major leagues)
      const response = await axios.get(
        `${FOOTBALL_DATA_BASE_URL}/matches`,
        {
          headers: {
            "X-Auth-Token": FOOTBALL_DATA_API_KEY,
          },
          params: {
            dateFrom: today,
            dateTo: today,
          },
        }
      );

      const matches = response.data.matches || [];
      const batch = db.batch();

      for (const match of matches) {
        const matchDoc = db.collection("matches").doc(match.id.toString());
        batch.set(matchDoc, {
          homeTeam: {
            id: match.homeTeam.id.toString(),
            name: match.homeTeam.name,
            logo: match.homeTeam.crest || "",
          },
          awayTeam: {
            id: match.awayTeam.id.toString(),
            name: match.awayTeam.name,
            logo: match.awayTeam.crest || "",
          },
          league: {
            id: match.competition.id.toString(),
            name: match.competition.name,
            country: match.area?.name || "",
            logo: match.competition.emblem || "",
          },
          kickoffTime: admin.firestore.Timestamp.fromDate(new Date(match.utcDate)),
          date: today,
          status: mapStatus(match.status),
          result: null,
          fetchedAt: admin.firestore.FieldValue.serverTimestamp(),
          settledAt: null,
          source: "football-data",
        });
      }

      await batch.commit();
      console.log(`Fetched ${matches.length} matches for ${today}`);

      return null;
    } catch (error) {
      console.error("Error fetching fixtures:", error);
      throw error;
    }
  });

/**
 * Settle tickets after matches finish
 * Runs every 30 minutes
 */
export const settleTickets = functions.pubsub
  .schedule("*/30 * * * *")
  .timeZone("UTC")
  .onRun(async () => {
    try {
      // Fetch finished match results
      await updateMatchResults();

      // Get pending tickets
      const pendingTickets = await db
        .collection("tickets")
        .where("status", "==", "PENDING")
        .get();

      if (pendingTickets.empty) {
        console.log("No pending tickets to settle");
        return null;
      }

      const batch = db.batch();
      const userUpdates: Map<string, { points: number; correct: number; total: number }> = new Map();

      for (const ticketDoc of pendingTickets.docs) {
        const ticket = ticketDoc.data();
        const picks = ticket.picks || [];

        // Check if all matches are finished
        let allFinished = true;
        let correctCount = 0;
        const updatedPicks = [];

        for (const pick of picks) {
          const matchDoc = await db.collection("matches").doc(pick.matchId).get();
          const match = matchDoc.data();

          if (!match || match.status !== "FINISHED") {
            allFinished = false;
            updatedPicks.push(pick);
            continue;
          }

          const isCorrect = match.result?.winner === pick.prediction;
          if (isCorrect) correctCount++;

          updatedPicks.push({
            ...pick,
            result: match.result?.winner,
            isCorrect,
          });
        }

        if (!allFinished) continue;

        // Calculate points
        let pointsAwarded = correctCount * POINTS_CONFIG.correctPrediction;
        if (correctCount === picks.length && picks.length > 0) {
          pointsAwarded += POINTS_CONFIG.bonusAllCorrect;
        }

        // Update ticket
        batch.update(ticketDoc.ref, {
          picks: updatedPicks,
          status: "SETTLED",
          correctCount,
          pointsAwarded,
          settledAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        // Aggregate user updates
        const userId = ticket.userId;
        const existing = userUpdates.get(userId) || { points: 0, correct: 0, total: 0 };
        userUpdates.set(userId, {
          points: existing.points + pointsAwarded,
          correct: existing.correct + correctCount,
          total: existing.total + picks.length,
        });
      }

      // Apply user updates
      for (const [userId, updates] of userUpdates) {
        const userRef = db.collection("users").doc(userId);
        batch.update(userRef, {
          availablePoints: admin.firestore.FieldValue.increment(updates.points),
          totalPoints: admin.firestore.FieldValue.increment(updates.points),
          footballPoints: admin.firestore.FieldValue.increment(updates.points),
          "stats.correctPredictions": admin.firestore.FieldValue.increment(updates.correct),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        // Record transaction
        batch.set(userRef.collection("transactions").doc(), {
          type: "FOOTBALL_WIN",
          amount: updates.points,
          description: `Prediction rewards: ${updates.correct}/${updates.total} correct`,
          referenceId: null,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      console.log(`Settled ${pendingTickets.size} tickets`);

      return null;
    } catch (error) {
      console.error("Error settling tickets:", error);
      throw error;
    }
  });

/**
 * Update leaderboards
 * Runs at midnight UTC every day
 */
export const updateLeaderboards = functions.pubsub
  .schedule("0 0 * * *")
  .timeZone("UTC")
  .onRun(async () => {
    try {
      // Get all users sorted by points
      const usersSnap = await db
        .collection("users")
        .orderBy("totalPoints", "desc")
        .limit(100)
        .get();

      const entries = usersSnap.docs.map((doc, index) => {
        const data = doc.data();
        return {
          rank: index + 1,
          userId: doc.id,
          displayName: data.displayName,
          avatarUrl: data.avatarUrl || null,
          footballPoints: data.footballPoints || 0,
          slotPoints: data.slotPoints || 0,
          totalPoints: Math.round(
            (data.footballPoints || 0) + (data.slotPoints || 0) * 0.5
          ),
        };
      });

      const now = new Date();
      const today = now.toISOString().split("T")[0].replace(/-/g, "");
      const weekNumber = Math.ceil(
        (now.getTime() - new Date(now.getFullYear(), 0, 1).getTime()) / 604800000
      );

      const batch = db.batch();

      // Daily leaderboard
      batch.set(db.collection("leaderboards").doc(`daily_${today}`), {
        type: "daily",
        period: today,
        entries,
        lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        totalParticipants: usersSnap.size,
      });

      // Weekly leaderboard
      const weekId = `weekly_${now.getFullYear()}${weekNumber.toString().padStart(2, "0")}`;
      batch.set(db.collection("leaderboards").doc(weekId), {
        type: "weekly",
        period: weekId,
        entries,
        lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        totalParticipants: usersSnap.size,
      });

      // All-time leaderboard
      batch.set(db.collection("leaderboards").doc("alltime"), {
        type: "alltime",
        period: "alltime",
        entries,
        lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        totalParticipants: usersSnap.size,
      });

      await batch.commit();
      console.log("Leaderboards updated");

      return null;
    } catch (error) {
      console.error("Error updating leaderboards:", error);
      throw error;
    }
  });

/**
 * Reset daily limits at midnight UTC
 */
export const resetDailyLimits = functions.pubsub
  .schedule("0 0 * * *")
  .timeZone("UTC")
  .onRun(async () => {
    try {
      const usersSnap = await db.collection("users").get();
      const today = new Date().toISOString().split("T")[0];

      const batch = db.batch();

      for (const userDoc of usersSnap.docs) {
        batch.update(userDoc.ref, {
          dailyTicketUsed: false,
          dailySpinsRemaining: 20,
          lastActiveDate: today,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      console.log(`Reset daily limits for ${usersSnap.size} users`);

      return null;
    } catch (error) {
      console.error("Error resetting daily limits:", error);
      throw error;
    }
  });

// =============================================================================
// ADMIN HTTP FUNCTIONS
// =============================================================================

/**
 * Select matches for a day (admin only)
 */
export const selectMatches = functions.https.onCall(async (data, context) => {
  // Verify admin
  if (!context.auth) {
    throw new functions.https.HttpsError("unauthenticated", "Must be logged in");
  }

  const userDoc = await db.collection("users").doc(context.auth.uid).get();
  if (!userDoc.exists || !userDoc.data()?.isAdmin) {
    throw new functions.https.HttpsError("permission-denied", "Admin only");
  }

  const { date, matchIds, pointsConfig } = data;

  if (!date || !matchIds || !Array.isArray(matchIds)) {
    throw new functions.https.HttpsError("invalid-argument", "Invalid data");
  }

  if (matchIds.length > 10) {
    throw new functions.https.HttpsError("invalid-argument", "Max 10 matches");
  }

  await db.collection("activeMatches").doc(date.replace(/-/g, "")).set({
    date,
    matchIds,
    pointsConfig: pointsConfig || POINTS_CONFIG,
    isLocked: false,
    isSettled: false,
    selectedBy: context.auth.uid,
    selectedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  return { success: true };
});

/**
 * Manually trigger fixture fetch (admin only)
 */
export const triggerFetchFixtures = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError("unauthenticated", "Must be logged in");
  }

  const userDoc = await db.collection("users").doc(context.auth.uid).get();
  if (!userDoc.exists || !userDoc.data()?.isAdmin) {
    throw new functions.https.HttpsError("permission-denied", "Admin only");
  }

  // Trigger the fetch function logic
  const today = new Date().toISOString().split("T")[0];

  const response = await axios.get(`${FOOTBALL_DATA_BASE_URL}/matches`, {
    headers: { "X-Auth-Token": FOOTBALL_DATA_API_KEY },
    params: { dateFrom: today, dateTo: today },
  });

  const matches = response.data.matches || [];
  const batch = db.batch();

  for (const match of matches) {
    const matchDoc = db.collection("matches").doc(match.id.toString());
    batch.set(matchDoc, {
      homeTeam: {
        id: match.homeTeam.id.toString(),
        name: match.homeTeam.name,
        logo: match.homeTeam.crest || "",
      },
      awayTeam: {
        id: match.awayTeam.id.toString(),
        name: match.awayTeam.name,
        logo: match.awayTeam.crest || "",
      },
      league: {
        id: match.competition.id.toString(),
        name: match.competition.name,
        country: match.area?.name || "",
        logo: match.competition.emblem || "",
      },
      kickoffTime: admin.firestore.Timestamp.fromDate(new Date(match.utcDate)),
      date: today,
      status: mapStatus(match.status),
      result: null,
      fetchedAt: admin.firestore.FieldValue.serverTimestamp(),
      settledAt: null,
      source: "football-data",
    });
  }

  await batch.commit();

  return { success: true, matchCount: matches.length };
});

// =============================================================================
// HELPER FUNCTIONS
// =============================================================================

function mapStatus(apiStatus: string): string {
  const statusMap: Record<string, string> = {
    SCHEDULED: "SCHEDULED",
    TIMED: "SCHEDULED",
    IN_PLAY: "LIVE",
    PAUSED: "LIVE",
    FINISHED: "FINISHED",
    POSTPONED: "POSTPONED",
    CANCELLED: "CANCELLED",
    SUSPENDED: "POSTPONED",
  };
  return statusMap[apiStatus] || "SCHEDULED";
}

async function updateMatchResults(): Promise<void> {
  const today = new Date().toISOString().split("T")[0];

  try {
    const response = await axios.get(`${FOOTBALL_DATA_BASE_URL}/matches`, {
      headers: { "X-Auth-Token": FOOTBALL_DATA_API_KEY },
      params: { dateFrom: today, dateTo: today },
    });

    const matches = response.data.matches || [];
    const batch = db.batch();

    for (const match of matches) {
      if (match.status !== "FINISHED") continue;

      const homeScore = match.score.fullTime.home;
      const awayScore = match.score.fullTime.away;
      let winner = "X";
      if (homeScore > awayScore) winner = "1";
      else if (awayScore > homeScore) winner = "2";

      const matchRef = db.collection("matches").doc(match.id.toString());
      batch.update(matchRef, {
        status: "FINISHED",
        result: { homeScore, awayScore, winner },
        settledAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  } catch (error) {
    console.error("Error updating match results:", error);
  }
}
