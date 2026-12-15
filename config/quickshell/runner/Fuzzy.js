.pragma library

// Fuzzy scoring for the runner. Higher is better, 0 = no match.
// Rough scale: exact 1200, prefix ~1000, word-start ~800, substring ~600,
// subsequence 100..450 (tighter and word-aligned runs score higher).

function isBoundary(ch) {
  return ch === " " || ch === "-" || ch === "_" || ch === "." || ch === "/" || ch === ":" || ch === "("
}

// q and s must already be lowercase.
function scoreOne(q, s, allowSubsequence) {
  if (!q || !s) return 0
  if (s === q) return 1200
  const idx = s.indexOf(q)
  if (idx === 0) return 1000 - Math.min(s.length, 100)
  if (idx > 0) {
    // prefer a match starting a word: "code" in "visual studio code"
    let best = 600 - Math.min(idx, 100)
    for (let i = idx; i >= 0; i = s.indexOf(q, i + 1)) {
      if (i > 0 && isBoundary(s[i - 1])) { best = Math.max(best, 800 - Math.min(i, 100)); break }
    }
    return best
  }
  if (!allowSubsequence || q.length < 2) return 0

  // Subsequence: greedy from each candidate start, keep the best run.
  let best = 0
  for (let start = s.indexOf(q[0]); start >= 0; start = s.indexOf(q[0], start + 1)) {
    let si = start, qi = 0, score = 0, prev = -2, firstAt = -1
    while (qi < q.length && si < s.length) {
      if (s[si] === q[qi]) {
        if (firstAt < 0) firstAt = si
        let pts = 10
        if (si === 0 || isBoundary(s[si - 1])) pts += 18     // word start (initials: "vsc")
        if (prev === si - 1) pts += 14                        // consecutive
        score += pts
        prev = si
        qi++
      }
      si++
    }
    if (qi < q.length) break                   // later starts can't match either
    const span = prev - firstAt + 1
    const gaps = span - q.length
    if (gaps > q.length * 3 + 4) continue      // too scattered to be meaningful
    score = 100 + score * 8 / q.length - gaps * 6 - Math.min(firstAt, 20)
    best = Math.max(best, Math.min(450, score))
  }
  return Math.max(0, best)
}

// fields: [{ text: lowercased string, weight: number, fuzzy: bool }]
// Each whitespace-separated token must match some field; the result is the
// mean of each token's best weighted score, plus a bonus when the whole query
// matches the first field (the name) directly.
function scoreFields(query, fields) {
  const q = query.trim().toLowerCase()
  if (!q) return 0
  const tokens = q.split(/\s+/)
  let total = 0
  for (const tok of tokens) {
    let best = 0
    for (const f of fields) {
      if (!f.text) continue
      const sc = scoreOne(tok, f.text, f.fuzzy) * f.weight
      if (sc > best) best = sc
    }
    if (best <= 0) return 0
    total += best
  }
  let score = total / tokens.length
  if (tokens.length > 1 && fields.length && fields[0].text) {
    const whole = scoreOne(q, fields[0].text, false)
    if (whole > 0) score = Math.max(score, whole) + 50
  }
  return score
}

// Usage boost from { n: launches, t: last launch ms }.
function usageBoost(stat, now) {
  if (!stat || !stat.n) return 0
  let b = 55 * Math.log(1 + stat.n)
  const age = (now - (stat.t || 0)) / 3600000   // hours
  if (age < 1) b += 60
  else if (age < 24) b += 40
  else if (age < 24 * 7) b += 20
  else if (age < 24 * 30) b += 8
  return b
}
