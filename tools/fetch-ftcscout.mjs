#!/usr/bin/env node
/**
 * Refresh assets/data/ftcscout-stats.json from the FTCScout GraphQL API.
 *
 *   node tools/fetch-ftcscout.mjs
 *
 * The website never calls api.ftcscout.org at runtime (CSP connect-src 'self'):
 * it reads the same-origin snapshot this script writes. Run the script after
 * events, awards or seasons change, then commit the JSON.
 *
 * Per team and season the snapshot holds:
 *   quick   – quickStats (OPR value + world rank) for US/auto/teleop/endgame
 *   record  – wins / losses / ties / winrate from played matches
 *   events  – every event the team attended, with awards and an
 *             "event high score" flag when the team's alliance holds the
 *             highest NP score of that event.
 */

import { writeFileSync } from "node:fs";

const API = "https://api.ftcscout.org/graphql";
const OUT = "assets/data/ftcscout-stats.json";
const PAST_TEAM = 20092;
const CURRENT_TEAM = 37548;
const CURRENT_SEASON = 2026;
const PAST_SEASONS = [2025, 2024, 2023, 2022];

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function gql(query) {
  let lastError = null;
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      const res = await fetch(API, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ query })
      });
      if (!res.ok) throw new Error("HTTP " + res.status);
      const json = await res.json();
      if (json.errors) throw new Error(json.errors.map((e) => e.message).join("; "));
      return json.data;
    } catch (err) {
      lastError = err;
      await sleep(600 * (attempt + 1));
    }
  }
  throw lastError;
}

const MATCH = (season) => `
  alliance
  match {
    id
    matchNum
    tournamentLevel
    series
    hasBeenPlayed
    event { code }
    scores { ...on MatchScores${season} { red { totalPointsNp } blue { totalPointsNp } } }
  }`;

function seasonQuery(team, season) {
  return `{
    teamByNumber(number: ${team}) {
      quick: quickStats(season: ${season}) {
        season count tot { value rank } auto { value rank } dc { value rank } eg { value rank }
      }
      matches(season: ${season}) {${MATCH(season)}}
      events(season: ${season}) {
        event { code name start end divisionCode type location { city state country } }
      }
    }
  }`;
}

function awardsQuery(team) {
  return `{
    teamByNumber(number: ${team}) {
      awards { season type placement divisionName personName event { code } }
    }
  }`;
}

function eventMatchesQuery(season, code) {
  return `{
    eventByCode(season: ${season}, code: ${JSON.stringify(code)}) {
      matches {
        matchNum tournamentLevel series
        teams { team { number } alliance }
        scores { ...on MatchScores${season} { red { totalPointsNp } blue { totalPointsNp } } }
      }
    }
  }`;
}

function num(n) {
  return typeof n === "number" && Number.isFinite(n) ? n : null;
}

function sanitizeQuick(raw) {
  if (!raw || typeof raw !== "object") return null;
  const cell = (c) => (c && (num(c.value) != null || num(c.rank) != null)
    ? { value: num(c.value), rank: num(c.rank) }
    : null);
  const out = {
    season: num(raw.season),
    count: num(raw.count),
    tot: cell(raw.tot),
    auto: cell(raw.auto),
    dc: cell(raw.dc),
    eg: cell(raw.eg)
  };
  if (!out.tot && !out.auto && !out.dc && !out.eg) return null;
  return out;
}

function recordOf(matches) {
  let wins = 0, losses = 0, ties = 0;
  for (const part of matches || []) {
    const m = part && part.match;
    if (!m || !m.hasBeenPlayed || !m.scores) continue;
    const mine = part.alliance === "Red" ? m.scores.red : m.scores.blue;
    const opp = part.alliance === "Red" ? m.scores.blue : m.scores.red;
    if (!mine || !opp) continue;
    const a = num(mine.totalPointsNp), b = num(opp.totalPointsNp);
    if (a == null || b == null) continue;
    if (a > b) wins++;
    else if (a < b) losses++;
    else ties++;
  }
  const played = wins + losses + ties;
  return {
    wins, losses, ties, played,
    winrate: played ? Number(((wins / played) * 100).toFixed(1)) : null
  };
}

/** Max NP of every alliance at the event + the team's own best NP there. */
function highScoreOf(eventMatches, team) {
  if (!Array.isArray(eventMatches) || !eventMatches.length) return null;
  let eventMax = null;
  let eventMaxCount = 0;
  let oursBest = null;
  for (const m of eventMatches) {
    const s = m && m.scores;
    if (!s) continue;
    const red = num(s.red && s.red.totalPointsNp);
    const blue = num(s.blue && s.blue.totalPointsNp);
    for (const v of [red, blue]) {
      if (v == null) continue;
      if (eventMax == null || v > eventMax) { eventMax = v; eventMaxCount = 1; }
      else if (v === eventMax) eventMaxCount++;
    }
    const mine = (m.teams || []).find((t) => t && t.team && t.team.number === team);
    if (!mine) continue;
    const own = mine.alliance === "Red" ? red : blue;
    if (own == null) continue;
    if (oursBest == null || own > oursBest.value) {
      oursBest = { value: own, matchNum: m.matchNum, level: m.tournamentLevel, series: m.series };
    }
  }
  if (eventMax == null || oursBest == null) return null;
  if (oursBest.value < eventMax) return null;
  return {
    value: oursBest.value,
    matchNum: oursBest.matchNum,
    level: oursBest.level,
    shared: eventMaxCount > 1
  };
}

function sanitizeAward(a) {
  if (!a || typeof a !== "object" || typeof a.type !== "string") return null;
  return {
    type: a.type,
    placement: num(a.placement),
    divisionName: typeof a.divisionName === "string" ? a.divisionName : null,
    personName: typeof a.personName === "string" ? a.personName : null
  };
}

function sanitizeEvent(e) {
  const ev = e && e.event;
  if (!ev || typeof ev.code !== "string") return null;
  const loc = ev.location && typeof ev.location === "object" ? ev.location : null;
  return {
    code: ev.code,
    name: typeof ev.name === "string" ? ev.name : ev.code,
    start: typeof ev.start === "string" ? ev.start : null,
    end: typeof ev.end === "string" ? ev.end : null,
    type: typeof ev.type === "string" ? ev.type : null,
    divisionCode: typeof ev.divisionCode === "string" ? ev.divisionCode : null,
    city: loc && typeof loc.city === "string" ? loc.city : null,
    state: loc && typeof loc.state === "string" ? loc.state : null,
    country: loc && typeof loc.country === "string" ? loc.country : null,
    awards: [],
    highScore: null
  };
}

async function seasonsFor(team, seasons) {
  const out = {};
  const awards = {};
  const rawAwards = await gql(awardsQuery(team));
  for (const a of (rawAwards.teamByNumber && rawAwards.teamByNumber.awards) || []) {
    const clean = sanitizeAward(a);
    if (!clean || num(a.season) == null) continue;
    (awards[a.season] = awards[a.season] || []).push({ ...clean, eventCode: a.event && a.event.code });
  }

  for (const season of seasons) {
    const data = await gql(seasonQuery(team, season));
    const teamData = data && data.teamByNumber;
    const matches = (teamData && teamData.matches) || [];
    const events = ((teamData && teamData.events) || [])
      .map(sanitizeEvent)
      .filter(Boolean);

    // Attach awards to their event.
    for (const a of awards[season] || []) {
      const ev = events.find((e) => e.code === a.eventCode);
      if (!ev) continue;
      ev.awards.push({ type: a.type, placement: a.placement, divisionName: a.divisionName, personName: a.personName });
    }

    // Event high score needs every match of the event.
    for (const ev of events) {
      try {
        const em = await gql(eventMatchesQuery(season, ev.code));
        ev.highScore = highScoreOf(em && em.eventByCode && em.eventByCode.matches, team);
        const ours = (em && em.eventByCode && em.eventByCode.matches || []).some((m) =>
          (m.teams || []).some((t) => t && t.team && t.team.number === team));
        ev.played = ours;
      } catch (err) {
        console.warn(`  ! ${season} ${ev.code}: ${err.message}`);
        ev.played = false;
      }
      await sleep(120);
    }

    // Keep events we attended (matches or awards); drop empty future listings.
    const kept = events.filter((e) => e.played || e.awards.length || (e.highScore && e.highScore.value != null));

    // A division event (e.g. NLCMPOCK1) repeats its parent (NLCMP): fold the
    // division's awards/high score into the parent so the rail lists it once.
    const merged = [];
    for (const ev of kept) {
      if (ev.divisionCode) {
        const parent = kept.find((p) => p !== ev && p.start === ev.start && !p.divisionCode &&
          ev.code.length > p.code.length && ev.code.indexOf(p.code) === 0);
        if (parent) {
          parent.awards = parent.awards.concat(ev.awards);
          if (!parent.highScore) parent.highScore = ev.highScore;
          continue;
        }
      }
      merged.push(ev);
    }
    merged.sort((a, b) => String(a.start || "").localeCompare(String(b.start || "")));

    out[season] = {
      season,
      quick: sanitizeQuick(teamData && teamData.quick),
      record: recordOf(matches),
      events: merged.map((e) => ({
        code: e.code,
        name: e.name,
        start: e.start,
        type: e.type,
        city: e.city,
        state: e.state,
        country: e.country,
        awards: e.awards,
        highScore: e.highScore
      }))
    };
    console.log(`${team} ${season}: ${merged.length} events, ${out[season].record.played} matches, winrate ${out[season].record.winrate}`);
    await sleep(120);
  }
  return out;
}

async function main() {
  const past = await seasonsFor(PAST_TEAM, PAST_SEASONS);
  const current = await seasonsFor(CURRENT_TEAM, [CURRENT_SEASON]);

  const snapshot = {
    source: API,
    fetchedAt: new Date().toISOString().replace(/\.\d+Z$/, "Z"),
    pastTeam: PAST_TEAM,
    currentTeam: CURRENT_TEAM,
    pastSeasons: PAST_SEASONS,
    currentSeason: CURRENT_SEASON,
    data: { past: { seasons: past }, current: { seasons: current } }
  };

  writeFileSync(OUT, JSON.stringify(snapshot), "utf8");
  console.log(`Wrote ${OUT}`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
