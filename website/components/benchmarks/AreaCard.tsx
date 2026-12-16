import { Away } from '@/components/ui/Button'
import { type Area, type Shown, appLine, cardFigures, failed, figure, procedureUrl, reportUrl, setupLine, slug, spread } from '@/lib/benchmarks'
import { formatDate } from '@/lib/site'
import styles from './AreaCard.module.css'

const listed = 5

export function AreaCard({ area, shown }: { area: Area; shown: Shown | null }) {
  const results = shown?.entry.results ?? []
  const figures = cardFigures(area, results, listed)
  const [first, ...rest] = figures
  const lead = first?.result
  const more = results.length - figures.length
  const partial = shown?.entry.status === 'partial'

  return (
    <li className={`print ${styles.card}`}>
      <div className={styles.head}>
        <span>{area.title}</span>
        {shown ? (partial ? <span className={styles.tag}>Partly measured</span> : null) : <span className={styles.tag}>Pending</span>}
      </div>
      <div className={styles.body}>
        <h3 className={`${styles.question} ${shown ? '' : styles.quiet}`}>{area.question}</h3>
        {lead ? (
          <>
            <p className={styles.lead}>
              <span className={`display tabular ${styles.figure}`}>{figure(lead)}</span>
              <span className={styles.leadName}>
                {first.label}. {spread(lead)}
              </span>
            </p>
            {rest.length ? (
              <ul className={styles.rest}>
                {rest.map(({ result, label }) => (
                  <li key={result.id}>
                    <span>{label}</span>
                    <strong className="tabular">{figure(result)}</strong>
                    {result.kind === 'check' && result.failures?.length ? <span className={styles.failed}>{failed(result)}</span> : null}
                  </li>
                ))}
              </ul>
            ) : null}
            {more > 0 ? <p className={styles.more}>{more} more in the full report.</p> : null}
            {partial && shown?.entry.reason ? <p className={styles.reason}>{shown.entry.reason}</p> : null}
          </>
        ) : (
          <p className={styles.reason}>{area.pendingReason ?? 'Pending. This will be measured in a later run.'}</p>
        )}
      </div>
      <div className={styles.foot}>
        {shown && lead ? (
          <>
            <p>
              {appLine(shown.run, figures.map((f) => f.result))}, {formatDate(shown.run.date)}.
              {setupLine(area, lead, shown.run.kind) ? ` ${setupLine(area, lead, shown.run.kind)}` : ''}
            </p>
            <a href={reportUrl(shown.run.id, slug(area.title))} target="_blank" rel="noopener noreferrer" className={styles.link}>
              Full results on GitHub
              <Away />
            </a>
          </>
        ) : (
          <a href={procedureUrl(area)} target="_blank" rel="noopener noreferrer" className={styles.link}>
            How it will be measured
            <Away />
          </a>
        )}
      </div>
    </li>
  )
}
