.pragma library

// Small, safe arithmetic evaluator for the runner's calculator (no eval()).
// Grammar: expr = term (('+'|'-') term)* ; term = unary (('*'|'/'|'%') unary)* ;
// unary = ('-'|'+') unary | pow ; pow = postfix ('^' unary)? ;
// postfix = primary '!'* ; primary = number | const | fn '(' args ')' | '(' expr ')'.
// Implicit multiplication is supported for "2pi", "3(4+1)", "(1+2)(3)".

const FUNCS = {
  sqrt: Math.sqrt, cbrt: Math.cbrt, abs: Math.abs, exp: Math.exp,
  sin: Math.sin, cos: Math.cos, tan: Math.tan,
  asin: Math.asin, acos: Math.acos, atan: Math.atan, atan2: Math.atan2,
  sinh: Math.sinh, cosh: Math.cosh, tanh: Math.tanh,
  ln: Math.log, log: Math.log10, log10: Math.log10, log2: Math.log2,
  floor: Math.floor, ceil: Math.ceil, round: Math.round, trunc: Math.trunc,
  min: Math.min, max: Math.max, pow: Math.pow, hypot: Math.hypot,
  sign: Math.sign
}
const CONSTS = { pi: Math.PI, "π": Math.PI, e: Math.E, tau: 2 * Math.PI, phi: (1 + Math.sqrt(5)) / 2 }

function tokenize(s) {
  const out = []
  let i = 0
  while (i < s.length) {
    const c = s[i]
    if (/\s/.test(c) || c === "_") { i++; continue }
    if (/[0-9.]/.test(c)) {
      let j = i
      while (j < s.length && /[0-9._]/.test(s[j])) j++
      // exponent: 1e5, 2.5E-3
      if (j < s.length && /[eE]/.test(s[j]) && /[0-9+\-]/.test(s[j + 1] || "")) {
        let k = j + 1
        if (/[+\-]/.test(s[k])) k++
        if (/[0-9]/.test(s[k] || "")) { j = k; while (j < s.length && /[0-9]/.test(s[j])) j++ }
      }
      const txt = s.slice(i, j).replace(/_/g, "")
      if (!/^(\d+\.?\d*|\.\d+)([eE][+\-]?\d+)?$/.test(txt)) throw "bad number"
      out.push({ t: "num", v: parseFloat(txt) })
      i = j
      continue
    }
    if (/[a-zA-Zπ]/.test(c)) {
      let j = i
      while (j < s.length && /[a-zA-Z0-9π]/.test(s[j])) j++
      out.push({ t: "id", v: s.slice(i, j).toLowerCase() })
      i = j
      continue
    }
    const map = { "×": "*", "÷": "/", "−": "-", "**": "^" }
    if (s.slice(i, i + 2) === "**") { out.push({ t: "op", v: "^" }); i += 2; continue }
    if ("+-*/%^(),!".indexOf(c) >= 0 || map[c]) {
      out.push({ t: "op", v: map[c] || c })
      i++
      continue
    }
    throw "unexpected '" + c + "'"
  }
  return out
}

function evaluate(src) {
  const toks = tokenize(src)
  let p = 0
  const peek = () => toks[p]
  const isOp = (v) => p < toks.length && toks[p].t === "op" && toks[p].v === v
  const eat = (v) => { if (!isOp(v)) throw "expected " + v; p++ }

  function expr() {
    let v = term()
    while (isOp("+") || isOp("-")) {
      const o = toks[p++].v
      const r = term()
      v = o === "+" ? v + r : v - r
    }
    return v
  }
  function startsPrimary() {
    const t = peek()
    return t && (t.t === "num" || t.t === "id" || (t.t === "op" && t.v === "("))
  }
  function term() {
    let v = unary()
    for (;;) {
      if (isOp("*") || isOp("/") || isOp("%")) {
        const o = toks[p++].v
        const r = unary()
        v = o === "*" ? v * r : o === "/" ? v / r : v % r
      } else if (startsPrimary()) {
        v = v * pow()          // implicit multiplication
      } else break
    }
    return v
  }
  function unary() {
    if (isOp("-")) { p++; return -unary() }
    if (isOp("+")) { p++; return unary() }
    return pow()
  }
  function pow() {
    const b = postfix()
    if (isOp("^")) { p++; return Math.pow(b, unary()) }
    return b
  }
  function fact(n) {
    if (n < 0 || !Number.isInteger(n) || n > 170) throw "bad factorial"
    let r = 1
    for (let i = 2; i <= n; i++) r *= i
    return r
  }
  function postfix() {
    let v = primary()
    while (isOp("!")) { p++; v = fact(v) }
    return v
  }
  function primary() {
    const t = peek()
    if (!t) throw "unexpected end"
    if (t.t === "num") { p++; return t.v }
    if (t.t === "op" && t.v === "(") {
      p++
      const v = expr()
      if (p < toks.length) eat(")")   // tolerate a missing final ")" while typing
      return v
    }
    if (t.t === "id") {
      p++
      if (FUNCS[t.v] && isOp("(")) {
        p++
        const args = [expr()]
        while (isOp(",")) { p++; args.push(expr()) }
        if (p < toks.length) eat(")")
        return FUNCS[t.v].apply(null, args)
      }
      if (t.v in CONSTS) return CONSTS[t.v]
      throw "unknown '" + t.v + "'"
    }
    throw "unexpected '" + t.v + "'"
  }

  if (toks.length === 0) throw "empty"
  const v = expr()
  if (p !== toks.length) throw "unexpected '" + toks[p].v + "'"
  return v
}

function format(v) {
  if (typeof v !== "number" || isNaN(v)) return "NaN"
  if (!isFinite(v)) return v > 0 ? "∞" : "-∞"
  if (Number.isInteger(v) && Math.abs(v) < 1e21) return String(v)
  let s = Math.abs(v) >= 1e15 || Math.abs(v) < 1e-9 ? v.toExponential(10) : v.toPrecision(12)
  if (s.indexOf("e") >= 0) {
    const parts = s.split("e")
    return parts[0].replace(/\.?0+$/, "") + "e" + parts[1]
  }
  return s.indexOf(".") >= 0 ? s.replace(/\.?0+$/, "") : s
}

// { ok, value, text, error }
function calc(src) {
  try {
    const v = evaluate(src)
    return { ok: true, value: v, text: format(v) }
  } catch (err) {
    return { ok: false, error: String(err) }
  }
}

// Does a plain query (no "=") look like arithmetic? Needs a digit and an operator
// or a function call, and must evaluate. Keeps "2048" or "7zip" as app searches.
function looksLikeMath(q) {
  const s = q.trim()
  if (s.length < 2 || !/[0-9]/.test(s)) return false
  if (!/[+\-*\/%^()×÷!]/.test(s.replace(/^[+\-]/, ""))) return false
  if (/^[a-z]+[\- ]/i.test(s)) return false     // "foo-2", "app 2" are names
  const r = calc(s)
  return r.ok && isFinite(r.value)
}
