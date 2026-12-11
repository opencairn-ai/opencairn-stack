const directions = ['Input', 'Output'];

const requestRate = {
  labels: [''],
  unit: 'req/min',
  format: new Intl.NumberFormat(undefined, { maximumFractionDigits: 0 }),
  variable: '${inference_endpoints:raw}',
  seriesKey: () => '',
  queries(endpoints) {
    const counter = `gateway_requests_total{job="model-gateway",api_version="v1",method="POST",endpoint=~${JSON.stringify(endpoints)},status=~"[245].."}`;
    const live = `sum(increase(${counter}[1m])) or 0 * max(sum_over_time(up{job="model-gateway"}[1m]) >= 2)`;
    return { live, peak: `max_over_time((${live})[15d:55s])` };
  },
};

const tokenRate = {
  labels: directions,
  unit: 'tok/s',
  format: new Intl.NumberFormat(undefined, { maximumFractionDigits: 1 }),
  variable: '${model_name:raw}',
  seriesKey: frame => frame.schema.fields[1]?.labels?.direction,
  queries(model) {
    const live = [];
    const peak = [];
    for (const label of directions) {
      const direction = label.toLowerCase();
      const counter = `gen_ai_client_inference_usage_${direction}_tokens_total{job="model-server",model_name=${JSON.stringify(model)}}`;
      const rate = `sum(irate(${counter}[15s]))`;
      const withDirection = expr => `label_replace(${expr}, "direction", "${direction}", "", "")`;
      live.push(withDirection(rate));
      peak.push(withDirection(`max_over_time((${rate})[15d:1s])`));
    }
    return { live: live.join(' or '), peak: peak.join(' or ') };
  },
};

function prepareDials(root, labels) {
  let group = root.querySelector('p');
  if (!group) {
    group = document.createElement('p');
    root.replaceChildren(group);
  }
  if (!group.querySelector('svg')) {
    const arc = 'M 8 80 A 72 72 0 0 1 152 80';
    const dial = `<svg class="token-dial" viewBox="0 0 160 88" role="img" aria-label="No data"><title></title><path class="track" d="${arc}"/><path class="fill" d="${arc}" pathLength="100" stroke-dasharray="0 100"/><text class="reading" x="80" y="64">No data</text><text class="unit" x="80" y="82"></text></svg><small>Peak: No data</small>`;
    group.innerHTML = labels.map(label => label ? `<span class="token-gauge"><b>${label}</b>${dial}</span>` : dial).join('');
  }
  return Array.from(group.querySelectorAll('svg'), (svg, i) => ({
    svg, label: labels[i], key: labels[i].toLowerCase(), caption: svg.nextElementSibling,
  }));
}

function render(dials, { format, unit }, source) {
  const cutoff = Date.now() - 15 * 24 * 60 * 60 * 1000;
  for (const { svg, caption, label, key } of dials) {
    const current = source.live.values.get(key);
    const history = source.peak.values.get(key);
    const peaks = source.livePeaks.get(key);
    while (peaks.length && peaks[0].time <= cutoff) peaks.shift();
    const peak = Math.max(...[current, peaks[0]?.value, history].filter(Number.isFinite));
    const maximum = Math.max(100, peak);
    const available = Number.isFinite(current);
    const reading = available ? format.format(current) : 'No data';
    const summary = `${label ? label + ': ' : ''}${reading}${available ? ' ' + unit : ''}. Scale: 0 to ${format.format(maximum)} ${unit}.`;
    svg.setAttribute('aria-label', summary);
    svg.querySelector('title').textContent = summary;
    svg.querySelector('.fill').setAttribute('stroke-dasharray', `${available ? 100 * current / maximum : 0} 100`);
    svg.querySelector('.reading').textContent = reading;
    svg.querySelector('.unit').textContent = available ? unit : '';
    caption.textContent = 'Peak: ' + (Number.isFinite(history) ? `${format.format(peak)} ${unit}` : 'No data');
  }
}

function reading(uid, expr, interval, timeout) {
  const query = { refId: 'A', datasource: { type: 'prometheus', uid }, expr, instant: true, range: false, format: 'time_series' };
  const body = JSON.stringify({ from: 'now-1m', to: 'now', queries: [query] });
  return { body, interval, timeout, values: new Map(), pending: false, next: 0 };
}

async function update(source, reading, seriesKey) {
  if (reading.pending || performance.now() < reading.next) return;
  reading.pending = true;
  try {
    const signal = AbortSignal.any([source.controller.signal, AbortSignal.timeout(reading.timeout)]);
    const response = await fetch('api/ds/query', {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: reading.body, signal, cache: 'no-store',
    });
    if (!response.ok) throw new Error(response.statusText);
    const { results } = await response.json();
    const result = results.A;
    if (result.error) throw new Error(result.error);
    if (source.controller.signal.aborted) return;
    reading.values.clear();
    for (const frame of result.frames ?? []) {
      const key = seriesKey(frame);
      const peaks = source.livePeaks.get(key);
      const [times, values] = frame.data.values;
      const value = values?.[0];
      if (!peaks || !Number.isFinite(value)) continue;
      reading.values.set(key, value);
      if (reading === source.live) {
        // A newer sample expires later than any lower or equal peak it replaces.
        while (peaks.length && peaks.at(-1).value <= value) peaks.pop();
        peaks.push({ time: times[0], value });
      }
    }
    reading.next = performance.now() + reading.interval;
  } catch {
    reading.values.clear();
    reading.next = performance.now() + Math.min(reading.interval, 30_000);
  } finally {
    reading.pending = false;
  }
  if (!source.controller.signal.aborted) source.render?.();
}

function mount(context, panel, metric) {
  const dials = prepareDials(context.element, metric.labels);
  let displayed;

  function refresh() {
    const uid = context.grafana.replaceVariables('${DS_PROMETHEUS:raw}');
    const selection = context.grafana.replaceVariables(metric.variable);
    let source = panel.source;
    if (!source || source.uid !== uid || source.selection !== selection || source.controller.signal.aborted) {
      source?.controller.abort();
      const queries = metric.queries(selection);
      source = {
        uid, selection, controller: new AbortController(),
        livePeaks: new Map(dials.map(({ key }) => [key, []])),
        live: reading(uid, queries.live, 0, 4500),
        peak: reading(uid, queries.peak, 300_000, 20_000),
      };
      panel.source = source;
    }
    if (displayed !== source) {
      displayed = source;
      source.render = () => render(dials, metric, source);
      source.render();
    }
    if (uid && selection) {
      update(source, source.live, metric.seriesKey);
      update(source, source.peak, metric.seriesKey);
    }
  }

  refresh();
  const timer = setInterval(refresh, 1000);
  return () => {
    clearInterval(timer);
    displayed.render = undefined;
    // A rerender reuses the queries. Removal can call this again while the next import is pending.
    if (!context.element.isConnected) displayed.controller.abort();
  };
}

export function mountRequestRate(context, panel) {
  return mount(context, panel, requestRate);
}

export function mountTokenRate(context, panel) {
  return mount(context, panel, tokenRate);
}
