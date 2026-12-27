// Exercise the same command and JSON boundaries as the panel, never the user's database.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const vm = require('node:vm');
const {spawnSync} = require('node:child_process');
const {DatabaseSync} = require('node:sqlite');
const root = path.resolve(__dirname, '..');
const history = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root, 'History.js'), 'utf8'), history);

const state = fs.mkdtempSync(path.join(os.tmpdir(), 'battery-draw-'));
const dbPath = path.join(state, 'mtx.battery-usage', 'history.sqlite3');
function run(args, status = 0) {
  const child = spawnSync(path.join(root, 'battery-journal'), args, {
    encoding: 'utf8', timeout: 6000,
    env: {...process.env, XDG_STATE_HOME: state, HOME: state},
  });
  assert.equal(child.status, status, child.stderr);
  return child.stdout;
}
try {
  assert.equal(history.parseJournal(run(['report'])).sessions.length, 0);
  assert.equal(history.parseTimeline(run(['timeline', '3'])).samples.length, 0);
  run(['timeline', '12'], 2);
  for (const raw of ['{', '{}', '{"flow":"bad"}', ' '.repeat(2049)]) run(['record', raw], 1);
  assert(!fs.existsSync(dbPath));
  run(['record', JSON.stringify({flow:'discharge', onBattery:true, watts:10, percent:75, energy:37})]);
  assert.equal(fs.statSync(dbPath).mode & 0o077, 0);
  const db = new DatabaseSync(dbPath);
  const end = db.prepare('SELECT time FROM samples').get().time;
  const add = db.prepare("INSERT INTO samples(time, flow, percent, watts) VALUES (?, 'discharge', ?, 10)");
  for (let i = 1; i <= 60; i++) add.run(end - i * 60, 75 + i / 3);
  const report = history.parseJournal(run(['report']));
  assert.equal(report.observed.wh, 50);
  assert.equal(report.observed.sessions, 1);
  assert.equal(report.sessions[0].startPercent, 95);
  for (const hours of ['3', '24']) {
    assert.equal(history.parseTimeline(run(['timeline', hours])).samples.length, 61);
  }
  // Fail after the sample write. SQLite must roll back the entire transaction.
  db.exec("CREATE TRIGGER stop_write BEFORE INSERT ON battery_activity BEGIN SELECT RAISE(ABORT,'stop'); END");
  run(['record', '{"flow":"charge","onBattery":false}'], 1);
  assert.equal(db.prepare("SELECT count(*) AS n FROM samples WHERE flow='charge'").get().n, 0);
  assert.equal(db.prepare('PRAGMA integrity_check').get().integrity_check, 'ok');
  db.close();
  if (process.argv.includes('--live')) {
    assert(history.parseJournal(run(['live-apps'])));
  }
} finally {
  fs.rmSync(state, {recursive: true, force: true});
}

// Exercise only rejections, never issue a valid command to the charge controller.
const invalid = ['', 'BAT0;rm', '../BAT0', 'AC', 'bat0'].map(name => ['set',name,'80','85']);
if (fs.existsSync('/sys/class/power_supply/BAT0/charge_control_end_threshold')) {
  invalid.push(['bogus','BAT0']);
  for (const [lo,hi] of [['85','85'],['90','80'],['-5','85'],['80','105'],['abc','85']])
    invalid.push(['set','BAT0',lo,hi]);
}
for (const args of invalid) {
  assert.equal(spawnSync('bash', [path.join(root, 'charge_limit.sh'), ...args]).status, 2);
}
console.log('Journal CLI, panel JSON, transaction rollback and charge argument tests passed');
