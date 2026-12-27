function validRate(watts) {
  return typeof watts === "number" && isFinite(watts) && watts >= 0 && watts <= 1000
}

var powerProfiles = ["power-saver", "balanced", "performance"]

function unsignedInteger(raw) {
  var text = String(raw || "").trim()
  return /^[0-9]{1,12}$/.test(text) ? Number(text) : null
}

function durationParts(seconds) {
  if (!isFinite(seconds) || seconds <= 0 || seconds > 7 * 24 * 3600) return null
  var minutes = Math.max(1, Math.round(seconds / 60))
  return { hours: Math.floor(minutes / 60), minutes: minutes % 60 }
}

function parseProfiles(raw) {
  if (typeof raw !== "string" || raw.length > 32768) return null
  try {
    var properties = JSON.parse(raw).data[0]
    var available = properties.Profiles.data.map(function (profile) { return profile.Profile.data })
    var valid = powerProfiles.filter(function (profile) {
      return available.indexOf(profile) !== -1
    })
    var active = properties.ActiveProfile.data
    return { available: valid, active: valid.indexOf(active) === -1 ? "" : active }
  } catch (_) {
    return null
  }
}

function parseJournal(raw) {
  if (typeof raw !== "string" || raw.length > 200000) return null
  try {
    var report = JSON.parse(raw)
    if (!Array.isArray(report.sessions) || report.sessions.length > 5) return null
    if (!report.sessions.every(function (s) {
      return s && (s.flow === "charge" || s.flow === "discharge")
        && Number.isInteger(s.start) && Number.isInteger(s.end)
        && 0 <= s.start && s.start <= s.end && s.end <= 8640000000000
    })) return null
    const appId = /^[A-Za-z0-9][A-Za-z0-9._+-]{0,95}$/
    const validId = value => typeof value === "string" && appId.test(value)
    function validTask(task) {
      return task && (task.parent === "" || validId(task.parent)) && validId(task.scope)
        && ((task.kind === "script" && typeof task.name === "string" && /^[A-Za-z0-9_][A-Za-z0-9._+-]{0,95}$/.test(task.name))
          || (task.kind === "module" && typeof task.name === "string" && task.name.length <= 96
            && /^[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*$/.test(task.name))
          || ((task.kind === "inline" || task.kind === "stdin") && task.name === ""))
    }
    const categories = ["browsers", "ai", "development", "media", "communication", "security", "games",
                        "scripts", "system", "other", "unidentified"]
    for (const key of ["apps", "appsRecent", "categories", "categoriesRecent"]) {
      if (report[key] === undefined) report[key] = []
      const isCategory = key.startsWith("categories")
      if (!Array.isArray(report[key]) || report[key].length > (isCategory ? categories.length : 128) || !report[key].every(function (entry) {
        return entry && (isCategory ? categories.includes(entry.app) : validId(entry.app))
          && (entry.category === undefined || categories.includes(entry.category))
          && typeof entry.cpuSeconds === "number" && isFinite(entry.cpuSeconds) && entry.cpuSeconds > 0
          && (entry.share === undefined || (typeof entry.share === "number" && entry.share > 0 && entry.share <= 1))
          && (entry.cpuPercent === undefined || (typeof entry.cpuPercent === "number" && isFinite(entry.cpuPercent) && entry.cpuPercent >= 0))
          && (entry.estimatedChildSeconds === undefined || (typeof entry.estimatedChildSeconds === "number"
            && entry.estimatedChildSeconds > 0 && entry.estimatedChildSeconds <= entry.cpuSeconds))
          && (entry.pythonTasks === undefined || (Array.isArray(entry.pythonTasks) && entry.pythonTasks.length <= 3
            && entry.pythonTasks.every(validTask)))
          && (entry.morePythonTasks === undefined || (Number.isInteger(entry.morePythonTasks)
            && entry.morePythonTasks > 0 && entry.morePythonTasks <= 512))
      })) return null
    }
    if (report.runtime === undefined) report.runtime = []
    if (!Array.isArray(report.runtime) || report.runtime.length > 3 || !report.runtime.every(function (run) {
      return run && Number.isInteger(run.start) && Number.isInteger(run.end)
        && 0 <= run.start && run.start <= run.end && run.end <= 8640000000000
        && typeof run.current === "boolean" && ["screenOn", "screenOffAwake", "sleep", "unknown"].every(function (key) {
          return typeof run[key] === "number" && isFinite(run[key]) && run[key] >= 0 && run[key] <= 7 * 86400 + 15
        })
    })) return null
    for (const key of ["todayWh", "recentWh"]) {
      if (report[key] === undefined) report[key] = null
      if (report[key] !== null && (typeof report[key] !== "number" || !isFinite(report[key])
          || report[key] < 0 || report[key] > 25000)) return null
    }
    if (report.observed === undefined) report.observed = null
    if (report.observed !== null && (!report.observed || typeof report.observed !== "object"
        || Array.isArray(report.observed) || typeof report.observed.wh !== "number"
        || !isFinite(report.observed.wh) || report.observed.wh <= 0 || report.observed.wh > 1000
        || !Number.isInteger(report.observed.sessions) || report.observed.sessions < 1
        || report.observed.sessions > 1000)) return null
    return report
  } catch (_) {
    return null
  }
}

function parseTimeline(raw) {
  if (typeof raw !== "string" || raw.length > 200000) return null
  try {
    var timeline = JSON.parse(raw)
    if (!Number.isInteger(timeline.start) || !Number.isInteger(timeline.end) || timeline.start < 0
        || timeline.end > 8640000000000 || [10800, 86400].indexOf(timeline.end - timeline.start) === -1
        || !Number.isInteger(timeline.gap) || timeline.gap < 60 || timeline.gap > 300
        || !Array.isArray(timeline.samples) || timeline.samples.length > 2400) return null
    var last = timeline.start - 1
    for (var i = 0; i < timeline.samples.length; i++) {
      var row = timeline.samples[i]
      if (!Array.isArray(row) || (row.length !== 4 && row.length !== 5) || !Number.isInteger(row[0]) || row[0] <= last
          || row[0] > timeline.end || ["charge", "discharge", "idle"].indexOf(row[1]) === -1
          || (row[2] !== null && !(typeof row[2] === "number" && row[2] >= 0 && row[2] <= 100))
          || (row[3] !== null && !validRate(row[3]))
          || (row.length === 5 && row[4] !== null && powerProfiles.indexOf(row[4]) === -1)) return null
      if (row.length === 4) row.push(null)
      last = row[0]
    }
    return timeline
  } catch (_) {
    return null
  }
}

function timelineBands(timeline, profileBands) {
  var field = profileBands ? 4 : 1
  var key = profileBands ? "profile" : "flow"
  var spans = []
  for (var i = 1; i < timeline.samples.length; i++) {
    var previous = timeline.samples[i - 1]
    var now = timeline.samples[i]
    var mode = previous[field]
    if (!mode || mode === "idle" || now[0] - previous[0] > timeline.gap) continue
    var last = spans[spans.length - 1]
    if (last && last[key] === mode && last.end === previous[0]) last.end = now[0]
    else {
      var span = { start: previous[0], end: now[0] }
      span[key] = mode
      spans.push(span)
    }
  }
  return spans
}

function profileStats(timeline) {
  return powerProfiles.map(function (profile) {
    var seconds = 0
    var wattSeconds = 0
    for (var i = 1; i < timeline.samples.length; i++) {
      var left = timeline.samples[i - 1]
      var right = timeline.samples[i]
      var duration = right[0] - left[0]
      if (duration > 0 && duration <= timeline.gap && left[4] === profile && right[4] === profile
          && left[1] === "discharge" && right[1] === "discharge" && validRate(left[3]) && validRate(right[3])) {
        seconds += duration
        wattSeconds += duration * (left[3] + right[3]) / 2
      }
    }
    return { profile: profile, seconds: seconds, watts: seconds > 0 ? wattSeconds / seconds : null }
  }).filter(function (row) { return row.seconds > 0 })
}

function nearestSample(samples, timestamp, maxDistance) {
  var low = 0
  var high = samples.length
  while (low < high) {
    var mid = Math.floor((low + high) / 2)
    if (samples[mid][0] < timestamp) low = mid + 1
    else high = mid
  }
  var left = low > 0 ? samples[low - 1] : null
  var right = low < samples.length ? samples[low] : null
  var best = !right || (left && timestamp - left[0] <= right[0] - timestamp) ? left : right
  return best && Math.abs(best[0] - timestamp) <= maxDistance ? best : null
}

function append(samples, now, duration, flow, watts) {
  var next = samples.filter(function (point) {
    return point.time >= now - duration && point.time < now
  })
  if ((flow === "discharge" || flow === "charge") && validRate(watts))
    next.push({ time: now, flow: flow, watts: watts })
  return next.slice(-61)
}

function summarize(samples) {
  var total = 0
  var count = 0
  var peak = 0
  var max = 0
  for (var i = 0; i < samples.length; i++) {
    var point = samples[i]
    max = Math.max(max, point.watts)
    if (point.flow !== "discharge") continue
    total += point.watts
    count++
    peak = Math.max(peak, point.watts)
  }
  return {
    average: count ? total / count : null,
    peak: count ? peak : null,
    ceiling: Math.max(5, Math.ceil(max / 5) * 5)
  }
}
