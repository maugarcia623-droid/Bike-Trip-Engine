import React from 'react';
import { Button } from "@/components/arc/button/button";
import type { FreeWebToolId } from '../../utils/toolCatalog';
import { TripProfile } from '../../types/trip';
import { RiderBikeSpecs } from '../../types/specs';
import { loadRiderBikeSpecs } from '../../utils/specsStorage';
import { PhysicsCalculationResult } from '../../types/trip';
import { ReverseTimelineCalculation } from '../../utils/timeline';
import { StageAmenity } from '../../types/amenities';
import { RideBriefData, RideBriefPriorityIconKey } from '../../utils/rideBrief';
import { SenderBaseline } from '../../utils/planShare';
import { copyShortPlanShareUrl } from '../../services/planShareService';
import { trackCadenceEvent } from '../../utils/analytics';
import { downloadTripGpx, downloadTripTcx } from '../../utils/gpxExporter';
import { downloadTripFit } from '../../utils/fitExporter';
import {
  ENABLED_HEADUNIT_PROVIDERS,
  fetchHeadUnitStatuses,
  getCachedHeadUnitStatuses,
  HEADUNIT_PUSH_ENABLED,
  HeadUnitProvider,
  HeadUnitStatuses,
  pushCourseToHeadUnit,
  startHeadUnitOAuthConnect,
  subscribeHeadUnitStatuses,
} from '../../services/headUnitIntegration';
import {
  CHIP_RING_BASE,
  CHIP_TOKENS,
  YELLOW_VEST_SOLID_CTA_CLASSES,
  ChipTheme,
} from '../../tokens/chipTokens';
import { useTranslation, getLocalizedTripMeta } from '../../context/LanguageContext';
import {
  getStationaryRecoveryRuleForTrip,
  resolveEffectiveRestStopMinutes,
} from '../../utils/stationaryRecovery';
import { Badge } from '../common/Badge';
import { CadenceInsight } from '../common/CadenceInsight';
import { IconBadge } from '../common/IconBadge';
import { Collapsible } from '../common/Collapsible';
import {
  ReadinessGauge,
  RideReadinessPanel,
  RideReadinessBreakdown,
} from './RideReadinessGauge';
import {
  ReadinessActionCard,
  ReadinessActionAppliedInfo,
} from './ReadinessActionCard';
import type { ReadinessActionKind } from '../../utils/rideReadiness';
import {
  ChevronDown,
  Moon,
  Flashlight,
  Wind,
  CloudRain,
  Sun,
  Utensils,
  Gauge,
  TriangleAlert,
  ThermometerSimple,
  Compass,
  CheckCircle2,
  Coffee,
  ArrowCounterClockwise,
  ArrowRight,
  ArrowUpRight,
  SlidersHorizontal,
  Link2,
  Newspaper,
  X,
  Play,
  ShareNetwork,
  Download,
  Map as MapIcon,
  Printer,
  Send,
  Flame,
  Check,
  ShieldCheck,
} from '@/components/icons';

export interface RideBriefCardProps {
  trip: TripProfile;
  physics: PhysicsCalculationResult;
  timeline: ReverseTimelineCalculation;
  riderSpecs?: RiderBikeSpecs;
  amenities?: StageAmenity[];
  brief: RideBriefData;
  isExpanded: boolean;
  onToggleExpand: () => void;
  layout?: 'full' | 'sidecar';
  partnerSyncSlot?: React.ReactNode;
  senderBaseline?: SenderBaseline;
  onOpenTools?: (tab?: FreeWebToolId) => void;
  onUpdateTrip?: (updated: TripProfile) => void;
  onUpdateRiderSpecs?: (updated: RiderBikeSpecs) => void;
  onSelectBike?: (bikeId: string) => void;
  onOpenSpecs?: () => void;
  onOpenConfigurator?: () => void;
  onJumpToSection?: (sectionId: string) => void;
  onStartRideMode?: () => void;
  onPrint?: () => void;
  onShareReceipt?: () => void;
}

function getPriorityIcon(key: RideBriefPriorityIconKey) {
  switch (key) {
    case 'lights':
      return Moon;
    case 'blocker':
      return TriangleAlert;
    case 'tyre':
      return Gauge;
    case 'wind':
      return Wind;
    case 'rain':
      return CloudRain;
    case 'sun':
      return Sun;
    case 'fuel':
    default:
      return Utensils;
  }
}

export const RideBriefCard: React.FC<RideBriefCardProps> = ({
  trip,
  physics,
  timeline,
  riderSpecs,
  amenities,
  brief,
  isExpanded,
  onToggleExpand,
  layout = 'full',
  partnerSyncSlot,
  senderBaseline,
  onOpenTools: _onOpenTools,
  onUpdateTrip,
  onUpdateRiderSpecs,
  onSelectBike,
  onOpenSpecs,
  onOpenConfigurator,
  onJumpToSection,
  onStartRideMode,
  onPrint,
  onShareReceipt,
}) => {
  const isSidecar = layout === 'sidecar';
  const effectiveExpanded = isSidecar ? true : isExpanded;
  const { lang, t } = useTranslation();
  const isFr = lang === 'fr';
  const meta = getLocalizedTripMeta(trip, lang);

  const [showReadinessBreakdown, setShowReadinessBreakdown] = React.useState(false);
  const [activeReadinessAction, setActiveReadinessAction] = React.useState<ReadinessActionKind | null>(null);
  const [appliedFeedback, setAppliedFeedback] = React.useState<ReadinessActionAppliedInfo | null>(null);
  const [copiedPlanLink, setCopiedPlanLink] = React.useState(false);
  const [isCopyingPlanLink, setIsCopyingPlanLink] = React.useState(false);
  const [showExportMenu, setShowExportMenu] = React.useState(false);
  const [includeFitFuelCues, setIncludeFitFuelCues] = React.useState(true);
  const [headUnitStatuses, setHeadUnitStatuses] = React.useState<HeadUnitStatuses>(() =>
    getCachedHeadUnitStatuses()
  );
  const [pushingProvider, setPushingProvider] = React.useState<HeadUnitProvider | null>(null);
  const [exportFeedback, setExportFeedback] = React.useState<{ kind: 'ok' | 'err'; msg: string } | null>(null);
  const exportToastTimerRef = React.useRef<ReturnType<typeof setTimeout> | null>(null);
  const readiness = brief.readiness;
  const effectiveSpecs = riderSpecs ?? loadRiderBikeSpecs();
  const rawPlannedLongStopMin = Math.max(0, Math.round(Number(trip.ruleSettings?.plannedLongStopMin ?? 0)));
  const recoveryRule = getStationaryRecoveryRuleForTrip(trip, brief.leaveByHHMM);
  const plannedLongStopMin = resolveEffectiveRestStopMinutes(rawPlannedLongStopMin, recoveryRule);

  React.useEffect(() => {
    setActiveReadinessAction(null);
    setAppliedFeedback(null);
    setShowExportMenu(false);
  }, [trip.id]);

  React.useEffect(() => {
    return () => {
      if (exportToastTimerRef.current) {
        clearTimeout(exportToastTimerRef.current);
      }
    };
  }, []);

  React.useEffect(() => {
    const unsub = subscribeHeadUnitStatuses(() => {
      setHeadUnitStatuses(getCachedHeadUnitStatuses());
    });
    return () => {
      unsub();
    };
  }, []);

  React.useEffect(() => {
    if (!showExportMenu || !HEADUNIT_PUSH_ENABLED) return;
    void fetchHeadUnitStatuses().then((next) => setHeadUnitStatuses(next));
  }, [showExportMenu]);

  React.useEffect(() => {
    if (!showExportMenu) return;
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setShowExportMenu(false);
      }
    };
    document.addEventListener('keydown', handleKeyDown);
    return () => document.removeEventListener('keydown', handleKeyDown);
  }, [showExportMenu]);

  const showExportToast = (kind: 'ok' | 'err', msg: string) => {
    if (exportToastTimerRef.current) {
      clearTimeout(exportToastTimerRef.current);
    }
    setExportFeedback({ kind, msg });
    exportToastTimerRef.current = setTimeout(() => {
      setExportFeedback(null);
    }, 2400);
  };

  const runFileExport = (formatLabel: string, exporter: () => void) => {
    try {
      exporter();
      setShowExportMenu(false);
      showExportToast(
        'ok',
        isFr ? `${formatLabel} téléchargé` : `${formatLabel} downloaded`
      );
    } catch (err) {
      showExportToast(
        'err',
        err instanceof Error
          ? err.message
          : isFr
          ? `Export ${formatLabel} indisponible`
          : `${formatLabel} export unavailable`
      );
    }
  };

  const handleTriggerReadinessAction = (actionKind: ReadinessActionKind) => {
    setAppliedFeedback(null);
    setActiveReadinessAction((prev) => (prev === actionKind ? null : actionKind));
  };

  const handleCopyGroupLink = async () => {
    if (isCopyingPlanLink) return;
    setIsCopyingPlanLink(true);
    try {
      const { copied } = await copyShortPlanShareUrl(
        trip,
        {
          leaveByHHMM: brief.leaveByHHMM,
          arrivalHHMM: brief.arrivalHHMM,
          goStatus: brief.verdict,
          bikeName: brief.bikeName,
          senderBaseline,
        },
        {
          promptLabel: isFr ? 'Copiez le lien du plan :' : 'Copy ride plan link:',
        }
      );
      if (copied) {
        setCopiedPlanLink(true);
        trackCadenceEvent('plan_link_shared', { source: 'ride_brief' });
        window.setTimeout(() => setCopiedPlanLink(false), 2400);
      }
    } finally {
      setIsCopyingPlanLink(false);
    }
  };

  const loopComp = brief.loopComparison;
  const showLoopBadge = Boolean(
    loopComp?.isLoop &&
      loopComp.recommendedDirection !== 'neutral' &&
      loopComp.minutesSaved >= 2
  );

  const getPriorityTarget = (
    id: string,
    iconKey: RideBriefPriorityIconKey
  ): { sectionId: string; label: string } => {
    if (iconKey === 'tyre' || iconKey === 'lights') {
      return { sectionId: 'bento-checklist', label: isFr ? 'Check-list' : 'Checklist' };
    }
    if (iconKey === 'blocker') {
      if (id.includes('water') || id.includes('resupply') || id.includes('gap')) {
        return { sectionId: 'bento-resupply', label: isFr ? 'Ravito' : 'Resupply' };
      }
      return { sectionId: 'bento-timeline', label: isFr ? 'Horaires' : 'Schedule' };
    }
    if (iconKey === 'wind' || iconKey === 'rain' || iconKey === 'sun') {
      return { sectionId: 'bento-weather', label: isFr ? 'Météo' : 'Weather' };
    }
    return { sectionId: 'bento-nutrition', label: isFr ? 'Nutrition' : 'Fuel' };
  };

  return (
    <section
      id="ride-brief-card"
      data-testid="ride-brief-card"
      aria-label={isFr ? 'Briefing départ' : 'Ride brief'}
      onClick={!effectiveExpanded ? onToggleExpand : undefined}
      className={`w-full ${isSidecar ? 'mb-0 h-full flex flex-col' : 'mb-3 sm:mb-4 lg:mb-5'} rounded-card bg-card p-3.5 sm:p-5 ${isSidecar ? 'lg:p-5' : 'lg:px-6 lg:py-5'} shadow-xs transition-colors ${
        !effectiveExpanded ? 'cursor-pointer' : ''
      }`}
    >
      {/* ── Header Row ── */}
      <div className="flex items-start sm:items-center justify-between gap-3">
        <div className="flex flex-wrap items-center gap-x-2.5 gap-y-1.5 min-w-0 flex-1">
          <div className="flex items-center gap-2.5 min-w-0 w-full">
            <IconBadge
              theme="purple"
              icon={Newspaper}
              size="md"
              shape="circle"
              className="shrink-0"
            />
            <div className="flex flex-col gap-0.5 min-w-0 flex-1">
              <h2 className="text-lg font-bold tracking-tight text-ink font-sans shrink-0">
                {isFr ? 'Briefing départ' : 'Ride brief'}
              </h2>
              <span className="text-[13px] font-medium text-ink-muted font-body leading-snug truncate">
                {meta.name} · {brief.archetypeLabel}
              </span>
            </div>
          </div>

          {!effectiveExpanded && (
            <Button
              variant="ghost"
              size="sm"
              type="button"
              onClick={(e) => {
                e.stopPropagation();
                onToggleExpand();
              }}
              aria-label={isFr ? 'Déplier le briefing départ' : 'Expand ride brief'}
              className="inline-flex items-center gap-2 rounded-full bg-pod hover:bg-chip px-3 py-1.5 min-h-[44px] sm:min-h-[32px] sm:px-2.5 sm:py-1 text-xs font-semibold text-ink tnum max-w-full cursor-pointer transition-colors"
            >
              <span className="whitespace-nowrap font-bold">{readiness.label}</span>
              <span className="text-ink-muted font-medium">·</span>
              <span className="min-w-0 truncate font-medium text-ink-secondary">
                {readiness.topLift?.tip || brief.priorities[0]?.headline || brief.headline}
              </span>
            </Button>
          )}
        </div>

        <div className="flex items-center gap-2.5 shrink-0">
          {!effectiveExpanded && (
            <span
              className="inline-flex items-center shrink-0"
              title={`${isFr ? 'Prêt à partir' : 'Ride readiness'} · ${readiness.label}`}
            >
              <ReadinessGauge
                score={readiness.score}
                level={readiness.level}
                label={readiness.label}
                size={40}
                showIcon={false}
              />
            </span>
          )}

          {!isSidecar && (
            <Button
              variant="ghost"
              type="button"
              onClick={(e) => {
                e.stopPropagation();
                onToggleExpand();
              }}
              aria-expanded={effectiveExpanded}
              aria-controls="ride-brief-body"
              data-testid="ride-brief-toggle"
              aria-label={
                effectiveExpanded
                  ? isFr
                    ? 'Réduire le briefing départ'
                    : 'Collapse ride brief'
                  : isFr
                  ? 'Déplier le briefing départ'
                  : 'Expand ride brief'
              }
              className="w-11 h-11 md:w-9 md:h-9 p-0 rounded-full bg-pod hover:bg-chip text-ink flex items-center justify-center transition-colors shrink-0"
            >
              <ChevronDown
                className={`w-4 h-4 transition-transform duration-300 ${
                  effectiveExpanded ? 'rotate-180' : ''
                }`}
              />
            </Button>
          )}
        </div>
      </div>

      {/* ── Collapsible Body (Decision Summary Layer) ── */}
      <Collapsible
        open={effectiveExpanded}
        id="ride-brief-body"
        allowOverflowWhenOpen
        className={isSidecar ? 'flex-1' : ''}
        innerClassName={isSidecar ? 'pt-3.5 h-full flex flex-col justify-between' : 'pt-4 md:pt-3.5'}
      >
        <div>
        {/* Top Row: Plain-Language Verdict + Readiness Gauge */}
        <div
          className={
            isSidecar
              ? 'flex flex-col gap-3.5'
              : 'grid grid-cols-1 md:grid-cols-[minmax(0,1fr)_320px] md:items-center gap-4 md:gap-5'
          }
        >
          <div className="flex-1 min-w-0 flex flex-col justify-center gap-1.5">
            <h3 className={`${isSidecar ? 'text-xl sm:text-[22px]' : 'text-2xl sm:text-[26px]'} leading-[1.15] font-bold tracking-tight text-ink font-sans`}>
              {brief.headline}
            </h3>
            <p className={`${isSidecar ? 'text-xs sm:text-[13px]' : 'text-sm'} font-medium text-ink-secondary font-body leading-snug max-w-3xl`}>
              {brief.narrativeSummary}
            </p>
            {brief.companionNote && (
              <CadenceInsight
                compact
                tone={
                  brief.companionNote.icon === 'flame'
                    ? 'amber'
                    : brief.companionNote.icon === 'wind' || brief.companionNote.icon === 'thermometer'
                    ? 'sky'
                    : 'cadence'
                }
                headline={brief.companionNote.text}
                className="mt-1 max-w-3xl"
              />
            )}
            {brief.conditionsSummary && (
              <p className="text-[11px] font-body text-ink-muted leading-snug max-w-3xl">
                {brief.windTerrainAlert?.estimationNote ??
                  (isFr
                    ? 'Durée et heure d’arrivée estimées selon le relief et le vent prévu en terrain dégagé.'
                    : 'Duration and finish time are estimated from route hills and open-air wind forecast.')}
              </p>
            )}
          </div>

          <div className="min-w-0">
            <RideReadinessPanel
              readiness={readiness}
              isFr={isFr}
              showBreakdown={showReadinessBreakdown}
              onToggleBreakdown={() => setShowReadinessBreakdown((v) => !v)}
              breakdownId="ride-readiness-breakdown"
              activeAction={activeReadinessAction}
              onTriggerAction={onUpdateTrip ? handleTriggerReadinessAction : undefined}
              actionCardId="ride-readiness-action"
            />
          </div>
        </div>

        {/* Guided Readiness Action Prompt Card */}
        <Collapsible
          open={Boolean(activeReadinessAction && onUpdateTrip)}
          id="ride-readiness-action"
          innerClassName="pt-4 md:pt-3.5"
        >
          {activeReadinessAction && onUpdateTrip && (
            <ReadinessActionCard
              action={activeReadinessAction}
              trip={trip}
              physics={physics}
              timeline={timeline}
              riderSpecs={effectiveSpecs}
              amenities={amenities}
              brief={brief}
              lang={lang === 'fr' ? 'fr' : 'en'}
              onUpdateTrip={onUpdateTrip}
              onUpdateRiderSpecs={onUpdateRiderSpecs}
              onSelectBike={onSelectBike}
              onOpenSpecs={onOpenSpecs}
              onOpenConfigurator={onOpenConfigurator}
              onJumpToSection={onJumpToSection}
              onApplied={(info) => {
                setActiveReadinessAction(null);
                setAppliedFeedback(info);
              }}
              onClose={() => setActiveReadinessAction(null)}
            />
          )}
        </Collapsible>

        {/* Confirmation + Undo strip after applying a readiness recommendation */}
        {appliedFeedback && (
          <div
            data-testid="readiness-applied-banner"
            className="mt-3.5 rounded-pod bg-emerald-50 dark:bg-emerald-950/35 ring-1 ring-inset ring-emerald-500/30 px-3.5 py-2.5 flex flex-wrap items-center justify-between gap-2.5"
          >
            <div className="flex items-center gap-2 min-w-0">
              <CheckCircle2 className="w-4 h-4 text-emerald-600 dark:text-emerald-400 shrink-0" />
              <span className="text-xs font-semibold font-body text-ink leading-snug">
                {appliedFeedback.summary}
              </span>
            </div>
            <div className="flex items-center gap-1.5 shrink-0">
              {appliedFeedback.jumpSectionId && onJumpToSection && (
                <button
                  type="button"
                  onClick={() => onJumpToSection(appliedFeedback.jumpSectionId!)}
                  className="inline-flex items-center gap-1 rounded-full bg-card hover:bg-chip px-2.5 py-1 text-[11px] font-bold font-rounded text-ink transition-colors cursor-pointer"
                >
                  <span>{appliedFeedback.jumpLabel || (isFr ? 'Voir' : 'View')}</span>
                  <ArrowRight className="w-3 h-3" />
                </button>
              )}
              {appliedFeedback.previousTrip && onUpdateTrip && (
                <button
                  type="button"
                  onClick={() => {
                    onUpdateTrip(appliedFeedback.previousTrip!);
                    setAppliedFeedback(null);
                  }}
                  className="inline-flex items-center gap-1 rounded-full bg-card hover:bg-chip px-2.5 py-1 text-[11px] font-bold font-rounded text-ink-secondary hover:text-ink transition-colors cursor-pointer"
                >
                  <ArrowCounterClockwise className="w-3 h-3" />
                  <span>{isFr ? 'Annuler' : 'Undo'}</span>
                </button>
              )}
              <button
                type="button"
                onClick={() => setAppliedFeedback(null)}
                aria-label={isFr ? 'Fermer' : 'Dismiss'}
                className="w-6 h-6 rounded-full hover:bg-card/80 text-ink-muted hover:text-ink flex items-center justify-center cursor-pointer"
              >
                <X className="w-3.5 h-3.5" />
              </button>
            </div>
          </div>
        )}

        {/* Readiness breakdown (per-factor scores) */}
        <Collapsible
          open={showReadinessBreakdown}
          id="ride-readiness-breakdown"
          innerClassName="pt-4 md:pt-3.5"
        >
          <RideReadinessBreakdown
            readiness={readiness}
            isFr={isFr}
            activeAction={activeReadinessAction}
            onTriggerAction={onUpdateTrip ? handleTriggerReadinessAction : undefined}
          />
        </Collapsible>

        {/* Clickable Priority Rows — jump straight to Layer 2 canonical tab */}
        <div
          className={
            isSidecar
              ? 'mt-4 md:mt-3.5 grid grid-cols-1 gap-1.5'
              : 'mt-4 md:mt-3.5 grid grid-cols-1 md:grid-cols-3 gap-2.5 md:gap-4'
          }
        >
          {brief.priorities.map((item) => {
            const PriorityIcon =
              item.id === 'visibility-twilight'
                ? Flashlight
                : getPriorityIcon(item.iconKey);
            const target = getPriorityTarget(item.id, item.iconKey);
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => onJumpToSection?.(target.sectionId)}
                className="group w-full flex items-center gap-3 min-w-0 px-2.5 py-2 rounded-pod hover:bg-pod transition-colors text-left cursor-pointer focus:outline-none focus-visible:ring-2 focus-visible:ring-inset focus-visible:ring-ink/30"
              >
                <IconBadge
                  theme={item.theme}
                  icon={PriorityIcon}
                  size="lg"
                  shape="circle"
                  className="shrink-0"
                />
                <div className="min-w-0 flex-1 flex flex-col gap-0.5">
                  <p className="text-[14px] font-bold text-ink font-rounded leading-[1.3]">
                    {item.headline}
                  </p>
                  <p className="text-[12px] font-medium text-ink-muted font-body leading-[1.3] line-clamp-1">
                    {item.detail}
                  </p>
                </div>
                {onJumpToSection && (
                  <span className="inline-flex items-center gap-1 rounded-full bg-pod group-hover:bg-chip px-2.5 py-1 text-[11px] font-rounded font-semibold text-ink-muted group-hover:text-ink transition-colors shrink-0">
                    <span>{target.label}</span>
                    <ArrowUpRight className="w-3 h-3 shrink-0 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5" />
                  </span>
                )}
              </button>
            );
          })}
        </div>

        {/* Optional Multi-Player Group Sync Check Slot */}
        {partnerSyncSlot && <div className="mt-4">{partnerSyncSlot}</div>}
        </div>

        <div className="mt-4 pt-3 border-t border-dashed border-ink/15 dark:border-white/15 flex flex-col gap-2.5">
          {/* Active Schedule Modifiers (only rendered when triggered) */}
          {(plannedLongStopMin > 0 || recoveryRule.isRestricted || showLoopBadge) && (
            <div className="flex flex-wrap items-center gap-2 min-w-0">
              {plannedLongStopMin > 0 && (
                <button
                  type="button"
                  onClick={() => onUpdateTrip && handleTriggerReadinessAction('effort-load')}
                  className="inline-flex cursor-pointer active:scale-[0.98] transition-transform"
                  title={isFr ? 'Modifier ou retirer la pause longue' : 'Adjust or remove planned stop'}
                >
                  <Badge variant="amber" size="md" icon={Coffee} className="tnum">
                    {isFr ? `Pause ${plannedLongStopMin} min` : `${plannedLongStopMin} min stop`}
                  </Badge>
                </button>
              )}

              {recoveryRule.isRestricted && (
                <Badge
                  variant="sky"
                  size="md"
                  icon={ThermometerSimple}
                  className="tnum"
                  title={
                    isFr
                      ? 'Départ hivernal avant l’aube : pauses ≤ 5 min max et pauses déjeuner (30 min+) désactivées'
                      : 'Pre-dawn winter start: rest stops capped at 5 min max and 30-min+ lunch breaks disabled'
                  }
                >
                  {isFr ? 'Pauses ≤ 5 min (hiver avant l’aube)' : 'Stops ≤ 5 min (pre-dawn winter)'}
                </Badge>
              )}

              {showLoopBadge && loopComp && (
                <Badge variant="emerald" size="md" icon={Compass} className="tnum">
                  {loopComp.recommendedDirection === 'reverse'
                    ? isFr
                      ? `Sens inverse (−${loopComp.minutesSaved} min)`
                      : `Flip loop (−${loopComp.minutesSaved} min)`
                    : isFr
                    ? `Sens normal (−${loopComp.minutesSaved} min)`
                    : `Default dir (−${loopComp.minutesSaved} min)`}
                </Badge>
              )}
            </div>
          )}

          {/* Layer 1 Actions: Start Ride + Trip Setup + Export & Print + Partner Share */}
          <div className="relative flex flex-wrap items-center gap-2 min-w-0">
            {onStartRideMode && (
              <Button
                variant="primary"
                size="sm"
                type="button"
                data-testid="ride-brief-start-ride-btn"
                onClick={onStartRideMode}
                className={`min-h-[40px] sm:h-9 sm:min-h-0 px-3.5 rounded-full text-xs font-rounded font-bold inline-flex items-center gap-1.5 transition-all active:scale-[0.98] cursor-pointer shadow-xs ${YELLOW_VEST_SOLID_CTA_CLASSES}`}
              >
                <Play className="w-3.5 h-3.5 shrink-0 fill-current" />
                <span>{isFr ? 'Démarrer' : 'Start ride'}</span>
              </Button>
            )}

            {onOpenConfigurator && (
              <Button
                variant="ghost"
                size="sm"
                type="button"
                onClick={onOpenConfigurator}
                className="min-h-[40px] sm:h-9 sm:min-h-0 px-3.5 rounded-full bg-pod hover:bg-chip text-ink text-xs font-rounded font-semibold inline-flex items-center gap-1.5 transition-colors cursor-pointer"
              >
                <SlidersHorizontal className="w-3.5 h-3.5 shrink-0" />
                <span>{t('navConfigurator')}</span>
              </Button>
            )}

            {/* Export & Print Popover Trigger (matches iOS Ride Brief bar) */}
            <div className="relative">
              <Button
                variant="ghost"
                size="sm"
                type="button"
                data-testid="ride-brief-export-btn"
                onClick={() => setShowExportMenu((v) => !v)}
                aria-expanded={showExportMenu}
                aria-haspopup="menu"
                className="min-h-[40px] sm:h-9 sm:min-h-0 px-3.5 rounded-full bg-pod hover:bg-chip text-ink text-xs font-rounded font-semibold inline-flex items-center gap-1.5 transition-colors cursor-pointer"
              >
                <ShareNetwork className="w-3.5 h-3.5 shrink-0" />
                <span>{isFr ? 'Exporter' : 'Export & Print'}</span>
              </Button>

              {showExportMenu && (() => {
                const pinnedStopCount = trip.pinnedAmenities?.length || 0;
                const stopSuffix =
                  pinnedStopCount > 0
                    ? isFr
                      ? ` · ${pinnedStopCount} arrêt${pinnedStopCount > 1 ? 's' : ''}`
                      : ` · ${pinnedStopCount} stop${pinnedStopCount > 1 ? 's' : ''}`
                    : '';

                const exportActions: Array<{
                  id: string;
                  theme: ChipTheme;
                  icon: React.ElementType;
                  title: string;
                  sub: string;
                  badge?: string;
                  onSelect: () => void;
                }> = [
                  {
                    id: 'fit',
                    theme: 'amber',
                    icon: Download,
                    title: 'Garmin / Wahoo .FIT',
                    sub: includeFitFuelCues
                      ? isFr
                        ? `Parcours + cols & alertes nutrition${stopSuffix}`
                        : `Course + climb & fueling alerts${stopSuffix}`
                      : isFr
                      ? `Parcours binaire + virages${stopSuffix}`
                      : `Binary course + Up Ahead cues${stopSuffix}`,
                    badge: '.FIT',
                    onSelect: () => {
                      const fitSpecs = riderSpecs ?? loadRiderBikeSpecs();
                      runFileExport('.FIT', () =>
                        downloadTripFit(trip, {
                          includeFuelingCues: includeFitFuelCues,
                          includeClimbCues: includeFitFuelCues,
                          lang,
                          ftpWatts: fitSpecs.ftpWatts,
                          carbTargetGPerHr: fitSpecs.carbTargetGPerHr,
                          carbPacingMode: fitSpecs.carbPacingMode,
                          riderLevel: fitSpecs.riderLevel,
                          nutritionPreference: fitSpecs.nutritionPreference,
                        })
                      );
                    },
                  },
                  {
                    id: 'gpx',
                    theme: 'sky',
                    icon: MapIcon,
                    title: 'GPS .GPX',
                    sub: isFr
                      ? `Trace GPS universelle & repères${stopSuffix}`
                      : `Universal GPS track & waypoints${stopSuffix}`,
                    badge: '.GPX',
                    onSelect: () => {
                      const gpxSpecs = riderSpecs ?? loadRiderBikeSpecs();
                      runFileExport('.GPX', () =>
                        downloadTripGpx(trip, {
                          ftpWatts: gpxSpecs.ftpWatts,
                          carbTargetGPerHr: gpxSpecs.carbTargetGPerHr,
                          carbPacingMode: gpxSpecs.carbPacingMode,
                          riderLevel: gpxSpecs.riderLevel,
                          nutritionPreference: gpxSpecs.nutritionPreference,
                        })
                      );
                    },
                  },
                  {
                    id: 'tcx',
                    theme: 'emerald',
                    icon: Compass,
                    title: isFr ? 'Entraînement .TCX' : 'Training .TCX',
                    sub: isFr
                      ? 'Parcours avec dénivelé, allure & watts'
                      : 'Course with elevation, pace & power',
                    badge: '.TCX',
                    onSelect: () => {
                      const tcxSpecs = riderSpecs ?? loadRiderBikeSpecs();
                      runFileExport('.TCX', () =>
                        downloadTripTcx(trip, {
                          ftpWatts: tcxSpecs.ftpWatts,
                          carbTargetGPerHr: tcxSpecs.carbTargetGPerHr,
                          carbPacingMode: tcxSpecs.carbPacingMode,
                          riderLevel: tcxSpecs.riderLevel,
                          nutritionPreference: tcxSpecs.nutritionPreference,
                        })
                      );
                    },
                  },
                  ...(HEADUNIT_PUSH_ENABLED
                    ? ENABLED_HEADUNIT_PROVIDERS.map((id) => ({
                        id,
                        label: id === 'wahoo' ? 'Wahoo' : id === 'hammerhead' ? 'Hammerhead' : 'Garmin',
                      }))
                    : []
                  ).map((hu) => {
                    const isConnected = headUnitStatuses[hu.id];
                    const isSending = pushingProvider === hu.id;
                    return {
                      id: `push-${hu.id}`,
                      theme: 'amber' as ChipTheme,
                      icon: ShareNetwork,
                      title: isSending
                        ? isFr
                          ? `Envoi vers ${hu.label}…`
                          : `Sending to ${hu.label}…`
                        : isFr
                        ? `Envoyer vers ${hu.label}`
                        : `Send to ${hu.label}`,
                      sub: isConnected
                        ? hu.id === 'garmin'
                          ? isFr
                            ? 'Synchroniser le parcours sans fil vers Garmin Connect'
                            : 'Wireless course push to Garmin Connect'
                          : isFr
                          ? `Synchroniser le .FIT sans fil vers ${hu.label}`
                          : `Wireless .FIT course push to ${hu.label}`
                        : isFr
                        ? `Connecter ${hu.label} pour l'envoi en 1 clic`
                        : `Connect ${hu.label} for 1-tap wireless push`,
                      badge: isSending
                        ? '…'
                        : isConnected
                        ? isFr
                          ? 'Prêt'
                          : 'Push'
                        : isFr
                        ? 'Lier'
                        : 'Connect',
                      onSelect: () => {
                        if (pushingProvider) return;
                        if (!isConnected) {
                          void startHeadUnitOAuthConnect(hu.id);
                          return;
                        }
                        const fitSpecs = riderSpecs ?? loadRiderBikeSpecs();
                        setPushingProvider(hu.id);
                        void pushCourseToHeadUnit(trip, hu.id, {
                          includeFuelingCues: includeFitFuelCues,
                          includeClimbCues: includeFitFuelCues,
                          lang,
                          ftpWatts: fitSpecs.ftpWatts,
                          carbTargetGPerHr: fitSpecs.carbTargetGPerHr,
                          carbPacingMode: fitSpecs.carbPacingMode,
                          riderLevel: fitSpecs.riderLevel,
                          nutritionPreference: fitSpecs.nutritionPreference,
                        })
                          .then((res) => {
                            trackCadenceEvent('headunit_course_pushed', {
                              provider: hu.id,
                              success: res.ok,
                            });
                            if (res.ok) {
                              setShowExportMenu(false);
                              showExportToast(
                                'ok',
                                isFr ? `Envoyé vers ${hu.label}` : `Sent to ${hu.label}`
                              );
                            } else {
                              showExportToast(
                                'err',
                                isFr
                                  ? `Échec ${hu.label} (${res.reason || 'erreur'})`
                                  : `${hu.label} push failed (${res.reason || 'error'})`
                              );
                            }
                          })
                          .finally(() => {
                            setPushingProvider(null);
                          });
                      },
                    };
                  }),
                ];

                if (onPrint) {
                  exportActions.push({
                    id: 'print',
                    theme: 'blue',
                    icon: Printer,
                    title: isFr ? 'Imprimer feuille de route A4' : 'Print A4 Ride Sheet',
                    sub: isFr
                      ? 'Carnet de route et check-list imprimables'
                      : 'Printable A4 summary & cue sheet',
                    onSelect: () => {
                      setShowExportMenu(false);
                      requestAnimationFrame(() => onPrint());
                    },
                  });
                }

                if (onShareReceipt) {
                  exportActions.push({
                    id: 'share',
                    theme: 'purple',
                    icon: Send,
                    title: isFr ? 'Partager lien groupe / Carte' : 'Share Group Link / Receipt',
                    sub: isFr
                      ? 'Lien du plan groupe + carte story PNG'
                      : 'Copy group plan URL + PNG ride card',
                    onSelect: () => {
                      setShowExportMenu(false);
                      onShareReceipt();
                    },
                  });
                }

                return (
                  <>
                    <div
                      className="fixed inset-0 z-40"
                      onClick={() => setShowExportMenu(false)}
                      aria-hidden="true"
                    />
                    <div
                      role="menu"
                      aria-label={isFr ? 'Options d’export et partage' : 'Export and share options'}
                      data-testid="ride-brief-export-popover"
                      className="absolute left-0 lg:left-auto lg:right-0 bottom-full mb-2 w-[min(21.5rem,calc(100vw-3rem))] sm:w-80 z-50 rounded-pod p-3.5 bg-card ring-1 ring-inset ring-ink/10 dark:ring-white/15 shadow-2xl animate-apple-popover text-ink"
                    >
                      <div className="flex items-center justify-between gap-2 mb-2 px-0.5">
                        <span className="text-xs font-rounded font-bold text-ink">
                          {isFr ? 'Exporter & envoyer le parcours' : 'Export & send route'}
                        </span>
                        <Button
                          variant="ghost"
                          type="button"
                          onClick={() => setShowExportMenu(false)}
                          aria-label={t('closeModalAria')}
                          className="w-11 h-11 sm:w-8 sm:h-8 rounded-full flex items-center justify-center text-ink-muted hover:text-ink hover:bg-pod cursor-pointer"
                        >
                          <X className="w-3.5 h-3.5" />
                        </Button>
                      </div>

                      <div className="mb-2.5 px-0.5 space-y-1.5">
                        <Badge
                          variant="emerald"
                          size="xs"
                          icon={ShieldCheck}
                          className="font-rounded font-bold"
                        >
                          {isFr
                            ? '100% Gratuit — Sans abonnement Pro'
                            : '100% Free — No Pro paywall'}
                        </Badge>

                        <button
                          type="button"
                          role="switch"
                          aria-checked={includeFitFuelCues}
                          onClick={() => setIncludeFitFuelCues((v) => !v)}
                          className="w-full rounded-pod px-2.5 py-1.5 bg-pod hover:bg-chip flex items-center justify-between gap-2 text-left transition-colors cursor-pointer"
                        >
                          <span className="inline-flex items-center gap-1.5 min-w-0">
                            <Flame className={`w-3.5 h-3.5 shrink-0 ${CHIP_TOKENS.amber.primary}`} />
                            <span className="text-[11px] font-semibold text-ink truncate">
                              {isFr
                                ? 'Alertes nutrition & cols (.FIT)'
                                : 'Nutrition & climb cues (.FIT)'}
                            </span>
                          </span>
                          <span
                            className={`inline-flex items-center justify-center w-4 h-4 rounded-full text-[10px] font-bold shrink-0 ${
                              includeFitFuelCues
                                ? 'bg-volt text-[#4d5200]'
                                : 'bg-card text-ink-muted ring-1 ring-ink/15'
                            }`}
                          >
                            {includeFitFuelCues ? <Check className="w-2.5 h-2.5" /> : null}
                          </span>
                        </button>

                        {!HEADUNIT_PUSH_ENABLED && (
                          <p
                            data-testid="ride-brief-export-sideload-note"
                            className="text-[11px] font-medium text-ink-secondary leading-tight px-0.5"
                          >
                            {isFr
                              ? 'Garmin / Wahoo : téléchargez le .FIT ci-dessous'
                              : 'Garmin / Wahoo: download .FIT below'}
                          </p>
                        )}
                      </div>

                      <div className="space-y-1.5">
                        {exportActions.map((action) => (
                          <Button
                            key={action.id}
                            variant="ghost"
                            type="button"
                            role="menuitem"
                            onClick={action.onSelect}
                            className="w-full min-h-[46px] rounded-2xl px-2.5 py-2 bg-pod hover:bg-chip text-left flex items-center justify-between gap-2.5 transition-colors cursor-pointer"
                          >
                            <div className="flex items-center gap-2.5 min-w-0 flex-1">
                              <IconBadge
                                theme={action.theme}
                                icon={action.icon}
                                size="md"
                                shape="circle"
                              />
                              <div className="min-w-0 flex-1">
                                <div className="text-xs font-semibold text-ink leading-tight break-words">
                                  {action.title}
                                </div>
                                <div className="text-[11px] text-ink-muted leading-snug mt-0.5 break-words">
                                  {action.sub}
                                </div>
                              </div>
                            </div>
                            {action.badge && (
                              <span className="text-[10px] font-rounded font-extrabold tnum px-2 py-0.5 rounded-full bg-card text-ink-secondary shrink-0">
                                {action.badge}
                              </span>
                            )}
                          </Button>
                        ))}
                      </div>

                      {exportFeedback && exportFeedback.kind === 'err' && (
                        <p className="mt-2 px-1 text-[11px] font-semibold text-rose-600 dark:text-rose-400">
                          {exportFeedback.msg}
                        </p>
                      )}
                    </div>
                  </>
                );
              })()}
            </div>

            <Button
              variant="ghost"
              size="sm"
              type="button"
              onClick={handleCopyGroupLink}
              disabled={isCopyingPlanLink}
              className="min-h-[40px] sm:h-9 sm:min-h-0 px-3.5 rounded-full bg-pod hover:bg-chip text-ink-secondary hover:text-ink text-xs font-rounded font-semibold inline-flex items-center gap-1.5 transition-colors cursor-pointer disabled:opacity-60"
            >
              {copiedPlanLink ? (
                <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400 shrink-0" />
              ) : (
                <Link2 className="w-3.5 h-3.5 shrink-0" />
              )}
              <span>
                {copiedPlanLink
                  ? isFr
                    ? 'Lien copié !'
                    : 'Link copied!'
                  : isCopyingPlanLink
                  ? isFr
                    ? 'Création…'
                    : 'Creating…'
                  : isFr
                  ? 'Partager (duo)'
                  : 'Share with partner'}
              </span>
            </Button>

            {exportFeedback && exportFeedback.kind === 'ok' && (
              <span
                role="status"
                className={`inline-flex items-center gap-1 px-2.5 h-8 rounded-full text-[11px] font-rounded font-bold shadow-xs ${CHIP_TOKENS.emerald.surface} ${CHIP_TOKENS.emerald.primary} ${CHIP_RING_BASE} ${CHIP_TOKENS.emerald.selectedRing} animate-apple-popover`}
              >
                <Check className="w-3.5 h-3.5 shrink-0" />
                <span>{exportFeedback.msg}</span>
              </span>
            )}
          </div>
        </div>
      </Collapsible>
    </section>
  );
};
