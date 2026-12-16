import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'
import { site } from './site'

export type BenchResult = {
  id: string
  name: string
  kind: 'timing' | 'value' | 'check'
  conditions?: Record<string, string>
  unit?: string
  samples?: number[]
  n?: number | null
  median?: number | null
  min?: number | null
  max?: number | null
  p95?: number | null
  successes?: number
  attempts?: number
  failures?: string[]
}

export type RunArea = { id: string; status: 'measured' | 'partial' | 'pending'; reason?: string; results?: BenchResult[] }

export type Run = {
  id: string
  date: string
  kind: 'automated' | 'manual' | 'historical'
  app: { version: string | null; build: string | null; commit: string | null; configuration?: string | null }
  areas: RunArea[]
}

export type Area = {
  id: string
  group: string
  title: string
  question: string
  procedure: string
  method: 'automated' | 'manual'
  pendingReason?: string
  featured?: { id: string; label: string }[]
  setup?: string
}

export type AreasFile = { groups: { id: string; title: string }[]; areas: Area[] }

const root = process.env.BENCH_DIR ?? join(process.cwd(), '..', 'docs', 'benchmarks')
const blob = `${site.repo}/blob/main/docs/benchmarks`

export function loadAreas(): AreasFile {
  return JSON.parse(readFileSync(join(root, 'areas.json'), 'utf8'))
}

/** Every published run, newest first. */
export function loadRuns(): Run[] {
  const dir = join(root, 'runs')
  if (!existsSync(dir)) return []
  return readdirSync(dir, { withFileTypes: true })
    .filter((entry) => entry.isDirectory() && existsSync(join(dir, entry.name, 'results.json')))
    .map((entry) => JSON.parse(readFileSync(join(dir, entry.name, 'results.json'), 'utf8')) as Run)
    .sort((a, b) => (a.date === b.date ? b.id.localeCompare(a.id) : b.date.localeCompare(a.date)))
}

export type Shown = { run: Run; entry: RunArea }

/** The newest automated or manual run that measured the area. Historical runs are only listed. */
export function shownFor(area: Area, runs: Run[]): Shown | null {
  for (const run of runs) {
    if (run.kind === 'historical') continue
    const entry = run.areas.find((a) => a.id === area.id)
    if (entry && entry.status !== 'pending' && entry.results?.length) return { run, entry }
  }
  return null
}

/** The areas a run measured, or none when it measured every automated one. */
export function measuredTitles(run: Run, areas: Area[]): string[] {
  const done = new Set(run.areas.filter((a) => a.status !== 'pending' && a.results?.length).map((a) => a.id))
  if (areas.every((area) => area.method !== 'automated' || done.has(area.id))) return []
  return areas.filter((area) => done.has(area.id)).map((area) => area.title)
}

export type CardFigure = { result: BenchResult; label: string }

/** The area's featured results in their order, or the run's order when none are found. */
export function cardFigures(area: Area, results: BenchResult[], listed: number): CardFigure[] {
  const featured = (area.featured ?? [])
    .map(({ id, label }) => {
      const result = results.find((r) => r.id === id)
      return result ? { result, label } : null
    })
    .filter((f): f is CardFigure => f !== null)
  if (featured.length) return featured
  return results.slice(0, listed + 1).map((result) => ({ result, label: result.name }))
}

export const reportUrl = (runId: string, anchor?: string) =>
  `${blob}/runs/${runId}/report.md${anchor ? `#${anchor}` : ''}`

export const procedureUrl = (area: Area) => `${blob}/${area.procedure}`

/** GitHub's anchor for a Markdown heading. */
export function slug(title: string) {
  return title
    .toLowerCase()
    .replace(/[^\p{L}\p{N} -]/gu, '')
    .replace(/ /g, '-')
}

/** The report's number rule, as in Scripts/benchmarks/render.py. */
export function number(x: number | null | undefined, whole = false): string {
  if (x === null || x === undefined) return ''
  if (whole && Number.isInteger(x)) return x.toLocaleString('en-GB')
  const a = Math.abs(x)
  if (a < 1 && a.toFixed(2) !== '1.00') return x.toFixed(2)
  if (a < 10 && a.toFixed(1) !== '10.0') return x.toFixed(1)
  return (Math.sign(x) * Math.floor(a + 0.5)).toLocaleString('en-GB')
}

function withUnit(x: number | null | undefined, unit: string | undefined, whole: boolean) {
  const text = number(x, whole)
  return text && unit ? `${text} ${unit}` : text
}

const isWhole = (r: BenchResult) => Boolean(r.samples?.length) && r.samples!.every((v) => Number.isInteger(v))

export function figure(r: BenchResult): string {
  if (r.kind === 'check') return `${number(r.successes, true)} of ${number(r.attempts, true)}`
  return withUnit(r.median, r.unit, isWhole(r))
}

export function range(r: BenchResult): string {
  if (r.min === null || r.min === undefined || r.max === null || r.max === undefined || r.min === r.max) return ''
  const whole = isWhole(r)
  return `${number(r.min, whole)} to ${withUnit(r.max, r.unit, whole)}`
}

/** One line on how a figure was reached: the spread for a timing, the failures for a check. */
export function spread(r: BenchResult): string {
  if (r.kind === 'check') {
    if (!r.failures?.length) return r.successes === r.attempts ? 'No failures.' : ''
    return failed(r)
  }
  const parts: string[] = []
  if (r.n) parts.push(r.n === 1 ? 'One measure' : `Median of ${r.n.toLocaleString('en-GB')}`)
  const span = range(r)
  if (span) parts.push(span)
  if (r.p95 !== null && r.p95 !== undefined) parts.push(`95th percentile ${withUnit(r.p95, r.unit, isWhole(r))}`)
  return parts.length ? `${parts.join(', ')}.` : ''
}

/** A check's failures, each named once with how often it happened, the first few in full. */
export function failed(r: BenchResult, few = 3): string {
  const counts = new Map<string, number>()
  for (const f of r.failures ?? []) counts.set(f, (counts.get(f) ?? 0) + 1)
  if (!counts.size) return ''
  const named = [...counts].slice(0, few).map(([f, n]) => (n === 1 ? f : `${f} (${n === 2 ? 'twice' : `${n} times`})`))
  const left = counts.size - named.length
  return `Failed: ${named.join('; ')}${left ? `; and ${left} more in the full report` : ''}.`
}

const hidden = new Set(['device', 'os', 'host', 'configuration', 'load average'])

/** The figure's conditions as the report writes them, leaving out where an automated run was made. */
export function conditions(r: BenchResult, kind: Run['kind']): string {
  return Object.entries(r.conditions ?? {})
    .filter(([key]) => kind === 'manual' || !hidden.has(key.toLowerCase()))
    .map(([key, value]) => `${key}: ${value}`)
    .join(', ')
}

/** The footer's setup: the area's sentence for an automated run, otherwise the lead figure's conditions. */
export function setupLine(area: Area, lead: BenchResult, kind: Run['kind']): string {
  if (kind === 'automated' && area.setup) return area.setup
  const text = conditions(lead, kind)
  return text ? `${text}.` : ''
}

/** The app and, for an automated run, the builds the given figures came from. */
export function appLine(run: Run, shown: BenchResult[] = []): string {
  const { version, build, configuration } = run.app
  const app = version && build ? `OwlLuna ${version} (${build})` : version ? `OwlLuna ${version}` : 'OwlLuna'
  if (run.kind !== 'automated') return app
  const used = shown.length ? shown.map((r) => r.conditions?.build?.split(',')[0].trim() || configuration) : [configuration]
  const names = [...new Set(used)].filter(Boolean).sort((a, b) => Number(b === configuration) - Number(a === configuration))
  return names.length ? `${app}, ${names.join(' and ')} build${names.length > 1 ? 's' : ''}` : app
}

export const kindName: Record<Run['kind'], string> = {
  automated: 'Bench tests',
  manual: 'Measured by hand',
  historical: 'Historical',
}
