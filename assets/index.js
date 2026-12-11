/* RTF — team statistics from FTCScout (https://ftcscout.org).
 *
 * The browser never calls api.ftcscout.org (CSP connect-src 'self'): all data
 * comes from the same-origin snapshot assets/data/ftcscout-stats.json, which
 * tools/fetch-ftcscout.mjs refreshes. Run that script after events or awards
 * change, then commit the JSON.
 *
 * Snapshot shape (per team, per season):
 *   quick  – quickStats (OPR value + world rank)
 *   record – wins / losses / ties / winrate
 *   events – attended events with every award and an "event high score" flag
 *
 * Renders (textContent only; never innerHTML from snapshot data):
 *   Hero facts, stat cards, results rail, every [data-rtf-stats] block.
 */
(function () {
  "use strict";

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

  /* FTCScout AwardType -> chip label */
  var AWARD_LABELS = {
    Winner: { en: "Event winner", de: "Turniersieg" },
    Finalist: { en: "Finalist alliance", de: "Finalist" },
    DivisionWinner: { en: "Division winner", de: "Division-Sieg" },
    DivisionFinalist: { en: "Division finalist", de: "Division-Finalist" },
    ConferenceFinalist: { en: "Conference finalist", de: "Conference-Finalist" },
    Inspire: { en: "Inspire award", de: "Inspire-Award" },
    Think: { en: "Think award", de: "Think-Award" },
    Innovate: { en: "Innovate award", de: "Innovate-Award" },
    Design: { en: "Design award", de: "Design-Award" },
    Control: { en: "Control award", de: "Control-Award" },
    Motivate: { en: "Motivate award", de: "Motivate-Award" },
    Connect: { en: "Connect award", de: "Connect-Award" },
    Reach: { en: "Reach award", de: "Reach-Award" },
    Sustain: { en: "Sustain award", de: "Sustain-Award" },
    Promote: { en: "Promote award", de: "Promote-Award" },
    Compass: { en: "Compass award", de: "Compass-Award" },
    JudgesChoice: { en: "Judges' choice award", de: "Jurorenpreis" },
    DeansListWinner: { en: "Dean's List winner", de: "Dean's-List-Sieger" },
    DeansListFinalist: { en: "Dean's List finalist", de: "Dean's-List-Finalist" },
    DeansListSemiFinalist: { en: "Dean's List semifinalist", de: "Dean's-List-Halbfinalist" },
    TopRanked: { en: "Top ranked", de: "Top-Platzierung" }
  };

  var TEXT = {
    en: {
      highscore: "Event high score",
      place: "place",
      shared: "shared",
      unavailable: "Results unavailable — the FTCScout snapshot did not load"
    },
    de: {
      highscore: "Event-Highscore",
      place: "Platz",
      shared: "geteilt",
      unavailable: "Ergebnisse nicht verfügbar — FTCScout-Snapshot nicht geladen"
    }
  };

  /* Awards we add by hand, keyed by event code. FTCScout does not list these. */
  var MANUAL_AWARDS = {
    ROBUOS1: [{ en: "Software & Sensing Award" }]
  };

  /* Events we attended that FTCScout does not list (unofficial / scrimmages).
     Kept so the rail still shows the full season. */
  var EXTRA_EVENTS = {
    2025: [
      { name: "Scrimmage", place: "Oberkochen", chips: [{ en: "1st place", de: "1. Platz" }] }
    ],
    2024: [
      { name: "Stuttgart Unofficial", chips: [{ en: "1st place", de: "1. Platz" }] }
    ],
    2023: [
      { name: "France Championship", place: "Lyon" },
      { name: "Stuttgart Unofficial" },
      { name: "BeNeLux League", chips: [{ en: "Rank 9", de: "Rang 9" }] }
    ],
    2022: [
      { name: "Lyon", place: "France" },
      { name: "Oberkochen Unofficial" }
    ]
  };

  /* ---------- helpers ---------- */

  function lang() {
    return document.documentElement.getAttribute("data-language") === "de" ? "de" : "en";
  }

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

  function sanitizeAward(raw) {
    if (!raw || typeof raw !== "object" || typeof raw.type !== "string") return null;
    return {
      type: raw.type,
      placement: isNum(raw.placement) ? raw.placement : null,
      divisionName: typeof raw.divisionName === "string" ? raw.divisionName : null
    };
  }

  function sanitizeHighScore(raw) {
    if (!raw || typeof raw !== "object" || !isNum(raw.value)) return null;
    return { value: raw.value, shared: !!raw.shared };
  }

  function sanitizeEvents(raw) {
    if (!Array.isArray(raw)) return [];
    var out = [];
    raw.forEach(function (e) {
      if (!e || typeof e !== "object" || typeof e.name !== "string") return;
      out.push({
        code: typeof e.code === "string" ? e.code : "",
        name: e.name,
        start: typeof e.start === "string" ? e.start : null,
        city: typeof e.city === "string" ? e.city : null,
        awards: Array.isArray(e.awards) ? e.awards.map(sanitizeAward).filter(Boolean) : [],
        highScore: sanitizeHighScore(e.highScore)
      });
    });
    return out;
  }

  function sanitizeSeason(raw, season) {
    var rec = raw && raw.record && typeof raw.record === "object" ? raw.record : null;
    var record = {
      wins: rec && isNum(rec.wins) ? rec.wins : 0,
      losses: rec && isNum(rec.losses) ? rec.losses : 0,
      ties: rec && isNum(rec.ties) ? rec.ties : 0,
      played: rec && isNum(rec.played) ? rec.played : 0,
      winrate: rec && isNum(rec.winrate) ? rec.winrate : null
    };
    return {
      season: season,
      quick: sanitizeQuick(raw && raw.quick),
      record: record,
      events: sanitizeEvents(raw && raw.events)
    };
  }

  function teamFor(season) {
    return season >= CURRENT_SEASON ? CURRENT_TEAM : PAST_TEAM;
  }

  function teamHref(team, season) {
    if (!isNum(season)) return "https://ftcscout.org/";
    return "https://ftcscout.org/teams/" + team + "?season=" + Math.floor(season);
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

  function fmtWinrate(record) {
    if (!record || !record.played || !isNum(record.winrate)) return "—";
    return record.winrate.toFixed(1) + "%";
  }

  /* ---------- model ---------- */

  function buildModel(snap) {
    if (!snap || typeof snap !== "object") return null;
    var src = snap.data && typeof snap.data === "object" ? snap.data : null;
    if (!src) return null;

    var seasons = {};
    ["past", "current"].forEach(function (key) {
      var part = src[key];
      var list = part && part.seasons;
      if (!list || typeof list !== "object") return;
      Object.keys(list).forEach(function (k) {
        var season = parseInt(k, 10);
        if (!isNum(season)) return;
        seasons[season] = sanitizeSeason(list[k], season);
      });
    });
    if (!Object.keys(seasons).length) return null;

    var order = [CURRENT_SEASON].concat(PAST_SEASONS);
    var best = null;
    order.forEach(function (s) {
      var q = seasons[s] && seasons[s].quick;
      if (q && q.tot && isNum(q.tot.rank) && (!best || q.tot.rank < best.qs.tot.rank)) {
        best = { season: s, qs: q };
      }
    });

    var latest = null;
    order.forEach(function (s) {
      var r = seasons[s] && seasons[s].record;
      if (!latest && r && r.played) latest = seasons[s];
    });

    var decode = seasons[2025] || null;
    var awards = 0;
    var inspires = 0;
    if (decode) {
      decode.events.forEach(function (e) {
        e.awards.forEach(function (a) {
          awards++;
          if (a.type === "Inspire") inspires++;
        });
      });
    }

    return {
      seasons: seasons,
      order: order,
      best: best,
      current: seasons[CURRENT_SEASON] || null,
      latest: latest,
      decode: decode,
      awardCount: awards,
      inspireCount: inspires
    };
  }

  /* ---------- rendering (textContent only for snapshot values) ---------- */

  function setText(sel, value) {
    var el = document.querySelector(sel);
    if (el) el.textContent = value;
  }

  function renderHero(m) {
    setText("[data-rtf-best-rank]", m.best && m.best.qs.tot ? "#" + fmtInt(m.best.qs.tot.rank) : "—");
    setText("[data-rtf-best-rank-season]", m.best ? String(m.best.season) : "—");
    setText("[data-rtf-current-rank]", m.current && m.current.quick && m.current.quick.tot
      ? "#" + fmtInt(m.current.quick.tot.rank) : "—");
    setText("[data-rtf-current-rank-season]", String(CURRENT_SEASON));

    setText("[data-rtf-winrate]", m.latest ? fmtWinrate(m.latest.record) : "—");

    if (m.decode) {
      setText("[data-rtf-awards-count]", fmtInt(m.awardCount));
      setText("[data-rtf-inspire-count]", fmtInt(m.inspireCount));
    }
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
    var entry = m.seasons[season] || null;
    var qs = entry ? entry.quick : null;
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
    if (teamLine) teamLine.textContent = "Team #" + teamFor(season) + " · FTCScout";

    Array.prototype.forEach.call(block.querySelectorAll("[data-rtf-stats-link]"), function (link) {
      link.href = teamHref(teamFor(season), season);
    });

    renderCardHead(block, qs);

    var note = block.querySelector("[data-rtf-stats-note]");
    if (note && !qs) {
      note.textContent = "No match data yet — the season has not started with events";
    }

    block.setAttribute("data-rtf-stats-live", "1");
  }

  function fillArchive(block, m, season) {
    var entry = m.seasons[season] || null;
    var qs = entry ? entry.quick : null;
    var team = teamFor(season);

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

  /* ---------- results rail ---------- */

  function ordinal(n, code) {
    if (code === "de") return n + ". " + TEXT.de.place;
    var s = n % 100;
    if (s >= 11 && s <= 13) return n + "th " + TEXT.en.place;
    if (n % 10 === 1) return n + "st " + TEXT.en.place;
    if (n % 10 === 2) return n + "nd " + TEXT.en.place;
    if (n % 10 === 3) return n + "rd " + TEXT.en.place;
    return n + "th " + TEXT.en.place;
  }

  function awardLabel(award, code) {
    var label = (AWARD_LABELS[award.type] && AWARD_LABELS[award.type][code]) || award.type;
    if (award.divisionName) return label + " · " + award.divisionName;
    if (isNum(award.placement) && award.placement > 1) return label + " · " + ordinal(award.placement, code);
    return label;
  }

  function chip(text) {
    var el = document.createElement("span");
    el.className = "chip win";
    var medal = document.createElement("span");
    medal.className = "medal";
    el.appendChild(medal);
    var label = document.createElement("span");
    label.textContent = text;
    el.appendChild(label);
    return el;
  }

  function eventItem(ev, code) {
    var li = document.createElement("li");
    li.className = "event";

    var name = document.createElement("div");
    name.className = "event-name";
    name.textContent = ev.name;
    if (ev.city && ev.name.toLowerCase().indexOf(ev.city.toLowerCase()) === -1) {
      var place = document.createElement("span");
      place.className = "place";
      place.textContent = " · " + ev.city;
      name.appendChild(place);
    }
    li.appendChild(name);

    var chips = document.createElement("div");
    chips.className = "chips";
    ev.awards.forEach(function (a) { chips.appendChild(chip(awardLabel(a, code))); });
    (MANUAL_AWARDS[ev.code] || []).forEach(function (c) {
      chips.appendChild(chip(c[code] || c.en));
    });
    if (ev.highScore) {
      var hs = TEXT[code].highscore + " · " + fmtInt(ev.highScore.value) + " NP";
      if (ev.highScore.shared) hs += " (" + TEXT[code].shared + ")";
      chips.appendChild(chip(hs));
    }
    if (chips.children.length) li.appendChild(chips);
    return li;
  }

  function extraItem(extra, code) {
    var li = document.createElement("li");
    li.className = "event";

    var name = document.createElement("div");
    name.className = "event-name";
    name.textContent = extra.name || "";
    if (extra.place) {
      var place = document.createElement("span");
      place.className = "place";
      place.textContent = " · " + extra.place;
      name.appendChild(place);
    }
    li.appendChild(name);

    if (extra.chips && extra.chips.length) {
      var chips = document.createElement("div");
      chips.className = "chips";
      extra.chips.forEach(function (c) { chips.appendChild(chip(c[code] || c.en)); });
      li.appendChild(chips);
    }
    return li;
  }

  function renderResults(m) {
    var code = lang();
    Array.prototype.forEach.call(document.querySelectorAll("[data-rtf-results]"), function (block) {
      var season = parseInt(block.getAttribute("data-rtf-results"), 10);
      var entry = m.seasons[season] || null;

      var rate = block.querySelector("[data-rtf-winrate-year]");
      if (rate) rate.textContent = entry ? fmtWinrate(entry.record) : "—";

      var list = block.querySelector("[data-rtf-event-list]");
      if (!list || !entry) return;

      list.textContent = "";
      entry.events.forEach(function (ev) { list.appendChild(eventItem(ev, code)); });
      (EXTRA_EVENTS[season] || []).forEach(function (ev) { list.appendChild(extraItem(ev, code)); });

      if (!list.children.length) {
        var empty = document.createElement("li");
        empty.className = "event";
        var text = document.createElement("div");
        text.className = "event-name";
        text.textContent = TEXT[code].unavailable;
        empty.appendChild(text);
        list.appendChild(empty);
      }
      block.setAttribute("data-rtf-results-live", "1");
    });
  }

  /* ---------- tabs (optional archive view) ---------- */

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
  }

  function markUnavailable() {
    Array.prototype.forEach.call(document.querySelectorAll("[data-rtf-stats]"), function (block) {
      if (block.getAttribute("data-rtf-stats-live") === "1") return;
      var note = block.querySelector("[data-rtf-stats-note]");
      if (note) note.textContent = "Stats unavailable — the FTCScout snapshot did not load";
    });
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
    renderResults(MODEL);

    var archive = document.getElementById("year-archive");
    if (archive) {
      var sel = document.querySelector('.year-tabs button[aria-selected="true"]');
      var year = sel ? parseInt(sel.getAttribute("data-year-tab"), 10) : 2025;
      fillArchive(archive, MODEL, year);
    }
  }

  document.addEventListener("rtf:refresh", renderAll);

  function applyModel(snap) {
    var m = buildModel(snap);
    if (!m) return false;
    MODEL = m;
    renderAll();
    wireTabs(m);
    return true;
  }

  function withTimeout(ms) {
    var ctrl = typeof AbortController === "function" ? new AbortController() : null;
    var timer = ctrl ? setTimeout(function () { ctrl.abort(); }, ms) : null;
    return {
      signal: ctrl ? ctrl.signal : undefined,
      clear: function () { if (timer) clearTimeout(timer); }
    };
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
        return json;
      })
      .catch(function () {
        t.clear();
        return null;
      });
  }

  function init() {
    loadSnapshot().then(function (snap) {
      if (!applyModel(snap)) markUnavailable();
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", init);
  } else {
    init();
  }
})();
