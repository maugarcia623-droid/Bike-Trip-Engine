import { ChecklistItem, generateTripChecklist, TripProfile } from '../types/trip';
import { RiderBikeSpecs } from '../types/specs';
import { getArchetypeFromTag } from './archetypeChips';
import { getActiveBike } from './specsStorage';

export interface ChecklistSafetyNote {
  id: string;
  itemId: string;
  message: string;
}

export interface EffectiveChecklistState {
  items: ChecklistItem[];
  hiddenSkipped: ChecklistItem[];
  hiddenUnowned: ChecklistItem[];
  safetyNotes: ChecklistSafetyNote[];
}

const LIGHT_SAFETY_IDS = new Set([
  'chip-night-beam',
  'vis-lowlight-beam',
  'esc-lights',
  'chk-lights',
]);

const FLAT_SAFETY_IDS = new Set([
  'tire-setup-tubeless',
  'tire-setup-tube',
  'mech-spares',
  'mech-puncture-kit',
]);

const RAIN_SAFETY_IDS = new Set(['chip-bad-weather', 'chk-shell']);

/**
 * Computes the rider's personalized checklist state:
 * - Generated items for the trip archetype/weather/bike
 * - Global custom items from `riderSpecs.customChecklistItems` + trip-local custom/shopping items
 * - Partitions out items marked "Skip for this ride" (`trip.skippedChecklistIds`) or
 *   "I don't own this" (`riderSpecs.unownedChecklistIds`) with zero score penalty
 * - Surfaces quiet, non-blocking safety notes when relevant safety gear is marked unowned
 */
export function buildEffectiveChecklistState(
  trip: TripProfile,
  riderSpecs: RiderBikeSpecs,
  lang: 'en' | 'fr'
): EffectiveChecklistState {
  const isFr = lang === 'fr';
  const activeBike = getActiveBike(riderSpecs);
  const isTubeless = Boolean(activeBike?.isTubeless);
  const effectiveMode = getArchetypeFromTag(trip.tag, trip.name);
  const effectiveTag = effectiveMode === 'COMMUTE' ? 'VÉLOTAF' : effectiveMode;
  const totalDays = trip.stages?.length || 1;

  const fresh = generateTripChecklist(effectiveTag, trip.route?.distanceKm, trip.weather, {
    lang,
    customChips: trip.customChips,
    totalDays,
    isTubeless,
    carbTargetGPerHr: riderSpecs.carbTargetGPerHr,
    nutritionPreference: riderSpecs.nutritionPreference,
    bidonSizeMl: riderSpecs.bidonSizeMl,
    frameBottleSlots: riderSpecs.frameBottleSlots,
  });

  const tireSetupItem: ChecklistItem = {
    id: isTubeless ? 'tire-setup-tubeless' : 'tire-setup-tube',
    label: isTubeless
      ? isFr
        ? `Kit mèches Tubeless + cartouche CO2 & niveau préventif (${activeBike.name})`
        : `Tubeless tire plugs (bacon strips) + CO2 & sealant check (${activeBike.name})`
      : isFr
      ? `Chambre à air de secours + démonte-pneus & mini-pompe (${activeBike.name})`
      : `Spare inner tube + tire levers & mini-pump (${activeBike.name})`,
    category: 'gear',
    checked: false,
    critical: true,
  };

  const existing = trip.checklist || [];
  const checkedMap = new Map(existing.map((item) => [item.id, item.checked]));

  const mergedFresh = [
    tireSetupItem,
    ...fresh.filter((i) => i.id !== 'mech-spares' && !i.id.startsWith('tire-setup-')),
  ];

  const globalCustomItems: ChecklistItem[] = (riderSpecs.customChecklistItems || []).map((item) => ({
    ...item,
    isCustom: true,
    isGlobalCustom: true,
  }));

  const shoppingItems = existing.filter(
    (item) => item.isShoppingItem || item.id.startsWith('shop-')
  );

  const localCustomItems: ChecklistItem[] = existing
    .filter(
      (item) =>
        (item.isCustom || item.id.startsWith('custom-')) &&
        !item.isGlobalCustom &&
        !(item.isShoppingItem || item.id.startsWith('shop-')) &&
        !globalCustomItems.some((g) => g.id === item.id)
    )
    .map((item) => ({ ...item, isCustom: true, isGlobalCustom: false }));

  const combinedById = new Map<string, ChecklistItem>();
  for (const item of [...mergedFresh, ...globalCustomItems, ...localCustomItems, ...shoppingItems]) {
    if (!combinedById.has(item.id)) {
      combinedById.set(item.id, {
        ...item,
        checked: checkedMap.has(item.id) ? Boolean(checkedMap.get(item.id)) : item.checked,
      });
    }
  }

  const unownedSet = new Set(riderSpecs.unownedChecklistIds || []);
  const skippedSet = new Set(trip.skippedChecklistIds || []);

  const items: ChecklistItem[] = [];
  const hiddenSkipped: ChecklistItem[] = [];
  const hiddenUnowned: ChecklistItem[] = [];

  for (const item of combinedById.values()) {
    const isUserOwnedItem = Boolean(item.isCustom || item.isShoppingItem || item.id.startsWith('shop-'));
    if (!isUserOwnedItem && unownedSet.has(item.id)) {
      hiddenUnowned.push(item);
    } else if (skippedSet.has(item.id)) {
      hiddenSkipped.push(item);
    } else {
      items.push(item);
    }
  }

  // Quiet, non-blocking safety notes (never dock Readiness Score).
  // Never fire a safety note if the rider still has an active (visible/checked) item covering that safety group.
  const safetyNotes: ChecklistSafetyNote[] = [];
  const seenNoteGroups = new Set<string>();
  const distanceKm = trip.route?.distanceKm ?? 0;
  const precipRisk = trip.weather?.precipitationRiskPercent ?? 0;
  const hasActiveLight = items.some((i) => LIGHT_SAFETY_IDS.has(i.id));
  const hasActiveFlat = items.some((i) => FLAT_SAFETY_IDS.has(i.id));
  const hasActiveRain = items.some((i) => RAIN_SAFETY_IDS.has(i.id));

  for (const hiddenItem of hiddenUnowned) {
    if (LIGHT_SAFETY_IDS.has(hiddenItem.id) && !hasActiveLight && !seenNoteGroups.has('lights')) {
      seenNoteGroups.add('lights');
      safetyNotes.push({
        id: 'note-lights',
        itemId: hiddenItem.id,
        message: isFr
          ? 'Tu as indiqué ne pas avoir d’éclairage — cette sortie comporte des passages sombres, pense à décaler vers le jour.'
          : 'You marked lights as not owned — this ride includes low-light sections, so consider shifting toward daylight.',
      });
    } else if (
      FLAT_SAFETY_IDS.has(hiddenItem.id) &&
      !hasActiveFlat &&
      distanceKm >= 25 &&
      !seenNoteGroups.has('flat-repair')
    ) {
      seenNoteGroups.add('flat-repair');
      safetyNotes.push({
        id: 'note-flat-repair',
        itemId: hiddenItem.id,
        message: isFr
          ? 'Pas de kit crevaison dans ton équipement — garde une option train ou secours en tête sur cette distance.'
          : 'No flat-repair kit in your gear — keep a transit or pickup backup in mind on this distance.',
      });
    } else if (
      RAIN_SAFETY_IDS.has(hiddenItem.id) &&
      !hasActiveRain &&
      precipRisk >= 35 &&
      !seenNoteGroups.has('rain')
    ) {
      seenNoteGroups.add('rain');
      safetyNotes.push({
        id: 'note-rain',
        itemId: hiddenItem.id,
        message: isFr
          ? 'Équipement pluie marqué comme non possédé — vérifie la météo heure par heure avant de partir.'
          : 'Rain gear marked as not owned — check the hourly forecast before rolling out.',
      });
    }
  }

  return {
    items,
    hiddenSkipped,
    hiddenUnowned,
    safetyNotes,
  };
}

/**
 * The checklist exactly as the "Before you leave" card shows it: freshly generated for the
 * trip's archetype / weather / bike, with a bike-specific tyre-repair item swapped in,
 * user customizations applied, and the rider's saved ticks carried over by id.
 *
 * Shared by the checklist card and the Ride Readiness score so both always count the same items.
 */
export function buildEffectiveChecklist(
  trip: TripProfile,
  riderSpecs: RiderBikeSpecs,
  lang: 'en' | 'fr'
): ChecklistItem[] {
  return buildEffectiveChecklistState(trip, riderSpecs, lang).items;
}
