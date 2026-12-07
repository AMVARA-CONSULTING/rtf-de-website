/* RTF — live team statistics from FTCScout (https://ftcscout.org).
 * GraphQL API: https://api.ftcscout.org/graphql (public, CORS-enabled).
 * Fallback: same-origin assets/data/ftcscout-stats.json if the API fails
 * or returns an invalid payload. Policy exception: CSP connect-src allows
 * only https://api.ftcscout.org (plus 'self'). No other third-party hosts.
 *
 * One request fills the whole page:
 *   past    = team #20092 (seasons 2022–2025): quickStats + 2025 matches
 *   current = team #37548 (season 2026):       quickStats + 2026 matches
 *
 * Renders (textContent / typed numbers only; never innerHTML from API data):
 *   Hero facts, stat cards, every [data-rtf-stats] block, season archive.
 */
(function () {
  "use strict";

  var API = "https://api.ftcscout.org/graphql";
  var SNAPSHOT = "assets/data/ftcscout-stats.json";
  var PAST_TEAM = 20092;
  var CURRENT_TEAM = 37548;
  var CURRENT_SEASON = 2026;
  var PAST_SEASONS = [2025, 2024, 2023, 2022];
  var GAMES = {
    2022: "Power Play",
    2023: "Center Stage",
    2024: "Into the Deep",
    2025: "Decode",
    2026: ""
  };

  var QUERY = [
    "{",
    "  past: teamByNumber(number: 20092) {",
    "    s2025: quickStats(season: 2025) { season count tot { value rank } auto { value rank } dc { value rank } eg { value rank } }",
    "    s2024: quickStats(season: 2024) { season count tot { value rank } auto { value rank } dc { value rank } eg { value rank } }",
    "    s2023: quickStats(season: 2023) { season count tot { value rank } auto { value rank } dc { value rank } eg { value rank } }",
    "    s2022: quickStats(season: 2022) { season count tot { value rank } auto { value rank } dc { value rank } eg { value rank } }",
    "    m2025: matches(season: 2025) {",
    "      alliance match { id hasBeenPlayed tournamentLevel series matchNum",
    "        scores { ...on MatchScores2025 { red { totalPointsNp } blue { totalPointsNp } } }",
    "      }",
    "    }",
    "  }",
    "  current: teamByNumber(number: 37548) {",
    "    s2026: quickStats(season: 2026) { season count tot { value rank } auto { value rank } dc { value rank } eg { value rank } }",
    "    m2026: matches(season: 2026) {",
    "      alliance match { id hasBeenPlayed",
    "        scores { ...on MatchScores2026 { red { totalPointsNp } blue { totalPointsNp } } }",
    "      }",
    "    }",
    "  }",
    "}"
  ].join("\n");

  /* ---------- fetch helpers ---------- */

  function withTimeout(ms) {
    var ctrl = typeof AbortController === "function" ? new AbortController() : null;
    var timer = ctrl ? setTimeout(function () { ctrl.abort(); }, ms) : null;
    return {
      signal: ctrl ? ctrl.signal : undefined,
      clear: function () { if (timer) clearTimeout(timer); }
    };
  }

  function gql() {
    var t = withTimeout(12000);
    return fetch(API, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ query: QUERY }),
      signal: t.signal
    })
      .then(function (res) {
        if (!res.ok) throw new Error("HTTP " + res.status);
        return res.json();
      })
      .then(function (json) {
        t.clear();
        if (!json || typeof json !== "object") throw new Error("bad json");
        if (json.errors) throw new Error("graphql errors");
        if (!isValidData(json.data)) throw new Error("invalid data");
        return json.data;
      })
      .catch(function () {
        t.clear();
        return null;
      });
  }

  function loadSnapshot() {
    var t = withTimeout(12000);
    return fetch(SNAPSHOT, { signal: t.signal })
      .then(function (res) {
        if (!res.ok) throw new Error("HTTP " + res.status);
        return res.json();
      })
      .then(function (json) {
        t.clear();
        var data = json && json.data ? json.data : json;
        if (!isValidData(data)) throw new Error("invalid snapshot");
        return data;
      })
      .catch(function () {
        t.clear();
        return null;
      });
  }

  /* ---------- validation / sanitize ---------- */

  function isNum(n) {
    return typeof n === "number" && isFinite(n);
  }

  function cell(raw) {
    if (!raw || typeof raw !== "object") return null;
    var value = isNum(raw.value) ? raw.value : null;
    var rank = isNum(raw.rank) ? raw.rank : null;
    if (value == null && rank == null) return null;
    return { value: value, rank: rank };
  }

  function sanitizeQuick(raw) {
    if (!raw || typeof raw !== "object") return null;
    var out = {
      season: isNum(raw.season) ? raw.season : null,
      count: isNum(raw.count) ? raw.count : null,
      tot: cell(raw.tot),
      auto: cell(raw.auto),
      dc: cell(raw.dc),
      eg: cell(raw.eg)
    };
    if (!out.tot && !out.auto && !out.dc && !out.eg) return null;
    return out;
  }

  function sanitizeMatches(raw) {
    if (!Array.isArray(raw)) return [];
    var out = [];
    raw.forEach(function (part) {
      if (!part || typeof part !== "object") return;
      var alliance = part.alliance === "Red" || part.alliance === "Blue" ? part.alliance : null;
      var m = part.match;
      if (!alliance || !m || typeof m !== "object") return;
      var scores = m.scores && typeof m.scores === "object" ? m.scores : null;
      var red = scores && scores.red && isNum(scores.red.totalPointsNp)
        ? { totalPointsNp: scores.red.totalPointsNp } : null;
      var blue = scores && scores.blue && isNum(scores.blue.totalPointsNp)
        ? { totalPointsNp: scores.blue.totalPointsNp } : null;
      out.push({
        alliance: alliance,
        match: {
          hasBeenPlayed: !!m.hasBeenPlayed,
          scores: (red || blue) ? { red: red, blue: blue } : null
        }
      });
    });
    return out;
  }

  function isValidData(data) {
    return !!(data && typeof data === "object" && (data.past || data.current));
  }

  function teamHref(team, season) {
    var t = team === PAST_TEAM || team === CURRENT_TEAM ? team : null;
    var s = isNum(season) ? Math.floor(season) : null;
    if (t == null || s == null) return "https://ftcscout.org/";
    return "https://ftcscout.org/teams/" + t + "?season=" + s;
  }

  /* ---------- formatting ---------- */

  function fmt(value) {
    return isNum(value) ? value.toFixed(2) : "—";
  }

  function fmtInt(n) {
    return isNum(n) ? n.toLocaleString("en-US") : "—";
  }

  function pctOf(rank, count) {
    if (!isNum(rank) || !isNum(count) || !count) return null;
    return (rank / count * 100).toFixed(1);
  }

  function fmtRank(c, count) {
    if (!c || !isNum(c.rank)) return "—";
    var pct = pctOf(c.rank, count);
    var s = "#" + c.rank.toLocaleString("en-US");
    if (pct != null) s += " / " + pct + "%";
    return s;
  }

  function winrateOf(parts) {
    var w = 0, l = 0;
    (parts || []).forEach(function (part) {
      var m = part.match;
      if (!m || !m.hasBeenPlayed || !m.scores) return;
      var mine = part.alliance === "Red" ? m.scores.red : m.scores.blue;
      var opp = part.alliance === "Red" ? m.scores.blue : m.scores.red;
      if (!mine || !opp || !isNum(mine.totalPointsNp) || !isNum(opp.totalPointsNp)) return;
      if (mine.totalPointsNp > opp.totalPointsNp) w++;
      else if (mine.totalPointsNp < opp.totalPointsNp) l++;
    });
    return (w + l) > 0 ? (w / (w + l) * 100) : null;
  }

  /* ---------- model ---------- */

  function buildModel(data) {
    if (!isValidData(data)) return null;
    var p = data.past && typeof data.past === "object" ? data.past : {};
    var c = data.current && typeof data.current === "object" ? data.current : {};

    var quick = {};
    quick[CURRENT_SEASON] = sanitizeQuick(c.s2026);
    PAST_SEASONS.forEach(function (s, i) {
      quick[s] = sanitizeQuick([p.s2025, p.s2024, p.s2023, p.s2022][i]);
    });

    var matches = {};
    matches[CURRENT_SEASON] = sanitizeMatches(c.m2026);
    matches[2025] = sanitizeMatches(p.m2025);

    var best = null;
    [CURRENT_SEASON].concat(PAST_SEASONS).forEach(function (s) {
      var q = quick[s];
      if (q && q.tot && isNum(q.tot.rank) && (!best || q.tot.rank < best.qs.tot.rank)) {
        best = { season: s, qs: q };
      }
    });

    var winSeason = null;
    if ((matches[CURRENT_SEASON] || []).length) winSeason = CURRENT_SEASON;
    else if ((matches[2025] || []).length) winSeason = 2025;

    return {
      quick: quick,
      matches: matches,
      best: best,
      currentQuick: quick[CURRENT_SEASON],
      winSeason: winSeason,
      winrate: winSeason ? winrateOf(matches[winSeason]) : null
    };
  }

  /* ---------- rendering (textContent only for external values) ---------- */

  function setText(sel, value) {
    var el = document.querySelector(sel);
    if (el) el.textContent = value;
  }

  function renderHero(m) {
    setText("[data-rtf-best-rank]", m.best && m.best.qs.tot ? "#" + fmtInt(m.best.qs.tot.rank) : "—");
    setText("[data-rtf-best-rank-season]", m.best ? String(m.best.season) : "—");
    setText("[data-rtf-current-rank]", m.currentQuick && m.currentQuick.tot
      ? "#" + fmtInt(m.currentQuick.tot.rank) : "—");
    setText("[data-rtf-current-rank-season]", String(CURRENT_SEASON));
    var winText = m.winrate != null ? m.winrate.toFixed(1) + "%" : "—";
    setText("[data-rtf-winrate]", winText);
    setText("[data-rtf-winrate-live]", winText);
  }

  function renderCardHead(block, qs) {
    var opr = block.querySelector("[data-rtf-opr-number]");
    if (opr) opr.textContent = qs ? fmt(qs.tot && qs.tot.value) : "—";
    var badge = block.querySelector("[data-rtf-rank-percent]");
    if (badge) {
      if (qs && qs.tot && isNum(qs.tot.rank)) {
        var pct = pctOf(qs.tot.rank, qs.count);
        badge.textContent = qs.tot.rank.toLocaleString("en-US") + (pct != null ? " / " + pct + "%" : "");
      } else {
        badge.textContent = "—";
      }
    }
  }

  function renderBestNote(m) {
    Array.prototype.forEach.call(document.querySelectorAll("[data-rtf-best-note]"), function (el) {
      el.textContent = "";
    });
    if (!m.best || !m.best.qs.tot || !isNum(m.best.qs.tot.rank)) return;
    var text = "★ Best season · " + m.best.season + " · OPR #" +
      m.best.qs.tot.rank.toLocaleString("en-US");
    Array.prototype.forEach.call(
      document.querySelectorAll('[data-rtf-stats="' + m.best.season + '"] [data-rtf-best-note]'),
      function (el) { el.textContent = text; }
    );
  }

  function fillBlock(block, m) {
    var season = parseInt(block.getAttribute("data-rtf-stats"), 10);
    var team = season >= CURRENT_SEASON ? CURRENT_TEAM : PAST_TEAM;
    var qs = m.quick[season] || null;
    var game = GAMES[season] || "";

    ["tot", "auto", "dc", "eg"].forEach(function (k) {
      var v = block.querySelector('[data-stat="' + k + '"]');
      var r = block.querySelector('[data-stat-rank="' + k + '"]');
      if (v) v.textContent = qs ? fmt(qs[k] && qs[k].value) : "—";
      if (r) r.textContent = qs ? fmtRank(qs[k], qs.count) : "—";
    });

    var title = block.querySelector("[data-rtf-stats-title]");
    if (title) title.textContent = "Season " + season + (game ? " · " + game : "");

    var teamLine = block.querySelector("[data-rtf-stats-team]");
    if (teamLine) teamLine.textContent = "Team #" + team + " · FTCScout";

    Array.prototype.forEach.call(block.querySelectorAll("[data-rtf-stats-link]"), function (link) {
      link.href = teamHref(team, season);
    });

    renderCardHead(block, qs);

    var note = block.querySelector("[data-rtf-stats-note]");
    if (note && !qs) {
      note.textContent = "No match data yet — the season has not started with events";
    }

    block.setAttribute("data-rtf-stats-live", "1");
  }

  function fillArchive(block, m, season) {
    var qs = m.quick[season] || null;
    var team = season >= CURRENT_SEASON ? CURRENT_TEAM : PAST_TEAM;

    var title = block.querySelector("[data-rtf-year-title]");
    if (title) title.textContent = "Season " + season + (GAMES[season] ? " · " + GAMES[season] : "");

    var teamLine = block.querySelector("[data-rtf-year-team]");
    if (teamLine) teamLine.textContent = "Team #" + team + " · FTCScout";

    ["tot", "auto", "dc", "eg"].forEach(function (k) {
      var v = block.querySelector('[data-stat="' + k + '"]');
      var r = block.querySelector('[data-stat-rank="' + k + '"]');
      if (v) v.textContent = qs ? fmt(qs[k] && qs[k].value) : "—";
      if (r) r.textContent = qs ? fmtRank(qs[k], qs.count) : "—";
    });

    var link = block.querySelector("[data-rtf-year-link]");
    if (link) link.href = teamHref(team, season);
  }

  function markUnavailable() {
    Array.prototype.forEach.call(document.querySelectorAll("[data-rtf-stats]"), function (block) {
      if (block.getAttribute("data-rtf-stats-live") === "1") return;
      var note = block.querySelector("[data-rtf-stats-note]");
      if (note) note.textContent = "Stats unavailable — live API and snapshot both failed";
    });
  }

  function markSnapshotFallback() {
    Array.prototype.forEach.call(document.querySelectorAll("[data-rtf-stats]"), function (block) {
      var note = block.querySelector("[data-rtf-stats-note]");
      if (note && !note.textContent) {
        note.textContent = "Live update unavailable — showing last known values";
      }
    });
  }

  /* ---------- tabs ---------- */

  function wireTabs(m) {
    var tabs = Array.prototype.slice.call(document.querySelectorAll(".year-tabs button"));
    if (!tabs.length) return;

    var archive = document.getElementById("year-archive");

    tabs.forEach(function (t) {
      t.addEventListener("click", function () {
        tabs.forEach(function (b) { b.setAttribute("aria-selected", String(b === t)); });
        var year = parseInt(t.getAttribute("data-year-tab"), 10);

        if (archive) {
          fillArchive(archive, m, year);
        } else {
          Array.prototype.forEach.call(
            document.querySelectorAll("[data-rtf-stats]"),
            function (block) {
              var s = parseInt(block.getAttribute("data-rtf-stats"), 10);
              if (s === CURRENT_SEASON) return;
              block.hidden = s !== year;
            }
          );
        }
      });
    });

    var initial = parseInt(tabs[0].getAttribute("data-year-tab"), 10);
    if (archive) fillArchive(archive, m, initial);
    else {
      Array.prototype.forEach.call(
        document.querySelectorAll("[data-rtf-stats]"),
        function (block) {
          var s = parseInt(block.getAttribute("data-rtf-stats"), 10);
          if (s === CURRENT_SEASON) return;
          block.hidden = s !== initial;
        }
      );
    }
  }

  /* ---------- init ---------- */

  var MODEL = null;

  function renderAll() {
    if (!MODEL) return;
    renderHero(MODEL);
    Array.prototype.forEach.call(document.querySelectorAll("[data-rtf-stats]"), function (block) {
      fillBlock(block, MODEL);
    });
    renderBestNote(MODEL);

    var archive = document.getElementById("year-archive");
    if (archive) {
      var sel = document.querySelector('.year-tabs button[aria-selected="true"]');
      var year = sel ? parseInt(sel.getAttribute("data-year-tab"), 10) : 2025;
      fillArchive(archive, MODEL, year);
    }
  }

  document.addEventListener("rtf:refresh", renderAll);

  function applyModel(data, fromSnapshot) {
    var m = buildModel(data);
    if (!m) return false;
    MODEL = m;
    renderAll();
    wireTabs(m);
    if (fromSnapshot) markSnapshotFallback();
    return true;
  }

  function init() {
    gql().then(function (data) {
      if (applyModel(data, false)) return;
      return loadSnapshot().then(function (snap) {
        if (!applyModel(snap, true)) markUnavailable();
      });
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", init);
  } else {
    init();
  }
})();
