import React, { useMemo, useState } from 'react';
import {
  EffortTracePoint,
  PowerZoneCode,
  SectionalEffortBand,
  SectionalEnergySummary,
} from '../../utils/physics';
import { useTranslation } from '../../context/LanguageContext';
import { Badge } from '../common/Badge';
import {
  formatSectorWindShort,
  RouteWindRibbon,
} from '../common/RouteWindRibbon';
import type { RouteSectorForecast } from '../../services/routeWeatherService';
import {
  ChipTheme,
} from '../../tokens/chipTokens';

/* ──────────────────────────────────────────────────────────────────────────────
 * Effort & Terrain story — coloured flat design, max 3 surface levels
 *   Level 1  bg-card  (parent PhysicsEngineCard)
 *   Level 2  bg-pod   (this collapsible section — all content sits directly on it)
 *   Level 3  bg-chip  (bar tracks only)
 * One tabbed panel visible at a time to kill the "infinite scroll" feeling.
 * Each fact is shown once: no duplicate graphics for the same number.
 * ────────────────────────────────────────────────────────────────────────────── */

/** Solid data fills, darker in light mode so bars keep ≥ ~3:1 against the warm pod surface */
export const ZONE_FILL: Record<PowerZoneCode, string> = {
  Z1: 'bg-emerald-600 dark:bg-emerald-400',
  Z2: 'bg-lime-600 dark:bg-lime-400',
  Z3: 'bg-yellow-600 dark:bg-yellow-300',
  Z4: 'bg-orange-600 dark:bg-orange-400',
  Z5: 'bg-rose-600 dark:bg-rose-400',
};

/** Design-system chip palette per zone (pills/badges use the 4-layer tonal tokens) */
export const ZONE_THEME: Record<PowerZoneCode, ChipTheme> = {
  Z1: 'emerald',
  Z2: 'lime',
  Z3: 'yellow-vest',
  Z4: 'orange',
  Z5: 'rose',
};

const ZONE_ORDER: PowerZoneCode[] = ['Z1', 'Z2', 'Z3', 'Z4', 'Z5'];
const EYEBROW = 'text-[10px] font-rounded font-bold uppercase tracking-[0.14em] text-ink-muted';

function zoneForPct(pct: number): PowerZoneCode {
  if (pct < 56) return 'Z1';
  if (pct <= 75) return 'Z2';
  if (pct <= 90) return 'Z3';
  if (pct <= 105) return 'Z4';
  return 'Z5';
}

interface TerrainEffortStoryProps {
  sectional: SectionalEnergySummary;
  /** Show watts readouts (Pro view, or Guided riders who pace by power). */
  showWatts: boolean;
  totalKcal: number;
  /** Optional per-sector wind & realistic speed forecast for the wind ribbon underneath. */
  windSectors?: RouteSectorForecast[];
  /** Rendered below effort & terrain (road surfaces & tire suitability). */
  surfaceSlot?: React.ReactNode;
}

function useFormatters(isFr: boolean) {
  return useMemo(() => {
    const num = (v: number, digits = 1) => {
      const s = v.toFixed(digits);
      return isFr ? s.replace('.', ',') : s;
    };
    const duration = (min: number) => {
      const m = Math.max(0, Math.round(min));
      const h = Math.floor(m / 60);
      const r = m % 60;
      if (h === 0) return `${r}\u00A0min`;
      return `${h}\u00A0h\u00A0${String(r).padStart(2, '0')}\u00A0min`;
    };
    const pct = (v: number) => (isFr ? `${v}\u00A0%` : `${v}%`);
    const int = (v: number) => Math.round(v).toLocaleString(isFr ? 'fr-FR' : 'en-US');
    return { num, duration, pct, int };
  }, [isFr]);
}

function bandName(id: SectionalEffortBand['id'], isFr: boolean) {
  if (id === 'easy') return isFr ? 'Plats & descentes' : 'Flats & descents';
  if (id === 'rolling') return isFr ? 'Faux-plats' : 'Rolling roads';
  return isFr ? 'Côtes' : 'Climbs';
}

/* ── Elevation as flat pill bars, each painted with its effort zone, plus optional wind ribbon underneath ── */
const ElevationBars: React.FC<{
  trace: EffortTracePoint[];
  ftp: number;
  peakKm: number;
  peakLabel: string;
  peakTheme: ChipTheme;
  windSectors?: RouteSectorForecast[];
  isFr: boolean;
  fmtNum: (v: number, d?: number) => string;
}> = ({ trace, ftp, peakKm, peakLabel, peakTheme, windSectors, isFr, fmtNum }) => {
  const [hoveredBarIdx, setHoveredBarIdx] = useState<number | null>(null);
  const [hoveredSector, setHoveredSector] = useState<RouteSectorForecast | null>(null);

  const model = useMemo(() => {
    if (trace.length < 2) return null;
    const d0 = trace[0].distKm;
    const dN = trace[trace.length - 1].distKm;
    const span = Math.max(0.1, dN - d0);
    const N = Math.min(72, Math.max(24, trace.length - 1));
    const bars: Array<{
      ele: number;
      watts: number;
      gradePct: number;
      startKm: number;
      endKm: number;
      midKm: number;
    }> = [];
    let last = { ele: trace[0].eleM, watts: trace[0].watts, gradePct: trace[0].gradePct };
    for (let k = 0; k < N; k++) {
      const a = d0 + (k / N) * span;
      const b = d0 + ((k + 1) / N) * span;
      const pts = trace.slice(1).filter((p) => p.distKm > a && p.distKm <= b + 1e-6);
      if (pts.length > 0) {
        last = {
          ele: pts.reduce((s, p) => s + p.eleM, 0) / pts.length,
          watts: pts.reduce((s, p) => s + p.watts, 0) / pts.length,
          gradePct: pts.reduce((s, p) => s + p.gradePct, 0) / pts.length,
        };
      }
      bars.push({ ...last, startKm: a, endKm: b, midKm: (a + b) * 0.5 });
    }
    const eles = bars.map((b) => b.ele);
    const eMin = Math.min(...eles);
    const eMax = Math.max(...eles);
    // Honest scale: a flat route stays visually flat (minimum 60 m window)
    const range = Math.max(60, eMax - eMin);
    const peakIdx = Math.max(
      0,
      bars.findIndex((b) => peakKm > b.startKm && peakKm <= b.endKm + 1e-6)
    );
    return {
      bars: bars.map((b) => ({
        h: 18 + ((b.ele - eMin) / range) * 82,
        zone: zoneForPct(Math.round((b.watts / ftp) * 100)),
        ele: Math.round(b.ele),
        gradePct: b.gradePct,
        midKm: b.midKm,
      })),
      peakIdx,
      eMin: Math.round(Math.min(...trace.map((p) => p.eleM))),
      eMax: Math.round(Math.max(...trace.map((p) => p.eleM))),
      span,
    };
  }, [trace, ftp, peakKm]);

  if (!model) return null;
  const peakLeftPct = ((model.peakIdx + 0.5) / model.bars.length) * 100;
  const anchor = peakLeftPct > 80 ? 'right' : peakLeftPct < 20 ? 'left' : 'center';

  const activeBar = hoveredBarIdx !== null ? model.bars[hoveredBarIdx] : null;
  const activeKm = activeBar
    ? activeBar.midKm
    : hoveredSector
    ? (hoveredSector.startKm + hoveredSector.endKm) * 0.5
    : null;
  const matchedSector =
    hoveredSector ??
    (activeBar && windSectors && windSectors.length > 0
      ? windSectors.find((s) => activeBar.midKm >= s.startKm && activeBar.midKm <= s.endKm) ??
        windSectors[windSectors.length - 1]
      : null);

  return (
    <div
      role="img"
      aria-label={
        isFr
          ? 'Profil altimétrique coloré par effort avec ruban de vent dessous'
          : 'Elevation profile coloured by effort with wind ribbon underneath'
      }
      onMouseLeave={() => {
        setHoveredBarIdx(null);
        setHoveredSector(null);
      }}
    >
      {/* Dedicated label lane: live scrub readout or peak badge */}
      <div className="relative min-h-[24px] mb-1 flex items-center">
        {activeBar || matchedSector ? (
          <div className="w-full flex items-center justify-between gap-2 text-[11px] font-rounded font-semibold text-ink tnum flex-wrap">
            <span>
              {activeBar
                ? `km ${fmtNum(activeBar.midKm)} · ${activeBar.ele} m · ${
                    activeBar.gradePct > 0 ? '+' : ''
                  }${fmtNum(activeBar.gradePct)}%`
                : matchedSector
                ? `km ${matchedSector.startKm}–${matchedSector.endKm}${
                    typeof matchedSector.gradePct === 'number'
                      ? ` · ${matchedSector.gradePct > 0 ? '+' : ''}${fmtNum(matchedSector.gradePct)}%`
                      : ''
                  }`
                : ''}
            </span>
            {matchedSector && (
              <span className="text-ink-secondary">
                {formatSectorWindShort(matchedSector, isFr ? 'fr' : 'en')} · ~
                {Math.round(matchedSector.estimatedSpeedKmH ?? matchedSector.effectiveSpeedKmH)} km/h
              </span>
            )}
          </div>
        ) : (
          <span
            className={`absolute top-0 ${
              anchor === 'center' ? '-translate-x-1/2' : anchor === 'right' ? '-translate-x-full' : ''
            }`}
            style={{ left: `${peakLeftPct}%` }}
          >
            <Badge variant={peakTheme} size="xs" className="tnum whitespace-nowrap">
              {peakLabel}
            </Badge>
          </span>
        )}
      </div>

      {/* Effort/Steepness-colored Elevation Bars */}
      <div className="h-20 flex items-end justify-between gap-[2px]">
        {model.bars.map((b, i) => {
          const isBarHighlighted =
            hoveredBarIdx === i ||
            (hoveredSector !== null &&
              b.midKm >= hoveredSector.startKm &&
              b.midKm <= hoveredSector.endKm);
          return (
            <span
              key={i}
              onMouseEnter={() => {
                setHoveredBarIdx(i);
                setHoveredSector(null);
              }}
              className={`w-[2.5px] sm:w-[3px] shrink-0 rounded-full cursor-crosshair transition-opacity ${
                ZONE_FILL[b.zone]
              } ${i === model.peakIdx || isBarHighlighted ? 'ring-2 ring-ink' : ''} ${
                (hoveredBarIdx !== null || hoveredSector !== null) && !isBarHighlighted
                  ? 'opacity-55'
                  : 'opacity-100'
              }`}
              style={{ height: `${b.h}%` }}
            />
          );
        })}
      </div>

      {/* Dedicated Wind Ribbon directly beneath elevation */}
      {windSectors && windSectors.length > 0 && (
        <div className="mt-2">
          <RouteWindRibbon
            sectors={windSectors}
            lang={isFr ? 'fr' : 'en'}
            activeKm={activeKm}
            onHoverSector={(sec) => {
              setHoveredSector(sec);
              if (sec) setHoveredBarIdx(null);
            }}
          />
        </div>
      )}

      <div className="mt-1.5 flex items-center justify-between text-[10px] font-rounded font-semibold text-ink-muted tnum">
        <span>0 km</span>
        <span>
          {model.eMin}–{model.eMax} m
        </span>
        <span>{fmtNum(model.span)} km</span>
      </div>
    </div>
  );
};

export const TerrainEffortStory: React.FC<TerrainEffortStoryProps> = ({
  sectional,
  showWatts,
  totalKcal: _totalKcal,
  windSectors,
  surfaceSlot,
}) => {
  const { lang, t } = useTranslation();
  const isFr = lang === 'fr';
  const f = useFormatters(isFr);
  const [hoveredZone, setHoveredZone] = useState<PowerZoneCode | null>(null);

  const ftp = Math.max(80, sectional.ftpWatts);
  const share = (z: PowerZoneCode) => sectional.zoneShares.find((s) => s.zone === z);
  const pctOf = (z: PowerZoneCode) => share(z)?.pctTime ?? 0;
  const minOf = (z: PowerZoneCode) => share(z)?.minutes ?? 0;

  const aerobicPct = pctOf('Z1') + pctOf('Z2');
  const intensePct = pctOf('Z4') + pctOf('Z5');
  const tempoPlusPct = pctOf('Z3') + intensePct;
  const aerobicMin = minOf('Z1') + minOf('Z2');
  const intenseMin = minOf('Z4') + minOf('Z5');

  const zoneName = (z: PowerZoneCode) => {
    const full = t(`ftpZone${z}` as Parameters<typeof t>[0]);
    const parts = String(full).split('·');
    return (parts[1] ?? parts[0]).trim();
  };

  /* Peak location — prefer the engine's exact km, fall back to the hottest trace bucket */
  const trace = sectional.effortTrace;
  const hottest = trace.reduce<EffortTracePoint | null>(
    (best, p) => (!best || p.watts > best.watts ? p : best),
    null
  );
  const peakKm = sectional.peakAtKm > 0 ? sectional.peakAtKm : hottest?.distKm ?? 0;
  const peakGrade = sectional.peakAtKm > 0 ? sectional.peakGradePct : hottest?.gradePct ?? 0;
  const peakPctFtp = Math.round((sectional.peakClimbWatts / ftp) * 100);

  /* ── Editorial copy ── */
  const character =
    aerobicPct >= 85
      ? { en: 'Aerobic', fr: 'Aérobie', intense: false }
      : intensePct >= 25
      ? { en: 'Intense', fr: 'Intense', intense: true }
      : tempoPlusPct >= 40
      ? { en: 'Tempo', fr: 'Tempo', intense: false }
      : { en: 'Mixed', fr: 'Variée', intense: false };

  const strong = (s: string) => <strong className="font-semibold text-ink">{s}</strong>;

  const lead = character.intense ? (
    isFr ? (
      <>{strong(f.pct(intensePct))} de la sortie dans le dur ({f.duration(intenseMin)}). </>
    ) : (
      <>{strong(`${intensePct}%`)} of your ride sits at a hard effort ({f.duration(intenseMin)}). </>
    )
  ) : !showWatts ? (
    isFr ? (
      <>{strong(f.pct(aerobicPct))} de la sortie à une allure confortable ({f.duration(aerobicMin)}). </>
    ) : (
      <>{strong(`${aerobicPct}%`)} of your ride stays at a comfortable pace ({f.duration(aerobicMin)}). </>
    )
  ) : isFr ? (
    <>{strong(f.pct(aerobicPct))} de la sortie en Z1–Z2 ({f.duration(aerobicMin)}). </>
  ) : (
    <>{strong(`${aerobicPct}%`)} of your ride stays in Z1–Z2 ({f.duration(aerobicMin)}). </>
  );

  const peakCue =
    peakGrade >= 2
      ? isFr
        ? `pente à ${f.num(peakGrade)}\u00A0% — mouline tôt.`
        : `a ${f.num(peakGrade)}% pitch — shift down early.`
      : isFr
      ? 'portion exposée — reste souple.'
      : 'an exposed stretch — stay tucked.';

  const peakSentence = isFr ? (
    <>
      Passage le plus exigeant {showWatts ? <>({strong(`${sectional.peakClimbWatts}\u00A0W`)} · {f.pct(peakPctFtp)} FTP)</> : null} au km{' '}
      {f.num(peakKm)}, sur une {peakCue}
    </>
  ) : (
    <>
      Toughest stretch {showWatts ? <>({strong(`${sectional.peakClimbWatts}\u00A0W`)} · {peakPctFtp}% FTP)</> : null} at km{' '}
      {f.num(peakKm)}, on {peakCue}
    </>
  );

  const zoneDominant = sectional.zoneShares.reduce((a, b) => (b.pctTime > a.pctTime ? b : a));
  const zoneInsight =
    zoneDominant.zone === 'Z1' || zoneDominant.zone === 'Z2'
      ? isFr
        ? 'Allure douce et régulière : tu peux tenir ce rythme longtemps sans puiser dans tes réserves.'
        : 'Easy, steady pace: sustainable all day without draining your legs.'
      : zoneDominant.zone === 'Z3'
      ? isFr
        ? 'Allure soutenue : ça consomme vite — pense à grignoter tôt et régulièrement.'
        : 'Brisk tempo: burns through energy faster — eat early and steadily.'
      : isFr
      ? 'Effort intense : la fatigue grimpe vite après 1 h. N’hésite pas à baisser un peu la vitesse cible.'
      : 'Hard effort: fatigue builds quickly past an hour — easing the pace a touch pays off.';

  /* ── Terrain bands ── */
  const bands = sectional.bands;
  const activeBands = bands.filter((b) => b.distanceKm >= 0.1 && b.pctDistance > 0);
  const domBand = activeBands.reduce<SectionalEffortBand | null>(
    (a, b) => (!a || b.pctDistance > a.pctDistance ? b : a),
    null
  );
  const easyBand = activeBands.find((b) => b.id === 'easy');
  const hardBand = activeBands.filter((b) => b.id !== 'easy').sort((a, b) => b.avgWatts - a.avgWatts)[0];
  const powerRatio = easyBand && hardBand ? hardBand.avgWatts / Math.max(1, easyBand.avgWatts) : 1;

  const terrainCopy =
    domBand && hardBand && easyBand && powerRatio >= 1.2
      ? isFr
        ? `${bandName(domBand.id, true)} : ${f.pct(domBand.pctDistance)} de la distance. ${bandName(hardBand.id, true)} demandent ${f.num(powerRatio)}× plus d’effort.`
        : `${bandName(domBand.id, false)} cover ${domBand.pctDistance}% of the distance. ${bandName(hardBand.id, false)} ask for ${f.num(powerRatio)}× the effort.`
      : isFr
      ? 'Effort homogène sur tout le parcours — garde une cadence tranquille.'
      : 'Even effort across the whole route — hold a steady rhythm.';

  return (
    <div className="space-y-4">
      {/* ─────────── EFFORT & ZONES ─────────── */}
      <div>
        <p className={EYEBROW}>{isFr ? 'Ta sortie sera' : 'Your ride will be'}</p>
        <h5 className="mt-1 text-[28px] leading-none font-rounded font-extrabold tracking-tight text-ink">
          {isFr ? character.fr : character.en}
        </h5>
        <p className="mt-2 text-xs font-body text-ink-secondary leading-relaxed tnum">
          {lead}
          {peakSentence}
        </p>

        <div className="mt-3">
          <ElevationBars
            trace={trace}
            ftp={ftp}
            peakKm={peakKm}
            peakLabel={showWatts ? `${sectional.peakClimbWatts} W` : sectional.peakZone}
            peakTheme={ZONE_THEME[sectional.peakZone]}
            windSectors={windSectors}
            isFr={isFr}
            fmtNum={f.num}
          />
        </div>

        <div className="mt-4 flex items-center justify-between gap-2">
          <p className={EYEBROW}>{isFr ? 'Temps par zone' : 'Time in zones'}</p>
          {showWatts && (
            <span className="text-[10px] font-rounded font-bold text-ink-muted tnum">FTP {ftp} W</span>
          )}
        </div>
        {/* Proportional 5-zone segmented pill histogram */}
        <div
          className="mt-2 mb-2.5 h-3.5 w-full rounded-full bg-chip dark:bg-white/10 p-0.5 flex items-stretch gap-0.5 overflow-hidden"
          onMouseLeave={() => setHoveredZone(null)}
          role="img"
          aria-label={isFr ? 'Répartition proportionnelle des zones de puissance' : 'Proportional power zone distribution'}
        >
          {ZONE_ORDER.map((z) => {
            const s = share(z);
            const p = s?.pctTime ?? 0;
            if (p <= 0) return null;
            const isActive = hoveredZone === z;
            return (
              <button
                key={z}
                type="button"
                style={{ flex: `${p} 1 0%` }}
                onMouseEnter={() => setHoveredZone(z)}
                onFocus={() => setHoveredZone(z)}
                onBlur={() => setHoveredZone(null)}
                title={`${z} ${zoneName(z)} · ${f.pct(p)} (${f.duration(s?.minutes ?? 0)})`}
                aria-label={`${z} ${zoneName(z)} ${f.pct(p)}`}
                className={`h-full min-w-[8px] rounded-full cursor-pointer transition-opacity focus:outline-none ${ZONE_FILL[z]} ${
                  hoveredZone && !isActive ? 'opacity-45' : 'opacity-100'
                }`}
              />
            );
          })}
        </div>
        <ul className="mt-1 space-y-1">
          {ZONE_ORDER.map((z) => {
            const s = share(z);
            const p = s?.pctTime ?? 0;
            const isHighlighted = hoveredZone === z;
            return (
              <li
                key={z}
                onMouseEnter={() => setHoveredZone(z)}
                onMouseLeave={() => setHoveredZone(null)}
                className={`px-2 py-1 -mx-2 rounded-sub-pod ring-2 ring-inset transition-colors ${
                  isHighlighted
                    ? 'ring-ink/30 dark:ring-white/35 bg-card/60'
                    : 'ring-transparent'
                } ${p === 0 ? 'opacity-50' : ''}`}
              >
                <div className="flex items-baseline justify-between gap-2 text-[11px] leading-tight">
                  <span className="font-rounded font-bold text-ink truncate">
                    {z} <span className="font-semibold text-ink-secondary">{zoneName(z)}</span>
                    {showWatts && s && (
                      <span className="font-semibold text-ink-muted tnum"> · {s.wattsRange.replace('W', '\u00A0W')}</span>
                    )}
                  </span>
                  <span className="font-rounded tnum whitespace-nowrap">
                    <span className="font-bold text-ink">{f.pct(p)}</span>
                    <span className="font-semibold text-ink-muted"> · {f.duration(s?.minutes ?? 0)}</span>
                  </span>
                </div>
                <div className="mt-1 h-1.5 rounded-full bg-chip overflow-hidden" aria-hidden="true">
                  {p > 0 && (
                    <div
                      className={`h-full rounded-full ${ZONE_FILL[z]}`}
                      style={{ width: `${p}%`, minWidth: 6 }}
                    />
                  )}
                </div>
              </li>
            );
          })}
        </ul>
        <p className="mt-2.5 text-[11px] font-body text-ink-secondary leading-relaxed">{zoneInsight}</p>
      </div>

      {/* ─────────── TERRAIN BANDS (only when varied terrain exists) ─────────── */}
      {activeBands.length > 1 && (
        <div>
          <div className="lane-divider mb-3" aria-hidden="true" />
          <p className={EYEBROW}>{isFr ? 'Où partent les watts' : 'Where the watts go'}</p>
          <p className="mt-1.5 text-xs font-body text-ink-secondary leading-relaxed tnum">{terrainCopy}</p>
          <ul className="mt-2">
            {activeBands.map((b, i) => (
              <li
                key={b.id}
                className={`flex items-center gap-3 py-2 ${i > 0 ? 'border-t border-ink/[0.08]' : ''}`}
              >
                <Badge
                  variant={ZONE_THEME[b.zone]}
                  size="sm"
                  className="min-w-[58px] justify-center tnum shrink-0"
                >
                  {showWatts ? `${b.avgWatts} W` : b.zone}
                </Badge>
                <div className="min-w-0 flex-1">
                  <div className="flex items-baseline justify-between gap-2">
                    <span className="text-[13px] font-rounded font-bold text-ink leading-tight truncate">
                      {bandName(b.id, isFr)}
                    </span>
                    <span className="text-[13px] font-rounded font-bold text-ink tnum whitespace-nowrap">
                      {f.num(b.distanceKm)}&nbsp;km
                    </span>
                  </div>
                  <div className="mt-0.5 text-[11px] font-rounded font-semibold text-ink-muted tnum leading-snug">
                    {`${f.pct(b.pctDistance)} · ${f.num(b.avgSpeedKmH)}\u00A0km/h`}
                  </div>
                </div>
              </li>
            ))}
          </ul>
        </div>
      )}

      {/* ─────────── SURFACE & TYRE SUITABILITY ─────────── */}
      {surfaceSlot && (
        <div>
          <div className="lane-divider mb-3" aria-hidden="true" />
          {surfaceSlot}
        </div>
      )}
    </div>
  );
};
