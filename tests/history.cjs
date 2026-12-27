const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");

const history = vm.createContext({});
vm.runInContext(fs.readFileSync(require.resolve("../History.js"), "utf8"), history);
const { append, durationParts, nearestSample, parseJournal, parseProfiles, parseTimeline, profileStats, summarize, timelineBands,
        unsignedInteger, validRate } = history;
const windowMs = 600000;
let samples = [];

for (const value of [NaN, Infinity, "7", null, -1, 1001, "<b>7</b>"])
  assert.equal(validRate(value), false);
assert.equal(validRate(0), true);
assert.equal(validRate(7.5), true);
assert.equal(unsignedInteger("123\n"), 123);
assert.equal(unsignedInteger("0\n"), 0);
assert.equal(unsignedInteger("60000000\n"), 60000000);
for (const value of ["", "-1", "unknown", "<b>123</b>", "1234567890123"])
  assert.equal(unsignedInteger(value), null);
assert.equal(durationParts(0), null);
assert.equal(durationParts(2).minutes, 1);
assert.equal(durationParts(3599).hours, 1);
assert.equal(durationParts(3599).minutes, 0);
const parsed = parseProfiles(JSON.stringify({ data: [{
  ActiveProfile: { data: "balanced" },
  Profiles: { data: ["performance", "<b>other</b>", "balanced", "power-saver"].map(data => ({ Profile: { data } })) },
}] }));
assert.equal(parsed.available.join(","), "power-saver,balanced,performance");
assert.equal(parsed.active, "balanced");
assert.equal(parseProfiles("not JSON"), null);
assert.equal(parseJournal('{"todayWh":null,"sessions":[]}').recentWh, null);
assert.equal(parseJournal('{"sessions":[],"recentWh":0.45}').recentWh, 0.45);
assert.equal(parseJournal('{"sessions":[],"recentWh":"0.45"}'), null);
assert.equal(parseJournal('{"sessions":[{"flow":"<b>charge</b>","start":0,"end":1}]}'), null);
assert.equal(parseJournal('{"sessions":[{"flow":"charge","start":10,"end":1}]}'), null);
assert.equal(parseJournal('{"sessions":[{"flow":"charge","start":0,"end":1}]}').sessions.length, 1);
assert.equal(parseJournal('{"sessions":[],"apps":[{"app":"org.chromium.Chromium","cpuSeconds":12.5}]}').apps[0].cpuSeconds, 12.5);
assert.equal(parseJournal('{"sessions":[],"apps":[{"app":"<b>bad</b>","cpuSeconds":1}]}'), null);
assert.equal(parseJournal('{"sessions":[],"apps":[{"app":"App","cpuSeconds":0}]}'), null);
assert.equal(parseJournal('{"sessions":[]}').appsRecent.length, 0);
assert.equal(parseJournal('{"sessions":[],"appsRecent":[{"app":"org.example.Editor","cpuSeconds":1}]}').appsRecent[0].app,
  "org.example.Editor");
assert.equal(parseJournal('{"sessions":[],"appsRecent":[{"app":"<img src=x>","cpuSeconds":1}]}'), null);
const observed = parseJournal('{"sessions":[],"observed":{"wh":42.5,"sessions":4}}').observed;
assert.equal(observed.wh, 42.5);
assert.equal(observed.sessions, 4);
assert.equal(parseJournal('{"sessions":[]}').observed, null);
for (const bad of [{ wh: 0, sessions: 1 }, { wh: 42.5, sessions: 0 }, { wh: "42.5", sessions: 1 },
                   { wh: 42.5, sessions: 1.5 }, { wh: 1001, sessions: 1 }, []])
  assert.equal(parseJournal(JSON.stringify({ sessions: [], observed: bad })), null);
const live = { app: 'editor', cpuSeconds: 0.2, share: 0.4, cpuPercent: 20 };
const rankReport = rows => parseJournal(JSON.stringify({ sessions: [], apps: rows }));
assert.equal(rankReport(Array(128).fill(live)).apps.length, 128);
assert.equal(rankReport(Array(129).fill(live)), null);
assert.equal(rankReport([live]).categories.length, 0);
assert.equal(rankReport([{...live, estimatedChildSeconds: 0.1}]).apps[0].estimatedChildSeconds, 0.1);
for (const invalid of [0, -1, 0.3, "0.1", null])
  assert.equal(rankReport([{...live, estimatedChildSeconds: invalid}]), null);
assert.equal(parseJournal('{"sessions":[],"categories":[{"app":"browsers","cpuSeconds":0.1}]}').categories[0].app, 'browsers');
assert.equal(parseJournal('{"sessions":[],"categories":[{"app":"not-a-category","cpuSeconds":0.1}]}'), null);
const pythonTask = { kind: 'script', name: '_worker.py', parent: 'bash', scope: 'gtk-launch' };
assert.equal(rankReport([{ ...live, pythonTasks: [pythonTask] }]).apps[0].pythonTasks[0].name, '_worker.py');
for (const task of [{ ...pythonTask, name: '/test/example.py' }, { ...pythonTask, parent: '<b>bash</b>' },
                    { ...pythonTask, kind: 'inline' }])
  assert.equal(rankReport([{ ...live, pythonTasks: [task] }]), null);
for (const bad of [{ share: -0.5 }, { share: 2 }, { share: '0.4' }, { cpuPercent: -2 }])
  assert.equal(rankReport([{ ...live, ...bad }]), null);
const runtime = { start: 1, end: 101, current: false, screenOn: 30, screenOffAwake: 10, sleep: 60, unknown: 0 };
assert.equal(parseJournal(JSON.stringify({ sessions: [], runtime: [runtime] })).runtime[0].sleep, 60);
assert.equal(parseJournal(JSON.stringify({ sessions: [], runtime: [{ ...runtime, sleep: -1 }] })), null);
assert.equal(parseJournal(JSON.stringify({ sessions: [], runtime: [{ ...runtime, current: "on" }] })), null);

const rawTimeline = { start: 100, end: 10900, gap: 150, samples: [
  [100, "discharge", 53, 7], [160, "discharge", 52, 9],
  [220, "charge", 52, 19], [280, "charge", 54, 20], [340, "idle", 55, null],
  [1000, "discharge", 54, 6], [1060, "discharge", 53, 7],
] };
const timeline = parseTimeline(JSON.stringify(rawTimeline));
assert.equal(timeline.samples.length, 7);
assert.equal(JSON.stringify(timelineBands(timeline)), JSON.stringify([
  { start: 100, end: 220, flow: "discharge" },
  { start: 220, end: 340, flow: "charge" },
  { start: 1000, end: 1060, flow: "discharge" },
]));
assert.equal(nearestSample(timeline.samples, 287, 75)[2], 54);
assert.equal(nearestSample(timeline.samples, 640, 75), null);
assert.equal(parseTimeline(JSON.stringify({ ...rawTimeline, samples: [[100, "idle", 101, null]] })), null);
assert.equal(parseTimeline(JSON.stringify({ ...rawTimeline, samples: [[110, "idle", null, null],
  [100, "idle", null, null]] })), null);
const profileTimeline = parseTimeline(JSON.stringify({ ...rawTimeline, samples: [
  [100, "discharge", 53, 6, "power-saver"], [160, "discharge", 52, 10, "power-saver"],
  [220, "discharge", 51, 12, "balanced"], [250, "discharge", 51, 18, "balanced"],
  [280, "charge", 51, 20, "balanced"], [1000, "discharge", 53, 8, "balanced"],
] }));
assert.equal(JSON.stringify(profileStats(profileTimeline)), JSON.stringify([
  { profile: "power-saver", seconds: 60, watts: 8 }, { profile: "balanced", seconds: 30, watts: 15 },
]));
assert.equal(JSON.stringify(timelineBands(profileTimeline, true)), JSON.stringify([
  { start: 100, end: 220, profile: "power-saver" }, { start: 220, end: 280, profile: "balanced" },
]));
assert.equal(parseTimeline(JSON.stringify({ ...rawTimeline, samples: [[100, "idle", 80, null, "unknown-profile"]] })), null);

samples = append(samples, 10000, windowMs, "discharge", 6);
samples = append(samples, 20000, windowMs, "charge", 30);
samples = append(samples, 30000, windowMs, "discharge", 10);
samples = append(samples, 40000, windowMs, "idle", 0);
assert.equal(samples.length, 3);
assert.equal(summarize(samples).average, 8);
assert.equal(summarize(samples).peak, 10);
assert.equal(summarize(samples).ceiling, 30);
assert.equal(append(samples, 620000, windowMs, "idle", 0).length, 2);
assert.equal(append(samples, 700000, windowMs, "idle", 0).length, 0);
assert.equal(append(samples, 1, windowMs, "idle", 0).length, 0);
assert.equal(summarize(append([], 1, windowMs, "charge", 16)).average, null);

samples = [];
for (let i = 0; i < 100; i++) samples = append(samples, i * 10000, windowMs, "discharge", 7);
assert.equal(samples.length, 61);
assert.equal(summarize(samples).average, 7);
console.log("Battery history tests passed");
