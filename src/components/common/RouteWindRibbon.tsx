import React, { useMemo } from 'react';
import type { RouteSectorForecast } from '../../services/routeWeatherService';
import { classifySectorWind, RouteSectorWindCategory } from '../../utils/routeConditions';

export interface RouteWindRibbonProps {
  sectors: RouteSectorForecast[];
  lang: 'en' | 'fr';
  /** Currently scrubbed/hovered distance along route (km) for synchronized highlighting. */
  activeKm?: number | null;
  /** Callback when hovering/focusing a sector on the ribbon. */
  onHoverSector?: (sector: RouteSectorForecast | null) => void;
  /** Compact height variant for dense cards. */
  compact?: boolean;
  /** Show the mini legend row underneath. Defaults to true. */
  showLegend?: boolean;
}

const CATEGORY_STYLE: Record<
  RouteSectorWindCategory,
  { bg: string; text: string; ring: string }
> = {
  headwind: {
    bg: 'bg-rose-500/20 dark:bg-rose-500/28',
    text: 'text-rose-700 dark:text-rose-300',
    ring: 'ring-rose-500/60',
  },
  'cross-headwind': {
    bg: 'bg-amber-500/22 dark:bg-amber-500/28',
    text: 'text-amber-800 dark:text-amber-300',
    ring: 'ring-amber-500/60',
  },
  crosswind: {
    bg: 'bg-sky-500/16 dark:bg-sky-400/22',
    text: 'text-sky-700 dark:text-sky-300',
    ring: 'ring-sky-500/55',
  },
  'cross-tailwind': {
    bg: 'bg-emerald-500/18 dark:bg-emerald-400/22',
    text: 'text-emerald-700 dark:text-emerald-300',
    ring: 'ring-emerald-500/55',
  },
  tailwind: {
    bg: 'bg-emerald-500/24 dark:bg-emerald-400/30',
    text: 'text-emerald-800 dark:text-emerald-300',
    ring: 'ring-emerald-500/65',
  },
  calm: {
    bg: 'bg-chip dark:bg-white/10',
    text: 'text-ink-muted',
    ring: 'ring-ink/30 dark:ring-white/30',
  },
};

export function resolveSectorCategory(sector: RouteSectorForecast): RouteSectorWindCategory {
  if (sector.windCategory) return sector.windCategory;
  const rel =
    typeof sector.relativeWindAngleDeg === 'number'
      ? sector.relativeWindAngleDeg
      : sector.windDirectionDegrees - sector.bearingDeg;
  return classifySectorWind(sector.windSpeedKmH, rel);
}

/**
 * Arrow rotation in degrees where base arrow points RIGHT (→ = 0°):
 * 0° relative (headwind) => 180° (← pushing back against rider)
 * ±180° relative (tailwind) => 0° (→ pushing rider forward)
 * +90° relative (from right) => -90° (↑)
 * -90° relative (from left) => +90° (↓)
 */
export function resolveWindArrowRotationDeg(sector: RouteSectorForecast): number {
  const rel =
    typeof sector.relativeWindAngleDeg === 'number'
      ? sector.relativeWindAngleDeg
      : sector.windDirectionDegrees - sector.bearingDeg;
  return Math.round(180 + rel);
}

export function formatSectorWindShort(
  sector: RouteSectorForecast,
  lang: 'en' | 'fr'
): string {
  const isFr = lang === 'fr';
  const cat = resolveSectorCategory(sector);
  const spd = Math.round(sector.windSpeedKmH);
  const effHw = Math.round(Math.abs(sector.effectiveHeadwindKmH));
  if (cat === 'calm') {
    return isFr ? `Calme (${spd} km/h)` : `Calm (${spd} km/h)`;
  }
  if (cat === 'headwind') {
    return isFr ? `Face ${effHw} km/h` : `Head ${effHw} km/h`;
  }
  if (cat === 'cross-headwind') {
    return isFr ? `3/4 face ${spd} km/h` : `Cross-head ${spd} km/h`;
  }
  if (cat === 'crosswind') {
    return isFr ? `Travers ${spd} km/h` : `Cross ${spd} km/h`;
  }
  if (cat === 'cross-tailwind') {
    return isFr ? `3/4 dos ${spd} km/h` : `Cross-tail ${spd} km/h`;
  }
  return isFr ? `Dos ${effHw} km/h` : `Tail ${effHw} km/h`;
}

export const RouteWindRibbon: React.FC<RouteWindRibbonProps> = ({
  sectors,
  lang,
  activeKm = null,
  onHoverSector,
  compact = false,
  showLegend = true,
}) => {
  const isFr = lang === 'fr';

  const totalDist = useMemo(
    () => Math.max(0.5, sectors.reduce((sum, s) => sum + Math.max(0.1, s.distanceKm), 0)),
    [sectors]
  );

  if (!sectors.length) return null;

  return (
    <div
      className="select-none"
      onMouseLeave={() => onHoverSector?.(null)}
    >
      {/* Dedicated Wind Ribbon synced 1:1 horizontally with elevation profile */}
      <div
        role="img"
        aria-label={
          isFr
            ? 'Ruban de vent le long du parcours : rouge vent de face, bleu travers, vert vent de dos'
            : 'Wind ribbon along the route: red headwind, blue crosswind, green tailwind'
        }
        className={`w-full flex items-stretch gap-[2px] rounded-full overflow-hidden p-[2px] bg-chip/60 dark:bg-white/[0.06] ${
          compact ? 'h-6' : 'h-7'
        }`}
      >
        {sectors.map((sec) => {
          const cat = resolveSectorCategory(sec);
          const style = CATEGORY_STYLE[cat];
          const rotDeg = resolveWindArrowRotationDeg(sec);
          const estSpeed = Math.round(sec.estimatedSpeedKmH ?? sec.effectiveSpeedKmH);
          const isActive =
            typeof activeKm === 'number' &&
            activeKm >= sec.startKm - 0.05 &&
            activeKm <= sec.endKm + 0.05;
          const weightPct = (Math.max(0.1, sec.distanceKm) / totalDist) * 100;
          const label = `KM ${sec.startKm}–${sec.endKm} · ${formatSectorWindShort(
            sec,
            lang
          )} · ~${estSpeed} km/h`;

          return (
            <button
              key={sec.index}
              type="button"
              style={{ flex: `${weightPct} 1 0%` }}
              onMouseEnter={() => onHoverSector?.(sec)}
              onFocus={() => onHoverSector?.(sec)}
              onBlur={() => onHoverSector?.(null)}
              title={label}
              aria-label={label}
              className={`h-full min-w-[14px] rounded-full flex items-center justify-center gap-0.5 px-1 transition-all cursor-pointer focus:outline-none ${
                style.bg
              } ${style.text} ${
                isActive ? `ring-2 ring-inset ${style.ring} brightness-95 dark:brightness-110` : ''
              }`}
            >
              {cat === 'calm' ? (
                <span className="w-1.5 h-1.5 rounded-full bg-current opacity-55" />
              ) : (
                <svg
                  viewBox="0 0 14 14"
                  className={`${compact ? 'w-3 h-3' : 'w-3.5 h-3.5'} shrink-0`}
                  style={{ transform: `rotate(${rotDeg}deg)` }}
                  fill="none"
                  aria-hidden="true"
                >
                  <path
                    d="M2.5 7H11.5M11.5 7L8 3.5M11.5 7L8 10.5"
                    stroke="currentColor"
                    strokeWidth="1.9"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  />
                </svg>
              )}
              {!compact && sectors.length <= 8 && cat !== 'calm' && (
                <span className="hidden sm:inline text-[9.5px] font-rounded font-bold tnum leading-none opacity-90">
                  {Math.round(sec.windSpeedKmH)}
                </span>
              )}
            </button>
          );
        })}
      </div>

      {showLegend && (
        <div className="mt-1.5 flex items-center justify-between gap-2 text-[10px] font-rounded font-semibold text-ink-muted flex-wrap">
          <div className="flex items-center gap-2.5">
            <span className="inline-flex items-center gap-1">
              <span className="w-2 h-2 rounded-full bg-rose-500/75" />
              <span>{isFr ? '← Face' : '← Head'}</span>
            </span>
            <span className="inline-flex items-center gap-1">
              <span className="w-2 h-2 rounded-full bg-amber-500/75" />
              <span>{isFr ? '↙ 3/4' : '↙ Cross-head'}</span>
            </span>
            <span className="inline-flex items-center gap-1">
              <span className="w-2 h-2 rounded-full bg-sky-500/75" />
              <span>{isFr ? '↕ Travers' : '↕ Cross'}</span>
            </span>
            <span className="inline-flex items-center gap-1">
              <span className="w-2 h-2 rounded-full bg-emerald-500/75" />
              <span>{isFr ? '→ Dos' : '→ Tail'}</span>
            </span>
          </div>
          <span className="text-[9.5px] text-ink-muted/85">
            {isFr ? 'Vent prévu (est.)' : 'Forecast wind (est.)'}
          </span>
        </div>
      )}
    </div>
  );
};
