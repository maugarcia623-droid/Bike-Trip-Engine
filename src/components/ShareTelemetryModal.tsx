import React, { useState, useEffect, useMemo, useRef } from 'react';
import {
  X,
  Download,
  Copy,
  CheckCircle2,
  Layers,
  FileText,
  Loader2,
  ExternalLink,
  Receipt,
  Send,
} from '@/components/icons';
import {
  renderTelemetryCard,
  extractTelemetryShareData,
} from '../utils/renderTelemetryCard';
import { copyShortPlanShareUrl } from '../services/planShareService';
import { trackCadenceEvent } from '../utils/analytics';
import { calculatePhysics, buildPhysicsEnvironmentContext } from '../utils/physics';
import { calculateReverseTimeline } from '../utils/timeline';
import { getChipsExtraBufferMinutes } from '../utils/archetypeChips';
import {
  TelemetryShareData,
  TelemetryCardMode,
  TripProfile,
  PhysicsCalculationResult,
} from '../types/trip';
import { RiderBikeSpecs } from '../types/specs';
import { useTranslation } from '../context/LanguageContext';
import { Badge } from './common/Badge';
import { ModalPortal } from './common/ModalPortal';
import { Button } from "@/components/arc/button/button";
import {
  CHIP_TOKENS,
  GREYSCALE_TOKENS,
  CHIP_RING_BASE,
  CHIP_RING_UNSELECTED,
  CHIP_DUOTONE_ISOLATION_CLASSES,
} from '../tokens/chipTokens';

export interface ShareTelemetryModalProps {
  isOpen: boolean;
  onClose: () => void;
  data?: TelemetryShareData;
  trip?: TripProfile;
  riderSpecs?: RiderBikeSpecs;
  physicsResult?: PhysicsCalculationResult;
  defaultMode?: TelemetryCardMode;
  leaveByHHMM?: string;
  arrivalHHMM?: string;
}

export const ShareTelemetryModal: React.FC<ShareTelemetryModalProps> = ({
  isOpen,
  onClose,
  data: directData,
  trip,
  riderSpecs,
  physicsResult: physicsResultProp,
  defaultMode = 'solid',
  leaveByHHMM: leaveByProp,
  arrivalHHMM: arrivalProp,
}) => {
  const { t, lang } = useTranslation();
  const isFr = lang === 'fr';

  const physicsResult = useMemo(() => {
    if (physicsResultProp) return physicsResultProp;
    if (!trip) return undefined;
    return calculatePhysics(
      trip.physics,
      trip.route,
      trip.weather,
      lang,
      riderSpecs?.ftpWatts,
      buildPhysicsEnvironmentContext(trip, {
        extraBufferMinutes: getChipsExtraBufferMinutes(trip),
      })
    );
  }, [physicsResultProp, trip, lang, riderSpecs?.ftpWatts]);

  const timelineFallback = useMemo(() => {
    if ((leaveByProp && arrivalProp) || !trip || !physicsResult) return undefined;
    return calculateReverseTimeline(
      trip.route,
      trip.office,
      trip.weather,
      trip.tag,
      trip.route?.destination,
      lang,
      getChipsExtraBufferMinutes(trip),
      trip.customChips || [],
      {
        effectiveSpeedKmH: physicsResult.effectiveSpeedKmH,
        calmSpeedKmH: physicsResult.calmSpeedKmH,
        arriveAtMode: trip.arriveAtMode,
        departureTime: trip.departureTime,
        movingTimeSeconds: physicsResult.movingTimeSeconds,
        logistics: trip.ruleSettings,
        pinnedAmenities: trip.pinnedAmenities,
        departureDate:
          trip.stages?.[trip.activeStageIndex ?? 0]?.departureDate || trip.departureDate,
        isMultiDayTour: Boolean(trip.stages && trip.stages.length > 1),
      }
    );
  }, [leaveByProp, arrivalProp, trip, physicsResult, lang]);

  const leaveByHHMM = leaveByProp || timelineFallback?.hardDepartureTime;
  const arrivalHHMM = arrivalProp || timelineFallback?.gateArrivalTime;

  const [mode, setMode] = useState<TelemetryCardMode>(defaultMode);
  const [blob, setBlob] = useState<Blob | null>(null);
  const [previewUrl, setPreviewUrl] = useState<string | null>(null);
  const [isGenerating, setIsGenerating] = useState<boolean>(false);
  const [error, setError] = useState<string | null>(null);
  const [copied, setCopied] = useState<boolean>(false);
  const [copiedPlanLink, setCopiedPlanLink] = useState<boolean>(false);
  const [isCopyingPlanLink, setIsCopyingPlanLink] = useState<boolean>(false);

  // Keep track of active object URL to clean up properly
  const activeUrlRef = useRef<string | null>(null);

  // Compute resolved telemetry data
  const telemetryData = useMemo<TelemetryShareData | null>(() => {
    if (directData) return directData;
    if (trip) {
      return extractTelemetryShareData(trip, physicsResult);
    }
    return null;
  }, [directData, trip, physicsResult]);

  // Clean, formatted metric strings (guaranteed rounded values, zero decimal spillover)
  const formattedMetrics = useMemo(() => {
    if (!telemetryData) return null;

    const rawDist = telemetryData.distanceKm ?? telemetryData.distance ?? 0;
    const dist = typeof rawDist === 'number' ? rawDist : parseFloat(String(rawDist)) || 0;

    const rawElev =
      telemetryData.elevationGainM ?? telemetryData.elevationM ?? telemetryData.elevation ?? 0;
    const elev = typeof rawElev === 'number' ? rawElev : parseFloat(String(rawElev)) || 0;

    const rawPwr =
      telemetryData.avgPowerWatts ?? telemetryData.averagePower ?? telemetryData.avgPower ?? 0;
    const pwr = typeof rawPwr === 'number' ? rawPwr : parseFloat(String(rawPwr)) || 0;

    const rawTax =
      telemetryData.windTaxWatts ?? telemetryData.powerDeltaWatts ?? telemetryData.windTax ?? 0;
    const tax = typeof rawTax === 'number' ? rawTax : parseFloat(String(rawTax)) || 0;

    const rawRho =
      telemetryData.airDensityRho ?? telemetryData.airDensity ?? telemetryData.rho ?? 1.225;
    const rho = typeof rawRho === 'number' ? rawRho : parseFloat(String(rawRho)) || 1.225;

    const rawCarb =
      telemetryData.carbBurnGramsPerHour ?? telemetryData.carbBurnGPerHour ?? telemetryData.carbBurn ?? 0;
    const carb = typeof rawCarb === 'number' ? rawCarb : parseFloat(String(rawCarb)) || 0;

    const rawKj = telemetryData.totalWorkKj ?? telemetryData.totalKj ?? 0;
    const kj = typeof rawKj === 'number' ? rawKj : parseFloat(String(rawKj)) || 0;

    const roundedTax = Math.round(tax);

    return {
      distanceStr: `${dist.toFixed(1)} km`,
      elevationStr: `+${Math.round(elev)} m`,
      avgPowerStr: `${Math.round(pwr)} W`,
      windTaxVal: roundedTax,
      windTaxStr: `${roundedTax > 0 ? '+' : ''}${roundedTax} W`,
      airDensityStr: `${rho.toFixed(3)} kg/m³`,
      carbBurnStr: `${Math.round(carb)} g/h`,
      totalWorkStr: `${Math.round(kj).toLocaleString()} kJ`,
    };
  }, [telemetryData]);

  // Generate canvas card whenever modal opens or mode / data changes
  useEffect(() => {
    if (!isOpen || !telemetryData) {
      return;
    }

    let isCancelled = false;
    setIsGenerating(true);
    setError(null);

    const generate = async () => {
      try {
        const generatedBlob = await renderTelemetryCard(telemetryData, { mode, lang });
        if (isCancelled) return;

        // Revoke previous object URL if any
        if (activeUrlRef.current) {
          URL.revokeObjectURL(activeUrlRef.current);
        }

        const newUrl = URL.createObjectURL(generatedBlob);
        activeUrlRef.current = newUrl;

        setBlob(generatedBlob);
        setPreviewUrl(newUrl);
      } catch (err) {
        if (!isCancelled) {
          console.error('Failed to generate telemetry card:', err);
          setError(
            (err as Error).message ||
              (isFr
                ? 'Erreur lors du rendu du ticket.'
                : 'Failed to render telemetry card.')
          );
        }
      } finally {
        if (!isCancelled) {
          setIsGenerating(false);
        }
      }
    };

    generate();

    return () => {
      isCancelled = true;
    };
  }, [isOpen, mode, telemetryData, lang]);

  // Clean up object URLs on modal close or unmount
  useEffect(() => {
    return () => {
      if (activeUrlRef.current) {
        URL.revokeObjectURL(activeUrlRef.current);
        activeUrlRef.current = null;
      }
    };
  }, []);

  // Close on Escape key
  useEffect(() => {
    if (!isOpen) return;
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        onClose();
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isOpen, onClose]);

  if (!isOpen) return null;

  const triggerFileDownload = (targetBlob: Blob, filename = 'cadence-telemetry.png') => {
    const url = URL.createObjectURL(targetBlob);
    const anchor = document.createElement('a');
    anchor.href = url;
    anchor.download = filename;
    document.body.appendChild(anchor);
    anchor.click();
    document.body.removeChild(anchor);
    setTimeout(() => URL.revokeObjectURL(url), 2000);
  };

  const handleExportOrShare = async () => {
    if (!blob) return;

    const filename = 'cadence-telemetry.png';
    const file = new File([blob], filename, { type: 'image/png' });

    // Check if the browser environment supports file sharing via Web Share API
    const canShareFiles =
      typeof navigator !== 'undefined' &&
      typeof navigator.share === 'function' &&
      typeof navigator.canShare === 'function' &&
      (() => {
        try {
          return navigator.canShare({ files: [file] });
        } catch {
          return false;
        }
      })();

    if (canShareFiles) {
      try {
        await navigator.share({
          files: [file],
          title: telemetryData?.routeName
            ? `${telemetryData.routeName} // Cadence Ride Card`
            : 'Cadence Ride Card',
          text: `Cadence Ride Card · 1080×1920 PNG (9:16 Story / Strava)`,
        });
        trackCadenceEvent('share_card_exported', { mode, method: 'web_share' });
        return;
      } catch (err) {
        // If the user dismissed or cancelled the native share sheet, do not force download
        if ((err as Error).name === 'AbortError') {
          return;
        }
        console.warn('Native Web Share failed, falling back to direct file download:', err);
      }
    }

    // Fall back to standard <a download="cadence-telemetry.png"> file download
    triggerFileDownload(blob, filename);
    trackCadenceEvent('share_card_exported', { mode, method: 'download' });
  };

  const handleCopyImage = async () => {
    if (!blob) return;
    try {
      if (typeof ClipboardItem !== 'undefined' && navigator.clipboard?.write) {
        const item = new ClipboardItem({ 'image/png': blob });
        await navigator.clipboard.write([item]);
        trackCadenceEvent('share_card_exported', { mode, method: 'clipboard' });
        setCopied(true);
        setTimeout(() => setCopied(false), 2500);
      } else {
        triggerFileDownload(blob, 'cadence-telemetry.png');
      }
    } catch (err) {
      console.warn('Clipboard write failed, downloading instead:', err);
      triggerFileDownload(blob, 'cadence-telemetry.png');
    }
  };

  return (
    <ModalPortal
      isOpen={isOpen}
      onClose={onClose}
      labelledBy="share-telemetry-title"
      zIndexClass="z-[1000]"
      backdropClassName="bg-black/80 dark:bg-black/90 backdrop-blur-sm"
      panelClassName="relative w-full max-w-4xl max-h-[90vh] max-h-[90dvh] flex flex-col bg-card text-ink rounded-card p-4 sm:p-6 shadow-2xl ring-1 ring-inset ring-black/10 dark:ring-white/10 transition-colors my-auto overflow-hidden animate-apple-modal"
    >
      {/* ── Modal Header ── */}
      <div className="flex items-start justify-between gap-3 pb-3 shrink-0 min-w-0 animate-apple-in stagger-1">
        <div className="flex items-center gap-2.5 sm:gap-3 min-w-0">
          <div
            className={`w-9 h-9 sm:w-10 sm:h-10 rounded-full flex items-center justify-center shrink-0 ${CHIP_TOKENS['yellow-vest'].surface} ${CHIP_TOKENS['yellow-vest'].primary} ${CHIP_RING_BASE} ${CHIP_TOKENS['yellow-vest'].selectedRing} ${CHIP_DUOTONE_ISOLATION_CLASSES} shadow-xs transition-transform duration-200 hover:scale-105`}
          >
            <Receipt className="w-4 h-4 sm:w-5 sm:h-5 text-current" />
          </div>
          <div className="min-w-0">
            <div className="flex items-center gap-2 flex-wrap">
              <h2
                id="share-telemetry-title"
                className="text-base sm:text-xl font-bold font-rounded text-ink tracking-tight break-words"
              >
                {t('shareModalTitle')}
              </h2>
              <Badge variant="yellow-vest" size="xs" className="tnum font-rounded font-bold">
                {t('shareSpecsBadge')}
              </Badge>
            </div>
            <p className="text-xs text-ink-muted mt-0.5 break-words max-w-xl">
              {t('shareModalSub')}
            </p>
          </div>
        </div>

        <Button
          variant="secondary"
          size="sm"
          onClick={onClose}
          aria-label={t('closeModalAria')}
          className={`relative w-9 h-9 p-0 shrink-0 rounded-full hover:text-ink hover:bg-chip flex items-center justify-center transition-all duration-150 hover:scale-105 active:scale-95 cursor-pointer before:content-[''] before:absolute before:-inset-1.5 sm:before:inset-0 ${GREYSCALE_TOKENS.surface} ${GREYSCALE_TOKENS.primary} ${CHIP_DUOTONE_ISOLATION_CLASSES}`}
        >
          <X className="w-4 h-4 text-current" />
        </Button>
      </div>
      <div className="lane-divider mb-3 shrink-0" aria-hidden="true" />
      <div className="flex-1 grid grid-cols-1 lg:grid-cols-12 gap-4 sm:gap-6 min-h-0 overflow-y-auto overflow-x-hidden overscroll-contain touch-pan-y no-scrollbar py-1 w-full">
        {/* ════════ LEFT COLUMN (5 COLS): LIVE IMAGE PREVIEW (9:16) ════════ */}
        <div className="lg:col-span-5 flex flex-col items-center justify-center min-w-0 w-full animate-apple-receipt stagger-2">
          <div
            className={`relative w-full max-w-[210px] min-[390px]:max-w-[230px] sm:max-w-[260px] lg:max-w-[280px] aspect-[9/16] rounded-card overflow-hidden shadow-[0_20px_50px_rgba(0,0,0,0.18)] dark:shadow-[0_25px_60px_rgba(0,0,0,0.6)] ring-1 ring-inset transition-all duration-300 flex items-center justify-center mx-auto hover:shadow-[0_25px_60px_rgba(0,0,0,0.25)] hover:scale-[1.01] ${
              mode === 'transparent'
                ? 'ring-white/20 bg-[#141518] [background-image:linear-gradient(45deg,#202226_25%,transparent_25%),linear-gradient(-45deg,#202226_25%,transparent_25%),linear-gradient(45deg,transparent_75%,#202226_75%),linear-gradient(-45deg,transparent_75%,#202226_75%)] [background-size:20px_20px] [background-position:0_0,0_10px,10px_-10px,-10px_0px]'
                : 'ring-black/10 dark:ring-white/10 bg-[#E5E3DD]'
            }`}
          >
            {isGenerating && (
              <div className="absolute inset-0 z-20 flex flex-col items-center justify-center bg-black/75 text-white p-4 animate-apple-fade-in">
                <Loader2 className="w-8 h-8 text-volt animate-spin mb-2.5" />
                <span className="text-xs font-rounded font-bold text-volt">
                  {t('shareGenerating')}
                </span>
                <span className="text-xs text-white/75 font-rounded mt-1 tnum">
                  1080×1920 PNG (9:16)
                </span>
              </div>
            )}

            {error && (
              <div className="p-6 text-center text-xs font-rounded text-beacon-red animate-apple-fade-in">
                <p className="font-bold mb-1">
                  {isFr ? 'Impossible de générer la carte' : 'Could not render card'}
                </p>
                <p className="opacity-80">{error}</p>
              </div>
            )}

            {previewUrl && !error && (
              <img
                src={previewUrl}
                alt={isFr ? 'Aperçu de la carte à partager' : 'Ride summary card preview'}
                className="w-full h-full object-contain pointer-events-auto select-none transition-opacity duration-300 ease-out"
              />
            )}

            {/* Watermark mode pill on bottom left of preview */}
            <div className="absolute bottom-2.5 left-2.5 z-10 pointer-events-none">
              <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[10px] font-rounded font-bold uppercase tracking-wider bg-black/85 text-white/95 ring-1 ring-inset ring-white/15 shadow-xs">
                <span
                  className={`w-2 h-2 rounded-full transition-colors duration-200 ${
                    mode === 'solid' ? 'bg-volt' : 'bg-volt-lime'
                  }`}
                />
                <span>
                  {mode === 'solid'
                    ? t('shareModeManifest')
                    : t('shareModeSticker')}
                </span>
              </span>
            </div>

            {/* External preview button */}
            {previewUrl && (
              <a
                href={previewUrl}
                target="_blank"
                rel="noreferrer"
                title={isFr ? 'Ouvrir l’image en pleine résolution' : 'Open full-resolution card in a new tab'}
                aria-label={isFr ? 'Ouvrir l’image en pleine résolution' : 'Open full-resolution card in a new tab'}
                className="absolute top-2.5 right-2.5 z-10 w-8 h-8 rounded-full bg-black/85 hover:bg-zinc-900 text-white flex items-center justify-center ring-1 ring-inset ring-white/20 transition-all duration-150 hover:scale-105 active:scale-95 cursor-pointer before:content-[''] before:absolute before:-inset-1.5"
              >
                <ExternalLink className="w-3.5 h-3.5" />
              </a>
            )}
          </div>

          <p className="text-[11px] font-rounded text-ink-muted mt-2 text-center break-words max-w-full px-2">
            {mode === 'solid'
              ? isFr
                ? 'Carte de sortie sur fond pierre chaude'
                : 'Warm-stone ride summary card'
              : isFr
                ? 'Version transparente à superposer sur photo'
                : 'Transparent overlay for ride photos'}
          </p>
        </div>

        {/* ════════ RIGHT COLUMN (7 COLS): CONTROLS & METRICS ════════ */}
        <div className="lg:col-span-7 flex flex-col justify-between gap-4 min-w-0 w-full">
          {/* 1. Interactive Mode Switcher */}
          <div className="min-w-0 animate-apple-in stagger-2">
            <label className="block text-xs font-rounded font-semibold text-ink-secondary mb-2">
              {isFr ? 'Style de la carte' : 'Card style'}
            </label>

            <div className="grid grid-cols-2 gap-2 p-1.5 rounded-pod bg-pod min-w-0">
              {/* Option 1: Solid Mode */}
              <Button
                variant="ghost"
                size="sm"
                onClick={() => setMode('solid')}
                className={`flex flex-col items-stretch text-left whitespace-normal p-3 min-h-[44px] rounded-sub-pod transition-all duration-150 active:scale-[0.98] cursor-pointer relative select-none min-w-0 ${
                  mode === 'solid'
                    ? `${CHIP_TOKENS['yellow-vest'].surface} ${CHIP_TOKENS['yellow-vest'].primary} ${CHIP_RING_BASE} ${CHIP_TOKENS['yellow-vest'].selectedRing} shadow-xs`
                    : `bg-card text-ink-secondary hover:text-ink hover:bg-chip ${CHIP_RING_BASE} ${CHIP_RING_UNSELECTED}`
                }`}
              >
                <div className="flex items-center justify-between gap-2 mb-1">
                  <div className="flex items-center gap-1.5 min-w-0">
                    <FileText className="w-4 h-4 shrink-0 text-current" />
                    <span className="text-xs font-bold font-rounded break-words">
                      {t('shareModeManifest')}
                    </span>
                  </div>
                  {mode === 'solid' && (
                    <span
                      className={`w-2 h-2 rounded-full shrink-0 ${CHIP_TOKENS['yellow-vest'].dot}`}
                    />
                  )}
                </div>
                <p className="text-[11px] opacity-80 leading-snug">
                  {t('shareModeManifestDesc')}
                </p>
              </Button>

              {/* Option 2: Transparent Mode */}
              <Button
                variant="ghost"
                size="sm"
                onClick={() => setMode('transparent')}
                className={`flex flex-col items-stretch text-left whitespace-normal p-3 min-h-[44px] rounded-sub-pod transition-all duration-150 active:scale-[0.98] cursor-pointer relative select-none min-w-0 ${
                  mode === 'transparent'
                    ? `${CHIP_TOKENS['yellow-vest'].surface} ${CHIP_TOKENS['yellow-vest'].primary} ${CHIP_RING_BASE} ${CHIP_TOKENS['yellow-vest'].selectedRing} shadow-xs`
                    : `bg-card text-ink-secondary hover:text-ink hover:bg-chip ${CHIP_RING_BASE} ${CHIP_RING_UNSELECTED}`
                }`}
              >
                <div className="flex items-center justify-between gap-2 mb-1">
                  <div className="flex items-center gap-1.5 min-w-0">
                    <Layers className="w-4 h-4 shrink-0 text-current" />
                    <span className="text-xs font-bold font-rounded break-words">
                      {t('shareModeSticker')}
                    </span>
                  </div>
                  {mode === 'transparent' && (
                    <span
                      className={`w-2 h-2 rounded-full shrink-0 ${CHIP_TOKENS['yellow-vest'].dot}`}
                    />
                  )}
                </div>
                <p className="text-[11px] opacity-80 leading-snug">
                  {t('shareModeStickerDesc')}
                </p>
              </Button>
            </div>
          </div>

          {/* 2. Included Summary Overview (Cleanly Formatted, Zero Decimal Spillover) */}
          {formattedMetrics && (
            <div className="p-3.5 rounded-pod bg-pod min-w-0 animate-apple-in stagger-3">
              <div className="flex flex-wrap items-center justify-between gap-1.5 text-xs font-rounded font-semibold text-ink-secondary mb-2.5 min-w-0">
                <span className="shrink-0">
                  {isFr ? 'Résumé inclus' : 'Included summary'}
                </span>
                <span className="break-words text-right flex-1 min-w-0 text-ink dark:text-volt font-bold leading-tight">
                  {telemetryData?.routeName || (isFr ? 'Sortie' : 'Ride')}
                </span>
              </div>

              <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 text-xs font-rounded tnum min-w-0">
                <div className="p-2.5 rounded-sub-pod bg-card min-w-0 overflow-hidden">
                  <span className="text-[10px] text-ink-muted block uppercase tracking-wide break-words leading-tight">
                    {isFr ? 'Distance' : 'Distance'}
                  </span>
                  <strong className="text-sm font-extrabold text-ink break-words block min-w-0 leading-tight mt-0.5">
                    {formattedMetrics.distanceStr}
                  </strong>
                </div>

                <div className="p-2.5 rounded-sub-pod bg-card min-w-0 overflow-hidden">
                  <span className="text-[10px] text-ink-muted block uppercase tracking-wide break-words leading-tight">
                    {isFr ? 'Dénivelé' : 'Elevation'}
                  </span>
                  <strong className="text-sm font-extrabold text-ink break-words block min-w-0 leading-tight mt-0.5">
                    {formattedMetrics.elevationStr}
                  </strong>
                </div>

                <div className="p-2.5 rounded-sub-pod bg-card min-w-0 overflow-hidden">
                  <span className="text-[10px] text-ink-muted block uppercase tracking-wide break-words leading-tight">
                    {isFr ? 'Puissance moy.' : 'Avg power'}
                  </span>
                  <strong
                    className={`text-sm font-extrabold ${CHIP_TOKENS['yellow-vest'].primary} break-words block min-w-0 leading-tight mt-0.5`}
                  >
                    {formattedMetrics.avgPowerStr}
                  </strong>
                </div>

                <div className="p-2.5 rounded-sub-pod bg-card min-w-0 overflow-hidden">
                  <span className="text-[10px] text-ink-muted block uppercase tracking-wide break-words leading-tight">
                    {isFr ? 'Effet du vent' : 'Wind impact'}
                  </span>
                  <strong
                    className={`text-sm font-extrabold break-words block min-w-0 leading-tight mt-0.5 ${
                      formattedMetrics.windTaxVal > 0
                        ? CHIP_TOKENS['yellow-vest'].primary
                        : 'text-emerald-500'
                    }`}
                  >
                    {formattedMetrics.windTaxStr}
                  </strong>
                </div>

                <div className="p-2.5 rounded-sub-pod bg-card min-w-0 overflow-hidden">
                  <span className="text-[10px] text-ink-muted block uppercase tracking-wide break-words leading-tight">
                    {isFr ? 'Densité de l’air' : 'Air density'}
                  </span>
                  <strong className="text-xs font-extrabold text-ink break-words block min-w-0 leading-tight mt-0.5">
                    {formattedMetrics.airDensityStr}
                  </strong>
                </div>

                <div className="p-2.5 rounded-sub-pod bg-card min-w-0 overflow-hidden">
                  <span className="text-[10px] text-ink-muted block uppercase tracking-wide break-words leading-tight">
                    {isFr ? 'Glucides' : 'Carbs'}
                  </span>
                  <strong className="text-xs font-extrabold text-ink break-words block min-w-0 leading-tight mt-0.5">
                    {formattedMetrics.carbBurnStr}
                  </strong>
                </div>

                <div className="p-2.5 rounded-sub-pod bg-card col-span-2 min-w-0 overflow-hidden">
                  <span className="text-[10px] text-ink-muted block uppercase tracking-wide break-words leading-tight">
                    {isFr ? 'Travail total' : 'Total work'}
                  </span>
                  <strong className="text-xs font-extrabold text-ink break-words block min-w-0 leading-tight mt-0.5">
                    {formattedMetrics.totalWorkStr}
                  </strong>
                </div>
              </div>
            </div>
          )}

          {/* 3. Action Buttons */}
          <div className="flex flex-col gap-2.5 pt-1 min-w-0 animate-apple-in stagger-4">
            {/* Primary Export / Share Button */}
            <Button
              variant="primary"
              size="lg"
              onClick={handleExportOrShare}
              disabled={isGenerating || !blob}
              className={`w-full min-h-[46px] py-3 px-5 rounded-pod ${CHIP_TOKENS['yellow-vest'].surface} ${CHIP_TOKENS['yellow-vest'].primary} ${CHIP_RING_BASE} ${CHIP_TOKENS['yellow-vest'].selectedRing} ${CHIP_DUOTONE_ISOLATION_CLASSES} hover:brightness-[0.98] dark:hover:brightness-110 font-rounded font-bold text-sm flex items-center justify-center gap-2.5 transition-all duration-150 shadow-sm hover:shadow-md disabled:opacity-50 cursor-pointer select-none active:scale-[0.98]`}
            >
              <Receipt className="w-4 h-4 shrink-0 text-current" />
              <span>{t('shareExportBtn')}</span>
            </Button>

            <div className="grid grid-cols-2 gap-2 min-w-0">
              {/* Copy Image Button */}
              <Button
                variant="secondary"
                size="md"
                onClick={handleCopyImage}
                disabled={isGenerating || !blob}
                className={`min-h-[44px] py-2.5 px-3 rounded-sub-pod ${GREYSCALE_TOKENS.surface} ${GREYSCALE_TOKENS.primary} ${CHIP_RING_BASE} ${CHIP_RING_UNSELECTED} ${CHIP_DUOTONE_ISOLATION_CLASSES} hover:bg-chip hover:text-ink text-xs font-semibold font-rounded flex items-center justify-center gap-2 transition-all duration-150 active:scale-[0.97] cursor-pointer disabled:opacity-50 min-w-0`}
              >
                {copied ? (
                  <div className="flex items-center gap-1.5 animate-apple-check-pop">
                    <CheckCircle2 className="w-4 h-4 text-emerald-500 shrink-0" />
                    <span className="text-emerald-500">{t('shareCopiedBtn')}</span>
                  </div>
                ) : (
                  <>
                    <Copy className="w-4 h-4 shrink-0 text-current" />
                    <span>{t('shareCopyBtn')}</span>
                  </>
                )}
              </Button>

              {/* Direct Save PNG Button */}
              <Button
                variant="secondary"
                size="md"
                onClick={() => blob && triggerFileDownload(blob, 'cadence-ride-card.png')}
                disabled={isGenerating || !blob}
                className={`min-h-[44px] py-2.5 px-3 rounded-sub-pod ${GREYSCALE_TOKENS.surface} ${GREYSCALE_TOKENS.primary} ${CHIP_RING_BASE} ${CHIP_RING_UNSELECTED} ${CHIP_DUOTONE_ISOLATION_CLASSES} hover:bg-chip hover:text-ink text-xs font-semibold font-rounded flex items-center justify-center gap-2 transition-all duration-150 active:scale-[0.97] cursor-pointer disabled:opacity-50 min-w-0`}
              >
                <Download className="w-4 h-4 shrink-0 text-current" />
                <span>{t('shareSavePngBtn')}</span>
              </Button>
            </div>

            {trip && (
              <Button
                variant="secondary"
                size="md"
                disabled={isCopyingPlanLink}
                onClick={async () => {
                  if (isCopyingPlanLink) return;
                  setIsCopyingPlanLink(true);
                  try {
                    const { copied } = await copyShortPlanShareUrl(
                      trip,
                      {
                        leaveByHHMM: leaveByHHMM || trip.departureTime || '08:00',
                        arrivalHHMM: arrivalHHMM || trip.office?.targetGateArrivalTime || '09:30',
                        goStatus: physicsResult?.goStatus || 'GO',
                      },
                      {
                        promptLabel: isFr ? 'Copiez le lien du plan :' : 'Copy Group Plan Link:',
                      }
                    );
                    if (copied) {
                      setCopiedPlanLink(true);
                      trackCadenceEvent('plan_link_shared', { source: 'share_studio' });
                      setTimeout(() => setCopiedPlanLink(false), 2400);
                    }
                  } finally {
                    setIsCopyingPlanLink(false);
                  }
                }}
                className={`w-full min-h-[42px] py-2 px-3 rounded-sub-pod ${CHIP_TOKENS.sky.surface} ${CHIP_TOKENS.sky.primary} ${CHIP_RING_BASE} ${CHIP_TOKENS.sky.selectedRing} ${CHIP_DUOTONE_ISOLATION_CLASSES} hover:brightness-95 text-xs font-bold font-rounded flex items-center justify-center gap-2 transition-all cursor-pointer`}
              >
                {copiedPlanLink ? (
                  <>
                    <CheckCircle2 className="w-4 h-4 text-emerald-600 dark:text-emerald-400 shrink-0" />
                    <span>
                      {isFr ? 'Lien du plan groupe copié !' : 'Group plan link copied!'}
                    </span>
                  </>
                ) : (
                  <>
                    <Send className="w-3.5 h-3.5 shrink-0 text-current" />
                    <span>
                      {isFr
                        ? `Copier le lien du plan (${trip.pinnedAmenities?.length || 0} arrêts · Départ ${leaveByHHMM || trip.departureTime || '08:00'})`
                        : `Copy Group Plan Link (${trip.pinnedAmenities?.length || 0} stops · Leave ${leaveByHHMM || trip.departureTime || '08:00'})`}
                    </span>
                  </>
                )}
              </Button>
            )}
          </div>
        </div>
      </div>
    </ModalPortal>
  );
};
