// Created by Jobs on 2026年12月30日，星期三.

import { useState } from "react";
import { ChartColumn, ChartLine, CircleAlert } from "lucide-react";
import { serviceLabel } from "./SupportLogFilters";
import { absoluteRange, type Page, type Words, type Drill } from "./SupportLogDesk";

export function Summary({ page, w, locale, drill, date, network, advanced }: {
  page: Page; w: Words; locale: string; drill: Drill; date: Intl.DateTimeFormat; network: boolean; advanced: boolean;
}) {
  const [line, setLine] = useState(false);
  const number = new Intl.NumberFormat(locale);
  const { stats, buckets, limited } = page;
  const peak = Math.max(1, ...buckets);
  const start = Date.parse(page.from);
  const duration = (Date.parse(page.to) - start) / buckets.length;
  const at = (i: number) => Math.round(start + duration * i);
  const delta = page.total - (stats?.previous ?? 0);
  return <>
    {stats && <div className="logs-metrics">
      {!network && <>
        <button onClick={() => drill({ status: "", level: "warn" })}>4xx <strong>{number.format(stats.warn)}</strong></button>
        <button onClick={() => drill({ status: "", level: "error" })}>5xx <strong>{number.format(stats.error)}</strong></button>
      </>}
      <span>{w.users} <strong>{number.format(stats.users)}</strong></span>
      <span>{w.services} <strong>{number.format(stats.services)}</strong></span>
      {stats.previous !== undefined && <span>{w.comparison} <strong>{number.format(stats.previous)}</strong>
        <b>{delta > 0 ? "↑" : delta < 0 ? "↓" : "="} {number.format(Math.abs(delta))}</b>
      </span>}
      <span className="logs-health" data-limited={limited} title={stats.seenAt && date.format(Date.parse(stats.seenAt))}>
        {network ? w.report : limited ? w.partial : w.collecting}
      </span>
    </div>}
    <div className="logs-graph">
      {advanced && <header>
        <strong>{w.trend}</strong>
        <div className="logs-inline">
          <button aria-label={w.bars} aria-pressed={!line} onClick={() => setLine(false)}><ChartColumn size={16}/></button>
          <button aria-label={w.line} aria-pressed={line} onClick={() => setLine(true)}><ChartLine size={16}/></button>
        </div>
      </header>}
      <div className="logs-bars" role="group" aria-label={w.trend}>
        {line && <svg aria-hidden="true" viewBox="0 0 120 100" preserveAspectRatio="none">
          <polyline fill="none" stroke="currentColor" strokeWidth={2} vectorEffect="non-scaling-stroke"
            points={buckets.map((n,i) => (i * 10 + 5) + "," + (100 - n / peak * 70)).join(" ")}/>
        </svg>}
        {buckets.map((n, i) => {
          const label = date.format(at(i)) + " – " + date.format(at(i + 1)) + " · " + number.format(n);
          return <span key={i}>
            <button data-bucket={i} title={label} aria-label={label} disabled={!advanced || duration < 2}
              onClick={() => drill(absoluteRange(at(i), at(i + 1)))}>
              <small>{number.format(n)}</small><i style={{ height: (n / peak) * 70 + "%", opacity: line ? 0 : 1 }}/>
            </button>
          </span>;
        })}
      </div>
      <div className="logs-axis">{[page.from, page.to].map(value =>
        <time key={value} dateTime={value}>{date.format(Date.parse(value))}</time>)}</div>
      {limited && <p role="status"><CircleAlert size={16} aria-hidden="true" />
        {w.limited} {!network && w.oldest + " · " + date.format(Date.parse(page.oldestAt))}
      </p>}
      {!!stats?.rankings.length && <div className="logs-inline logs-rank">{w.rank}
        {stats.rankings.map(item => <button key={item.service} onClick={() => drill({ service: item.service })}>
          {serviceLabel(locale, item.service)} · {number.format(item.count)}
        </button>)}
      </div>}
    </div>
  </>;
}
export function Groups({ page, locale, w, date, drill }: {
  page: Page; locale: string; w: Words; date: Intl.DateTimeFormat; drill: Drill;
}) {
  return <div className="logs-groups">{page.stats?.groups.map(group =>
    <button key={[group.service,group.code,group.status].join("/")} onClick={() => drill({
      service: group.service, status: group.status ? String(group.status) : "", level: "", query: group.status ? group.code : "",
    })}>
      <b>{serviceLabel(locale, group.service)}</b>
      <span>{group.status ? "HTTP " + group.status : w.network} · {group.code}</span>
      <span>{w.count} · {group.count.toLocaleString(locale)}</span>
      <time>{w.latest} · {date.format(Date.parse(group.lastAt))}</time>
    </button>)}</div>;
}
