import React, { useState, useEffect, useMemo, useRef } from 'react';
import { Button } from "@/components/arc/button/button";
import {
  Check,
  ArrowCounterClockwise,
  EyeSlash,
  Eye,
  X,
  MoreHorizontal,
  Plus,
  Trash,
  ChevronDown,
  TriangleAlert,
} from '@/components/icons';
import { Card } from '../common/Card';
import { Badge } from '../common/Badge';
import { IconBadge } from '../common/IconBadge';
import {
  CHIP_DUOTONE_ISOLATION_CLASSES,
  CHIP_RING_BASE,
  CHIP_RING_UNSELECTED,
  CHIP_TOKENS,
  GREYSCALE_TOKENS,
} from '../../tokens/chipTokens';
import { TripProfile, ChecklistItem } from '../../types/trip';
import { RiderBikeSpecs, CustomChecklistItem } from '../../types/specs';
import { useTranslation, getChecklistItemLabel } from '../../context/LanguageContext';
import {
  loadRiderBikeSpecs,
  saveRiderBikeSpecs,
  getActiveBike,
} from '../../utils/specsStorage';
import { buildEffectiveChecklistState } from '../../utils/effectiveChecklist';

interface PreFlightChecklistBentoProps {
  trip: TripProfile;
  onUpdateTrip?: (updated: TripProfile) => void;
  riderSpecs?: RiderBikeSpecs;
  onUpdateRiderSpecs?: (updated: RiderBikeSpecs) => void;
}

type ChecklistCategoryFilter = 'all' | 'critical' | 'shopping' | 'mechanics' | 'gear' | 'food' | 'security';

function isShoppingChecklistItem(item: ChecklistItem): boolean {
  return Boolean(item.isShoppingItem || item.id.startsWith('shop-'));
}

function matchesChecklistFilter(item: ChecklistItem, filter: ChecklistCategoryFilter): boolean {
  switch (filter) {
    case 'all':
      return true;
    case 'critical':
      return Boolean(item.critical);
    case 'shopping':
      return isShoppingChecklistItem(item);
    case 'mechanics':
      return item.category === 'mechanics' || item.id.startsWith('tire-setup-');
    case 'gear':
      return item.category === 'gear';
    case 'food':
      return item.category === 'nutrition';
    case 'security':
      return (
        item.category === 'logistics' ||
        /lock|badge|lights|night|first-aid|radar/i.test(item.id)
      );
  }
}

export const PreFlightChecklistBento: React.FC<PreFlightChecklistBentoProps> = ({
  trip,
  onUpdateTrip,
  riderSpecs: riderSpecsProp,
  onUpdateRiderSpecs,
}) => {
  const { lang, t } = useTranslation();
  const isFr = lang === 'fr';
  const checklistLang: 'en' | 'fr' = isFr ? 'fr' : 'en';

  const riderSpecs = riderSpecsProp || loadRiderBikeSpecs();
  const activeBike = getActiveBike(riderSpecs);
  const isTubeless = Boolean(activeBike?.isTubeless);

  const checklistState = useMemo(
    () => buildEffectiveChecklistState(trip, riderSpecs, checklistLang),
    [
      trip,
      riderSpecs,
      checklistLang,
    ]
  );

  const items = checklistState.items;
  const hiddenSkipped = checklistState.hiddenSkipped;
  const hiddenUnowned = checklistState.hiddenUnowned;
  const hiddenTotal = hiddenSkipped.length + hiddenUnowned.length;

  const [activeFilter, setActiveFilter] = useState<ChecklistCategoryFilter>('all');
  const [hideChecked, setHideChecked] = useState<boolean>(false);
  const [openMenuId, setOpenMenuId] = useState<string | null>(null);
  const [showHiddenDrawer, setShowHiddenDrawer] = useState<boolean>(false);
  const [isAddingCustom, setIsAddingCustom] = useState<boolean>(false);
  const [customLabel, setCustomLabel] = useState<string>('');
  const [customAllRides, setCustomAllRides] = useState<boolean>(true);
  const [customCritical, setCustomCritical] = useState<boolean>(false);
  const [dismissedNoteIds, setDismissedNoteIds] = useState<string[]>([]);
  const menuContainerRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    if (!openMenuId) return;
    const handleOutside = (e: MouseEvent) => {
      if (menuContainerRef.current && !menuContainerRef.current.contains(e.target as Node)) {
        setOpenMenuId(null);
      }
    };
    const handleEsc = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setOpenMenuId(null);
    };
    document.addEventListener('mousedown', handleOutside);
    document.addEventListener('keydown', handleEsc);
    return () => {
      document.removeEventListener('mousedown', handleOutside);
      document.removeEventListener('keydown', handleEsc);
    };
  }, [openMenuId]);

  const persistSpecs = (nextSpecs: RiderBikeSpecs) => {
    if (onUpdateRiderSpecs) {
      onUpdateRiderSpecs(nextSpecs);
    } else {
      saveRiderBikeSpecs(nextSpecs);
    }
  };

  const visibleSafetyNotes = useMemo(
    () => checklistState.safetyNotes.filter((n) => !dismissedNoteIds.includes(n.id)),
    [checklistState.safetyNotes, dismissedNoteIds]
  );

  const completedCount = items.filter((i) => i.checked).length;
  const criticalCount = items.filter((i) => i.critical).length;
  const shoppingCount = items.filter(isShoppingChecklistItem).length;
  const pendingCount = items.length - completedCount;
  const isAllReady = items.length > 0 && completedCount === items.length;
  const segmentTotal = Math.max(5, Math.min(8, items.length || 6));
  const activeSegments = Math.round((completedCount / Math.max(1, items.length)) * segmentTotal);

  const categoryFilteredItems = useMemo(
    () => items.filter((item) => matchesChecklistFilter(item, activeFilter)),
    [items, activeFilter]
  );

  const visibleItems = useMemo(
    () => (hideChecked ? categoryFilteredItems.filter((item) => !item.checked) : categoryFilteredItems),
    [categoryFilteredItems, hideChecked]
  );

  const hiddenInCategoryCount = categoryFilteredItems.length - visibleItems.length;

  const filterPills: Array<{ id: ChecklistCategoryFilter; label: string }> = [
    { id: 'all', label: t('checklistFilterAll', { count: items.length }) },
    { id: 'critical', label: t('checklistFilterCritical', { count: criticalCount }) },
    ...(shoppingCount > 0
      ? [{ id: 'shopping' as const, label: isFr ? `Courses (${shoppingCount})` : `Shopping (${shoppingCount})` }]
      : []),
    { id: 'mechanics', label: t('checklistFilterMechanics') },
    { id: 'gear', label: t('checklistFilterGear') },
    { id: 'food', label: t('checklistFilterFood') },
    { id: 'security', label: t('checklistFilterSecurity') },
  ];

  const handleToggle = (id: string) => {
    const merged = [...items, ...hiddenSkipped].map((item) =>
      item.id === id ? { ...item, checked: !item.checked } : item
    );
    if (onUpdateTrip) {
      onUpdateTrip({ ...trip, checklist: merged });
    }
  };

  const handleRemoveShoppingItem = (id: string) => {
    const updatedChecklist = (trip.checklist || []).filter((item) => item.id !== id);
    if (onUpdateTrip) {
      onUpdateTrip({ ...trip, checklist: updatedChecklist });
    }
  };

  const handleSkipForTrip = (id: string) => {
    setOpenMenuId(null);
    const existingSkipped = trip.skippedChecklistIds || [];
    if (existingSkipped.includes(id)) return;
    if (onUpdateTrip) {
      onUpdateTrip({
        ...trip,
        skippedChecklistIds: [...existingSkipped, id],
      });
    }
  };

  const handleRestoreSkipped = (id: string) => {
    const nextSkipped = (trip.skippedChecklistIds || []).filter((x) => x !== id);
    if (onUpdateTrip) {
      onUpdateTrip({
        ...trip,
        skippedChecklistIds: nextSkipped,
      });
    }
  };

  const handleMarkUnowned = (id: string) => {
    setOpenMenuId(null);
    const existingUnowned = riderSpecs.unownedChecklistIds || [];
    if (existingUnowned.includes(id)) return;
    persistSpecs({
      ...riderSpecs,
      unownedChecklistIds: [...existingUnowned, id],
    });
  };

  const handleRestoreUnowned = (id: string) => {
    const nextUnowned = (riderSpecs.unownedChecklistIds || []).filter((x) => x !== id);
    persistSpecs({
      ...riderSpecs,
      unownedChecklistIds: nextUnowned,
    });
  };

  const handleRemoveCustomItem = (item: ChecklistItem) => {
    setOpenMenuId(null);
    if (item.isGlobalCustom) {
      const nextGlobal = (riderSpecs.customChecklistItems || []).filter((x) => x.id !== item.id);
      persistSpecs({
        ...riderSpecs,
        customChecklistItems: nextGlobal,
      });
    }
    const nextTripChecklist = (trip.checklist || []).filter((x) => x.id !== item.id);
    if (onUpdateTrip) {
      onUpdateTrip({ ...trip, checklist: nextTripChecklist });
    }
  };

  const handleAddCustomItem = (e?: React.FormEvent) => {
    e?.preventDefault();
    const trimmed = customLabel.trim();
    if (!trimmed) return;
    const newItem: CustomChecklistItem = {
      id: `custom-${Date.now()}`,
      label: trimmed,
      category: 'gear',
      checked: false,
      critical: customCritical,
      isCustom: true,
      isGlobalCustom: customAllRides,
    };
    if (customAllRides) {
      persistSpecs({
        ...riderSpecs,
        customChecklistItems: [...(riderSpecs.customChecklistItems || []), newItem],
      });
    } else if (onUpdateTrip) {
      onUpdateTrip({
        ...trip,
        checklist: [...(trip.checklist || []), newItem],
      });
    }
    setCustomLabel('');
    setCustomCritical(false);
    setIsAddingCustom(false);
  };

  // Non-destructive reset: uncheck ticked items only; keep unowned, skipped, and custom items intact.
  const handleRegenerate = () => {
    const nextChecklist = [...items, ...hiddenSkipped].map((item) => ({
      ...item,
      checked: false,
    }));
    if (onUpdateTrip) {
      onUpdateTrip({ ...trip, checklist: nextChecklist });
    }
  };

  return (
    <Card
      title={t('checklistTitle')}
      badge={
        <div className="flex items-center gap-2 flex-wrap">
          <Button variant="ghost"
            type="button"
            onClick={handleRegenerate}
            title={t('resetChecklistTitle')}
            className={`flex items-center gap-1.5 text-xs font-medium px-3 py-1.5 rounded-full hover:brightness-[0.97] dark:hover:brightness-110 transition-all cursor-pointer ${GREYSCALE_TOKENS.surface} ${GREYSCALE_TOKENS.primary} ${CHIP_DUOTONE_ISOLATION_CLASSES}`}
          >
            <ArrowCounterClockwise className="w-4 h-4 text-current" />
            <span>{t('resetBtn')}</span>
          </Button>

          <Badge
            variant={isAllReady ? 'emerald' : 'yellow-vest'}
            size="md"
            dot
            className="py-1.5 px-3 tnum"
          >
            {isAllReady ? t('readyStatus') : `${completedCount}/${items.length}`}
          </Badge>
        </div>
      }
    >
      {/* Segmented Asphalt Road-Lane Progress Dashes */}
      <div className="flex items-center gap-1.5 mb-3" aria-hidden="true">
        {Array.from({ length: segmentTotal }).map((_, idx) => (
          <div
            key={idx}
            className={`h-1.5 flex-1 rounded-full transition-colors ${
              idx < activeSegments
                ? isAllReady
                  ? CHIP_TOKENS.emerald.dot
                  : CHIP_TOKENS['yellow-vest'].dot
                : 'bg-pod dark:bg-chip'
            }`}
          />
        ))}
      </div>

      {/* Category Filter Pill Bar + Hide Checked Toggle */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 mb-3">
        <div
          role="tablist"
          aria-label={t('checklistFilterAria')}
          className="flex flex-wrap items-center gap-1.5 py-0.5 min-w-0 flex-1"
        >
          {filterPills.map((pill) => {
            const isSelected = activeFilter === pill.id;
            const isCriticalPill = pill.id === 'critical';
            return (
              <Button variant="ghost"
                key={pill.id}
                type="button"
                role="tab"
                aria-selected={isSelected}
                onClick={() => setActiveFilter(pill.id)}
                className={`min-h-[38px] px-3 py-1.5 rounded-full text-xs font-rounded font-semibold whitespace-nowrap shrink-0 transition-all cursor-pointer select-none tnum ${CHIP_RING_BASE} ${
                  isSelected
                    ? isCriticalPill
                      ? `${CHIP_TOKENS.orange.surface} ${CHIP_TOKENS.orange.primary} ${CHIP_TOKENS.orange.selectedRing}`
                      : `${CHIP_TOKENS['yellow-vest'].surface} ${CHIP_TOKENS['yellow-vest'].primary} ${CHIP_TOKENS['yellow-vest'].selectedRing}`
                    : `bg-pod hover:bg-chip text-ink-secondary hover:text-ink ${CHIP_RING_UNSELECTED}`
                }`}
              >
                {pill.label}
              </Button>
            );
          })}
        </div>

        <Button variant="ghost"
          type="button"
          onClick={() => setHideChecked((prev) => !prev)}
          aria-pressed={hideChecked}
          aria-label={t('checklistHideChecked')}
          title={
            hideChecked && completedCount > 0
              ? `${t('checklistHideChecked')} (${completedCount})`
              : t('checklistHideChecked')
          }
          className={`self-start sm:self-auto inline-flex items-center justify-center w-9 h-9 p-0 rounded-full shrink-0 transition-all cursor-pointer select-none ${CHIP_RING_BASE} ${CHIP_DUOTONE_ISOLATION_CLASSES} ${
            hideChecked
              ? `${CHIP_TOKENS.emerald.surface} ${CHIP_TOKENS.emerald.primary} ${CHIP_TOKENS.emerald.selectedRing}`
              : `${GREYSCALE_TOKENS.surface} ${GREYSCALE_TOKENS.primary} ${CHIP_RING_UNSELECTED} hover:text-ink`
          }`}
        >
          {hideChecked ? (
            <Eye className="w-4 h-4 text-current shrink-0" />
          ) : (
            <EyeSlash className="w-4 h-4 text-current shrink-0" />
          )}
        </Button>
      </div>

      {/* Quiet Safety Notes (never dock readiness score) */}
      {visibleSafetyNotes.length > 0 && (
        <div className="mb-3 space-y-1.5">
          {visibleSafetyNotes.map((note) => (
            <div
              key={note.id}
              className="flex items-start gap-2 rounded-xl bg-amber-500/10 border border-amber-500/25 px-3 py-2 text-xs text-amber-800 dark:text-amber-200"
            >
              <TriangleAlert className="w-3.5 h-3.5 shrink-0 mt-0.5 text-amber-600 dark:text-amber-400" />
              <span className="flex-1 leading-snug">{note.message}</span>
              <button
                type="button"
                onClick={() => setDismissedNoteIds((prev) => [...prev, note.id])}
                aria-label={isFr ? 'Masquer la note' : 'Dismiss note'}
                className="p-0.5 rounded text-amber-700/70 hover:text-amber-900 dark:text-amber-300/70 dark:hover:text-amber-100 cursor-pointer"
              >
                <X className="w-3.5 h-3.5" />
              </button>
            </div>
          ))}
        </div>
      )}

      {/* Checklist Capsules */}
      <div ref={menuContainerRef} className="space-y-2">
        {visibleItems.length === 0 ? (
          <div className="rounded-pod bg-pod p-4 text-center text-xs text-ink-muted space-y-2">
            <p className="tnum">
              {categoryFilteredItems.length === 0
                ? t('checklistEmptyCategory')
                : t('checklistEmptyAllPacked', { count: hiddenInCategoryCount })}
            </p>
            {categoryFilteredItems.length > 0 && hideChecked && (
              <Button variant="ghost"
                type="button"
                onClick={() => setHideChecked(false)}
                className="px-3 py-1 rounded-full text-xs font-rounded font-semibold bg-card hover:bg-chip text-ink transition-colors cursor-pointer tnum"
              >
                {t('checklistShowChecked', { count: hiddenInCategoryCount })}
              </Button>
            )}
          </div>
        ) : (
          visibleItems.map((item) => {
            const displayLabel = item.id.startsWith('tire-setup-')
              ? item.label
              : getChecklistItemLabel(item, trip.route?.distanceKm, lang, {
                  isTubeless,
                  carbTargetGPerHr: riderSpecs.carbTargetGPerHr,
                  nutritionPreference: riderSpecs.nutritionPreference,
                  bidonSizeMl: riderSpecs.bidonSizeMl,
                  frameBottleSlots: riderSpecs.frameBottleSlots,
                  tempC: trip.weather?.temperatureC,
                });
            return (
              <div
                key={item.id}
                role="checkbox"
                aria-checked={item.checked}
                tabIndex={0}
                onClick={() => handleToggle(item.id)}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' || e.key === ' ') {
                    e.preventDefault();
                    handleToggle(item.id);
                  }
                }}
                className={`flex items-start sm:items-center gap-3 pl-3 pr-3.5 sm:pr-5 py-2.5 rounded-2xl sm:rounded-full text-[13px] cursor-pointer select-none transition-all duration-150 active:scale-[0.99] focus:outline-none focus-visible:ring-2 focus-visible:ring-inset focus-visible:ring-ink/30 ${
                  item.checked
                    ? 'bg-pod/70 text-ink-secondary hover:bg-pod'
                    : 'bg-pod hover:bg-chip/80 text-ink'
                }`}
              >
                {item.checked ? (
                  <div className="animate-apple-check-pop">
                    <IconBadge
                      theme="emerald"
                      icon={Check}
                      size="xs"
                      isSelected
                      solidBacker
                      className="mt-0.5 sm:mt-0"
                      iconClassName="stroke-[2.8]"
                    />
                  </div>
                ) : (
                  <span className="w-6 h-6 mt-0.5 sm:mt-0 rounded-full flex items-center justify-center shrink-0 bg-card ring-2 ring-inset ring-zinc-300/70 dark:bg-chip dark:ring-zinc-600/60 transition-colors" />
                )}

                <div className="flex-1 min-w-0 flex items-center justify-between gap-2">
                  <span
                    className={`leading-snug ${
                      item.checked ? 'text-ink-muted line-through decoration-ink-muted/40' : 'font-medium text-ink'
                    }`}
                  >
                    {displayLabel}
                  </span>
                  <div className="flex items-center gap-1.5 shrink-0 relative">
                    {isShoppingChecklistItem(item) && (
                      <Badge variant="emerald" size="xs" className="shrink-0">
                        {isFr ? 'Course' : 'Shopping'}
                      </Badge>
                    )}
                    {item.critical && !item.checked && (
                      <Badge variant="orange" size="xs" className="shrink-0">
                        {t('requiredBadge')}
                      </Badge>
                    )}
                    {isShoppingChecklistItem(item) ? (
                      <button
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation();
                          handleRemoveShoppingItem(item.id);
                        }}
                        aria-label={isFr ? `Retirer ${displayLabel}` : `Remove ${displayLabel}`}
                        title={isFr ? 'Retirer de la liste' : 'Remove from list'}
                        className="p-1 rounded-md text-ink-muted hover:text-ink hover:bg-chip transition-colors cursor-pointer"
                      >
                        <X className="w-3.5 h-3.5" aria-hidden="true" />
                      </button>
                    ) : (
                      <>
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            setOpenMenuId((prev) => (prev === item.id ? null : item.id));
                          }}
                          aria-label={isFr ? `Options pour ${displayLabel}` : `Options for ${displayLabel}`}
                          aria-expanded={openMenuId === item.id}
                          className="p-1.5 rounded-full text-ink-muted hover:text-ink hover:bg-chip transition-colors cursor-pointer"
                        >
                          <MoreHorizontal className="w-4 h-4" aria-hidden="true" />
                        </button>

                        {openMenuId === item.id && (
                          <div
                            onClick={(e) => e.stopPropagation()}
                            className="absolute right-0 top-full mt-1.5 z-40 w-52 rounded-2xl bg-card p-1.5 shadow-xl ring-1 ring-inset ring-ink/10 dark:ring-white/15 space-y-0.5"
                          >
                            {item.isCustom ? (
                              <button
                                type="button"
                                onClick={() => handleRemoveCustomItem(item)}
                                className="w-full flex items-center gap-2 px-2.5 py-2 rounded-xl text-left text-xs font-medium text-rose-600 dark:text-rose-400 hover:bg-pod transition-colors cursor-pointer"
                              >
                                <Trash className="w-3.5 h-3.5 shrink-0" />
                                <span>{isFr ? 'Supprimer l’élément' : 'Remove item'}</span>
                              </button>
                            ) : (
                              <>
                                <button
                                  type="button"
                                  onClick={() => handleSkipForTrip(item.id)}
                                  className="w-full flex items-center gap-2 px-2.5 py-2 rounded-xl text-left text-xs font-medium text-ink hover:bg-pod transition-colors cursor-pointer"
                                >
                                  <EyeSlash className="w-3.5 h-3.5 shrink-0 text-ink-muted" />
                                  <span>{isFr ? 'Ignorer pour cette sortie' : 'Skip for this ride'}</span>
                                </button>
                                <button
                                  type="button"
                                  onClick={() => handleMarkUnowned(item.id)}
                                  className="w-full flex items-center gap-2 px-2.5 py-2 rounded-xl text-left text-xs font-medium text-ink hover:bg-pod transition-colors cursor-pointer"
                                >
                                  <Trash className="w-3.5 h-3.5 shrink-0 text-ink-muted" />
                                  <span>{isFr ? 'Je n’ai pas cet équipement' : "I don't own this"}</span>
                                </button>
                              </>
                            )}
                          </div>
                        )}
                      </>
                    )}
                  </div>
                </div>
              </div>
            );
          })
        )}
      </div>

      {/* Inline + Add custom gear item */}
      <div className="mt-3">
        {!isAddingCustom ? (
          <button
            type="button"
            onClick={() => setIsAddingCustom(true)}
            className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-pod hover:bg-chip text-xs font-rounded font-semibold text-ink-secondary hover:text-ink transition-colors cursor-pointer"
          >
            <Plus className="w-3.5 h-3.5" />
            <span>{isFr ? 'Ajouter un équipement' : 'Add item'}</span>
          </button>
        ) : (
          <form
            onSubmit={handleAddCustomItem}
            className="rounded-pod bg-pod p-3 space-y-2.5 ring-1 ring-inset ring-ink/10 dark:ring-white/10"
          >
            <input
              type="text"
              value={customLabel}
              onChange={(e) => setCustomLabel(e.target.value)}
              placeholder={isFr ? 'Ex. Pompe CO2, antivol léger…' : 'e.g. Mini pump, frame bag…'}
              autoFocus
              className="w-full rounded-full bg-card px-3.5 py-2 text-xs font-body text-ink placeholder:text-ink-muted focus:outline-none focus:ring-2 focus:ring-inset focus:ring-volt"
            />
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap items-center gap-1.5">
                <button
                  type="button"
                  onClick={() => setCustomAllRides(false)}
                  className={`px-2.5 py-1 rounded-full text-[11px] font-rounded font-bold transition-colors cursor-pointer ${
                    !customAllRides ? 'bg-ink text-ink-inverse' : 'bg-card text-ink-secondary hover:text-ink'
                  }`}
                >
                  {isFr ? 'Cette sortie' : 'This ride'}
                </button>
                <button
                  type="button"
                  onClick={() => setCustomAllRides(true)}
                  className={`px-2.5 py-1 rounded-full text-[11px] font-rounded font-bold transition-colors cursor-pointer ${
                    customAllRides ? 'bg-ink text-ink-inverse' : 'bg-card text-ink-secondary hover:text-ink'
                  }`}
                >
                  {isFr ? 'Toutes mes sorties' : 'All rides'}
                </button>
                <button
                  type="button"
                  onClick={() => setCustomCritical((v) => !v)}
                  className={`px-2.5 py-1 rounded-full text-[11px] font-rounded font-bold transition-colors cursor-pointer ${
                    customCritical
                      ? `${CHIP_TOKENS.orange.surface} ${CHIP_TOKENS.orange.primary}`
                      : 'bg-card text-ink-secondary hover:text-ink'
                  }`}
                >
                  {isFr ? 'Essentiel' : 'Essential'}
                </button>
              </div>
              <div className="flex items-center gap-1.5">
                <button
                  type="button"
                  onClick={() => {
                    setIsAddingCustom(false);
                    setCustomLabel('');
                  }}
                  className="px-2.5 py-1 rounded-full text-[11px] font-rounded font-semibold text-ink-muted hover:text-ink cursor-pointer"
                >
                  {isFr ? 'Annuler' : 'Cancel'}
                </button>
                <button
                  type="submit"
                  disabled={!customLabel.trim()}
                  className="px-3 py-1 rounded-full bg-volt text-[#111111] text-[11px] font-rounded font-bold disabled:opacity-40 cursor-pointer"
                >
                  {isFr ? 'Ajouter' : 'Add'}
                </button>
              </div>
            </div>
          </form>
        )}
      </div>

      {/* Collapsible Hidden Items Drawer */}
      {hiddenTotal > 0 && (
        <div className="mt-3 pt-2.5 border-t border-chip dark:border-white/10">
          <button
            type="button"
            onClick={() => setShowHiddenDrawer((v) => !v)}
            className="w-full flex items-center justify-between gap-2 py-1 text-xs font-rounded font-semibold text-ink-muted hover:text-ink transition-colors cursor-pointer tnum"
          >
            <span>
              {isFr ? `Éléments masqués (${hiddenTotal})` : `Hidden items (${hiddenTotal})`}
            </span>
            <ChevronDown
              className={`w-3.5 h-3.5 transition-transform ${showHiddenDrawer ? 'rotate-180' : ''}`}
            />
          </button>

          {showHiddenDrawer && (
            <div className="mt-2 space-y-3">
              {hiddenSkipped.length > 0 && (
                <div className="space-y-1.5">
                  <p className="text-[11px] font-rounded font-bold uppercase tracking-wider text-ink-muted">
                    {isFr ? 'Ignorés pour cette sortie' : 'Skipped for this ride'}
                  </p>
                  {hiddenSkipped.map((item) => {
                    const label = getChecklistItemLabel(item, trip.route?.distanceKm, lang);
                    return (
                      <div
                        key={item.id}
                        className="flex items-center justify-between gap-2 rounded-xl bg-pod px-3 py-2 text-xs"
                      >
                        <span className="text-ink-secondary truncate">{label}</span>
                        <button
                          type="button"
                          onClick={() => handleRestoreSkipped(item.id)}
                          className="inline-flex items-center gap-1 rounded-full bg-card hover:bg-chip px-2.5 py-1 text-[11px] font-rounded font-bold text-ink shrink-0 cursor-pointer"
                        >
                          <ArrowCounterClockwise className="w-3 h-3" />
                          <span>{isFr ? 'Rétablir' : 'Restore'}</span>
                        </button>
                      </div>
                    );
                  })}
                </div>
              )}

              {hiddenUnowned.length > 0 && (
                <div className="space-y-1.5">
                  <p className="text-[11px] font-rounded font-bold uppercase tracking-wider text-ink-muted">
                    {isFr ? 'Marqués comme non possédés' : "Marked as don't own"}
                  </p>
                  {hiddenUnowned.map((item) => {
                    const label = getChecklistItemLabel(item, trip.route?.distanceKm, lang);
                    return (
                      <div
                        key={item.id}
                        className="flex items-center justify-between gap-2 rounded-xl bg-pod px-3 py-2 text-xs"
                      >
                        <span className="text-ink-secondary truncate">{label}</span>
                        <button
                          type="button"
                          onClick={() => handleRestoreUnowned(item.id)}
                          className="inline-flex items-center gap-1 rounded-full bg-card hover:bg-chip px-2.5 py-1 text-[11px] font-rounded font-bold text-ink shrink-0 cursor-pointer"
                        >
                          <ArrowCounterClockwise className="w-3 h-3" />
                          <span>{isFr ? 'Rétablir' : 'Restore'}</span>
                        </button>
                      </div>
                    );
                  })}
                </div>
              )}
            </div>
          )}
        </div>
      )}

      {items.length > 6 && (
        <div className="mt-3 pt-2.5 flex items-center justify-between text-xs text-ink-muted">
          <span>{t('checklistFooterHint')}</span>
          <span className="font-rounded font-medium tnum">
            {completedCount}/{items.length}
          </span>
        </div>
      )}
    </Card>
  );
};
