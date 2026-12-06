import type { Metadata } from 'next'
import { AreaCard } from '@/components/benchmarks/AreaCard'
import { Away } from '@/components/ui/Button'
import { SectionHeading } from '@/components/ui/SectionHeading'
import { appLine, kindName, loadAreas, loadRuns, measuredTitles, reportUrl, shownFor } from '@/lib/benchmarks'
import { formatDate, site } from '@/lib/site'
import styles from './benchmarks.module.css'

export const metadata: Metadata = {
  title: 'Benchmarks',
  description:
    'How quickly OwlLuna opens, whether a handwritten phrase can be found later, and whether notes survive a cut-short save, a backup and a restore. Each figure links to its method and full results on GitHub.',
}

export default function Benchmarks() {
  const { groups, areas } = loadAreas()
  const runs = loadRuns()
  const shown = new Map(areas.map((area) => [area.id, shownFor(area, runs)]))
  const featured = new Set([...shown.values()].map((s) => s?.run.id).filter(Boolean))
  const earlier = runs.filter((run) => !featured.has(run.id))

  return (
    <div className={`wrap ${styles.page}`}>
      <SectionHeading as="h1" eyebrow="Benchmarks" title="Can you rely on it for a semester?">
        <p>
          How quickly OwlLuna opens, whether you can find a handwritten phrase later, and whether your notes survive a
          cut-short save. Each figure links to its method and full results on GitHub.
        </p>
      </SectionHeading>

      {featured.size === 0 ? (
        <p className={styles.none}>No run has been published yet. Each card says how its figures will be measured.</p>
      ) : null}

      {groups.map((group) => (
        <section key={group.id} className={styles.group} aria-labelledby={`group-${group.id}`}>
          <h2 id={`group-${group.id}`} className={styles.groupTitle}>
            {group.title}
          </h2>
          <ul className={styles.grid}>
            {areas
              .filter((area) => area.group === group.id)
              .map((area) => (
                <AreaCard key={area.id} area={area} shown={shown.get(area.id) ?? null} />
              ))}
          </ul>
        </section>
      ))}

      <section className={styles.group} aria-labelledby="earlier">
        <h2 id="earlier" className={styles.groupTitle}>
          Earlier runs
        </h2>
        {earlier.length ? (
          <ul className={styles.runs}>
            {earlier.map((run) => {
              const measured = measuredTitles(run, areas)
              return (
                <li key={run.id}>
                  <span className="tabular">{formatDate(run.date)}</span>
                  <span>
                    {kindName[run.kind]}
                    {run.app.version ? `, ${appLine(run)}` : ''}
                    {measured.length ? <span className={styles.measured}>{measured.join(', ')}</span> : null}
                  </span>
                  <a href={reportUrl(run.id)} target="_blank" rel="noopener noreferrer">
                    Report
                    <Away />
                  </a>
                </li>
              )
            })}
          </ul>
        ) : (
          <p className={styles.empty}>None yet.</p>
        )}
        <p className={styles.closing}>
          Every run, with its procedure and fixtures, is kept in{' '}
          <a href={`${site.repo}/tree/main/docs/benchmarks`}>docs/benchmarks on GitHub</a>. A new build gets a new run;
          earlier ones are never changed.
        </p>
      </section>
    </div>
  )
}
