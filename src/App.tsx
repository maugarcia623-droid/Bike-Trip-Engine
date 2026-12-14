import React, { useState, useEffect, Suspense } from 'react';
import { Button } from "@/components/arc/button/button";
import {
  loadRiderBikeSpecs,
  saveRiderBikeSpecs,
  getActiveBike,
  hasSavedRiderBikeSpecs,
  getEffectiveRiderSpecs,
  normalizeRiderBikeSpecs,
} from "./utils/specsStorage";
import { ConfirmModal } from "./components/common/ConfirmModal";
import { BikeCategory, RiderBikeSpecs } from "./types/specs";
import { Analytics } from '@vercel/analytics/react';
import { IconContext } from '@/components/icons';
import { generateTripChecklist, TripProfile, WeatherCondition } from "./types/trip";

const RiderBikeSpecsModal = React.lazy(() =>
  import('./components/settings/RiderBikeSpecsModal').then((m) => ({
    default: m.RiderBikeSpecsModal,
  }))
);
const FeedbackModal = React.lazy(() =>
  import('./components/FeedbackModal').then((m) => ({ default: m.FeedbackModal }))
);
const ShareTelemetryModal = React.lazy(() =>
  import('./components/ShareTelemetryModal').then((m) => ({ default: m.ShareTelemetryModal }))
);
import {
  loadTrips,
  saveTrips,
  getActiveTripId,
  setActiveTripId as saveActiveTripId,
  generateRandomPresetTrips,
  buildDefaultNewTripTemplate,
  loadSyncMeta,
  saveSyncMeta,
  createEmptySyncMeta,
  type LocalSyncMeta,
} from './utils/storage';
import { ThemeProvider, useTheme } from './context/ThemeContext';
import {
  Language,
  LanguageProvider,
  STORAGE_KEY_LANG,
  loadInitialLanguage,
  useTranslation,
} from './context/LanguageContext';
import { TopTelemetryBar } from './components/navigation/TopTelemetryBar';
import { DashboardEmptyState } from './components/dashboard/DashboardEmptyState';
import {
  applyToolDocumentMeta,
  FreeWebToolId,
  parseToolFromLocation,
} from './utils/toolCatalog';
import {
  AppView,
  buildNavigationHistoryState,
  getAppPath,
  hasSpecialEntryLocation,
  HomeMobileView,
  parseAppLocation,
  resolvePopStateRoute,
} from './utils/appNavigation';
import { trackCadenceEvent } from './utils/analytics';

const QuickCommandModal = React.lazy(() =>
  import('./components/navigation/QuickCommandModal').then((m) => ({
    default: m.QuickCommandModal,
  }))
);

const HomeScreen = React.lazy(() =>
  import('./components/home/HomeScreen').then((m) => ({ default: m.HomeScreen }))
);
const BentoDashboard = React.lazy(() =>
  import('./components/dashboard/BentoDashboard').then((m) => ({ default: m.BentoDashboard }))
);
const ConfiguratorScreen = React.lazy(() =>
  import('./components/configurator/ConfiguratorScreen').then((m) => ({ default: m.ConfiguratorScreen }))
);
const PrintFlightSheet = React.lazy(() =>
  import('./components/print/PrintFlightSheet').then((m) => ({ default: m.PrintFlightSheet }))
);
const OnboardingModal = React.lazy(() =>
  import('./components/OnboardingModal').then((m) => ({ default: m.OnboardingModal }))
);
const FreeWebToolsView = React.lazy(() =>
  import('./components/tools/FreeWebToolsView').then((m) => ({ default: m.FreeWebToolsView }))
);

function ViewLoadingFallback() {
  return (
    <div className="max-w-4xl mx-auto px-4 py-16 flex items-center justify-center">
      <div className="rounded-full bg-card px-5 py-2.5 text-xs font-semibold text-ink-muted ring-1 ring-inset ring-black/10 dark:ring-white/10 animate-pulse">
        Loading…
      </div>
    </div>
  );
}
import type { SharedPlanMeta } from './utils/planShare';
import { AuthProvider, useAuth } from './context/AuthContext';
import { loadUserProfile, saveUserProfile } from './utils/userProfileStorage';

function hasSharedPlanInLocation(loc: Pick<Location, 'pathname' | 'search' | 'hash'>): boolean {
  const path = loc.pathname || '';
  const search = loc.search || '';
  const hash = loc.hash || '';
  if (/^\/p\/[a-z0-9]{6,16}\/?$/i.test(path)) return true;
  if (/(?:^|[?&])(plan|p)=/i.test(search)) return true;
  if (/(?:^|[#&])(plan|p)=/i.test(hash)) return true;
  return false;
}

const AuthModal = React.lazy(() =>
  import('./components/auth/AuthModal').then((m) => ({ default: m.AuthModal }))
);
const ResetPasswordModal = React.lazy(() =>
  import('./components/auth/ResetPasswordModal').then((m) => ({ default: m.ResetPasswordModal }))
);

const STORAGE_KEY_ONBOARDED = 'bike_trip_engine_onboarded_v1';

function hasPotentialSupabaseSession(): boolean {
  if (typeof window === 'undefined') return false;
  try {
    for (let i = 0; i < localStorage.length; i++) {
      const key = localStorage.key(i);
      if (
        key &&
        (key.startsWith('sb-') || key.includes('supabase.auth.token')) &&
        key.endsWith('-auth-token')
      ) {
        const item = localStorage.getItem(key);
        if (item && item.includes('access_token')) {
          return true;
        }
      }
    }
  } catch {
    return false;
  }
  return false;
}

interface CockpitErrorBoundaryProps {
  children: React.ReactNode;
  onResetCockpit: () => void;
}

interface CockpitErrorBoundaryState {
  error: Error | null;
}

class CockpitErrorBoundary extends React.Component<
  CockpitErrorBoundaryProps,
  CockpitErrorBoundaryState
> {
  constructor(props: CockpitErrorBoundaryProps) {
    super(props);
    this.state = { error: null };
  }

  static getDerivedStateFromError(error: Error): CockpitErrorBoundaryState {
    return { error };
  }

  componentDidCatch(error: Error, info: React.ErrorInfo): void {
    console.error('Cockpit render error caught by ErrorBoundary:', error, info);
  }

  render() {
    if (this.state.error) {
      return (
        <div className="max-w-xl mx-auto px-4 py-16 text-center">
          <div className="rounded-card bg-card text-ink p-6 ring-1 ring-inset ring-black/10 dark:ring-white/10 shadow-lg space-y-3">
            <h2 className="text-lg font-bold font-rounded text-ink">
              Ride plan temporarily unavailable
            </h2>
            <p className="text-xs text-ink-muted tnum break-words">
              {this.state.error.message}
            </p>
            <div className="pt-2 flex items-center justify-center gap-3">
              <Button
                variant="primary"
                size="md"
                onClick={() => {
                  this.setState({ error: null });
                  this.props.onResetCockpit();
                }}
                className="min-h-[44px] px-4 py-2 rounded-full text-xs font-bold cursor-pointer"
              >
                Reload Cadence
              </Button>
            </div>
          </div>
        </div>
      );
    }
    return this.props.children;
  }
}

function markOnboardingSeen(): void {
  try {
    localStorage.setItem(STORAGE_KEY_ONBOARDED, 'true');
  } catch (e) {
    console.error('Error saving onboarding state:', e);
  }
}

function AppContent() {
  const { isDark } = useTheme();
  const { lang, t } = useTranslation();
  const {
    user,
    setSyncStatus,
    setLastSyncedAt,
    registerForceSync,
    isAuthModalOpen,
    isPasswordRecoveryOpen,
  } = useAuth();
  const [trips, setTrips] = useState<TripProfile[]>(() => loadTrips());
  const [activeTripId, setActiveTripId] = useState<string>(() =>
    getActiveTripId(trips)
  );
  const [riderSpecs, setRiderSpecs] = useState(loadRiderBikeSpecs);
  const [isSpecsModalOpen, setIsSpecsModalOpen] = useState(false);
  const [confirmDialog, setConfirmDialog] = useState<
    | { kind: 'minOneAlert' }
    | { kind: 'deleteTrip'; tripId: string; tripName: string }
    | { kind: 'resetDefaults' }
    | null
  >(null);
  const [isFeedbackModalOpen, setIsFeedbackModalOpen] = useState(false);
  const [isShareModalOpen, setIsShareModalOpen] = useState(false);
  const [isTopMenuOpen, setIsTopMenuOpen] = useState(false);
  const [isCommandPaletteOpen, setIsCommandPaletteOpen] = useState(false);
  const [isRideBriefOpen, setIsRideBriefOpen] = useState(false);
  const [sharedPlanBanner, setSharedPlanBanner] = useState<
    ({ name: string; needsPersonalization?: boolean } & SharedPlanMeta) | null
  >(null);

  const initialParsedRoute = React.useMemo(() => {
    if (typeof window === 'undefined') {
      return { view: 'home' as AppView, homeMobileView: 'home' as HomeMobileView, toolId: 'hub' as FreeWebToolId, isCanonicalPath: true };
    }
    return parseAppLocation(window.location);
  }, []);

  const [toolsInitialTab, setToolsInitialTab] = useState<FreeWebToolId>(initialParsedRoute.toolId);

  const isCloudApplyingRef = React.useRef(false);
  const saveTimeoutRef = React.useRef<ReturnType<typeof setTimeout> | null>(null);
  const lastSyncedPayloadHashRef = React.useRef<string>('');
  const syncMetaRef = React.useRef<LocalSyncMeta>(loadSyncMeta());
  const hasHydratedCloudForUserRef = React.useRef<string | null>(null);
  const syncInFlightRef = React.useRef<Promise<void> | null>(null);
  const pendingResyncRef = React.useRef<boolean>(false);
  const lastCloudSyncAtMsRef = React.useRef<number>(0);
  const latestUserIdRef = React.useRef<string | null>(user?.id ?? null);
  latestUserIdRef.current = user?.id ?? null;
  const latestRiderSpecsRef = React.useRef(riderSpecs);
  latestRiderSpecsRef.current = riderSpecs;
  const latestActiveTripIdRef = React.useRef(activeTripId);
  latestActiveTripIdRef.current = activeTripId;

  const persistSyncMeta = React.useCallback((next: LocalSyncMeta) => {
    syncMetaRef.current = next;
    saveSyncMeta(next);
  }, []);

  const markTripTombstone = React.useCallback(
    (tripId: string) => {
      if (!tripId) return;
      const nowIso = new Date().toISOString();
      const prev = syncMetaRef.current;
      persistSyncMeta({
        ...prev,
        tombstones: {
          ...prev.tombstones,
          trips: {
            ...prev.tombstones.trips,
            [tripId]: nowIso,
          },
        },
      });
    },
    [persistSyncMeta]
  );

  const clearTripTombstone = React.useCallback(
    (tripId: string) => {
      if (!tripId) return;
      const prev = syncMetaRef.current;
      if (!(tripId in prev.tombstones.trips)) return;
      const nextTrips = { ...prev.tombstones.trips };
      delete nextTrips[tripId];
      persistSyncMeta({
        ...prev,
        tombstones: {
          ...prev.tombstones,
          trips: nextTrips,
        },
      });
    },
    [persistSyncMeta]
  );

  const markProfileAndBikeChanges = React.useCallback(
    (prevSpecs: RiderBikeSpecs, nextSpecs: RiderBikeSpecs) => {
      const nowIso = new Date().toISOString();
      const prevMeta = syncMetaRef.current;
      const nextBikeUpdatedAt = { ...prevMeta.bikeUpdatedAt };
      const nextBikeTombstones = { ...prevMeta.tombstones.bikes };

      const prevBikesById = new Map((prevSpecs.bikes || []).map((b) => [b.id, b]));
      const nextBikesById = new Map((nextSpecs.bikes || []).map((b) => [b.id, b]));

      for (const [bikeId, bike] of nextBikesById.entries()) {
        const prior = prevBikesById.get(bikeId);
        if (!prior || JSON.stringify(prior) !== JSON.stringify(bike)) {
          nextBikeUpdatedAt[bikeId] = nowIso;
        }
        delete nextBikeTombstones[bikeId];
      }

      for (const bikeId of prevBikesById.keys()) {
        if (!nextBikesById.has(bikeId)) {
          nextBikeTombstones[bikeId] = nowIso;
          delete nextBikeUpdatedAt[bikeId];
        }
      }

      persistSyncMeta({
        ...prevMeta,
        profileUpdatedAt: nowIso,
        bikeUpdatedAt: nextBikeUpdatedAt,
        tombstones: {
          ...prevMeta.tombstones,
          bikes: nextBikeTombstones,
        },
      });
    },
    [persistSyncMeta]
  );
  const [isOnboardingOpen, setIsOnboardingOpen] = useState<boolean>(() => {
    if (typeof window === 'undefined') return false;
    // Never ambush visitors opening /tools/*, direct deep-links, or shared plan links with onboarding
    if (parseToolFromLocation(window.location).isToolsRoute) return false;
    if (hasSharedPlanInLocation(window.location)) return false;
    if (hasPotentialSupabaseSession()) return false;
    try {
      return localStorage.getItem(STORAGE_KEY_ONBOARDED) !== 'true';
    } catch {
      return false;
    }
  });

  // If user is already logged in or logs in to Supabase, mark onboarding seen
  useEffect(() => {
    if (user) {
      markOnboardingSeen();
      setIsOnboardingOpen(false);
    }
  }, [user]);

  const [homeMobileView, setHomeMobileView] = useState<HomeMobileView>(
    initialParsedRoute.homeMobileView
  );
  const [isMobileWeatherOpen, setIsMobileWeatherOpen] = useState(false);
  const [autoOpenSlicer, setAutoOpenSlicer] = useState(false);
  const tripsScrollYRef = React.useRef<number>(0);
  const [currentView, setCurrentView] = useState<AppView>(initialParsedRoute.view);

  const syncBrowserHistory = React.useCallback(
    (
      nextView: AppView,
      options?: {
        homeMobileView?: HomeMobileView;
        toolId?: FreeWebToolId;
        replace?: boolean;
      }
    ) => {
      if (typeof window === 'undefined') return;
      // Preserve one-shot entry URLs (shared plans, OAuth callbacks, PWA share targets) until consumed
      if (hasSpecialEntryLocation(window.location)) return;
      const targetMobileView: HomeMobileView =
        nextView === 'home' ? options?.homeMobileView ?? homeMobileView : 'home';
      const targetToolId: FreeWebToolId = options?.toolId ?? toolsInitialTab;
      const targetPath = getAppPath(nextView, {
        homeMobileView: targetMobileView,
        toolId: targetToolId,
        lang,
      });
      const state = buildNavigationHistoryState(nextView, targetMobileView, targetToolId);
      const currentFull = window.location.pathname + window.location.search + window.location.hash;
      if (currentFull === targetPath && !options?.replace) {
        return;
      }
      if (options?.replace) {
        window.history.replaceState(state, '', targetPath);
      } else {
        window.history.pushState(state, '', targetPath);
      }
    },
    [homeMobileView, toolsInitialTab]
  );

  // Stamp initial history state so Back/Forward returns cleanly to the landing route
  useEffect(() => {
    if (typeof window === 'undefined') return;
    if (hasSpecialEntryLocation(window.location)) return;
    const targetPath = getAppPath(currentView, {
      homeMobileView,
      toolId: toolsInitialTab,
      lang,
    });
    const state = buildNavigationHistoryState(currentView, homeMobileView, toolsInitialTab);
    window.history.replaceState(state, '', targetPath);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const handleOpenTools = (tab: FreeWebToolId = 'hub', source = 'in-app') => {
    setToolsInitialTab(tab);
    setCurrentView('tools');
    setIsOnboardingOpen(false);
    syncBrowserHistory('tools', { toolId: tab });
    trackCadenceEvent('tool_opened', { tool: tab, source });
  };

  const handleSelectToolInView = (tab: FreeWebToolId) => {
    setToolsInitialTab(tab);
    syncBrowserHistory('tools', { toolId: tab });
    trackCadenceEvent('tool_opened', { tool: tab, source: 'tools-nav' });
  };

  const navigateAppView = (
    nextView: AppView,
    options?: { homeMobileView?: HomeMobileView; replace?: boolean }
  ) => {
    if (nextView === 'tools') {
      handleOpenTools(toolsInitialTab, 'nav');
      return;
    }
    const nextMobileView: HomeMobileView =
      nextView === 'home' ? options?.homeMobileView ?? 'home' : homeMobileView;
    if (nextView === 'home') {
      setHomeMobileView(nextMobileView);
    }
    setCurrentView(nextView);
    syncBrowserHistory(nextView, {
      homeMobileView: nextMobileView,
      replace: options?.replace,
    });
  };

  const handleHomeMobileViewChange = (nextMobileView: HomeMobileView) => {
    setHomeMobileView(nextMobileView);
    syncBrowserHistory('home', { homeMobileView: nextMobileView });
  };

  // Sync browser Back/Forward & mobile swipe-back gestures across all SPA views
  useEffect(() => {
    if (typeof window === 'undefined') return;
    const handlePopState = (event: PopStateEvent) => {
      const resolved = resolvePopStateRoute(window.location, event.state);
      setIsTopMenuOpen(false);
      setIsCommandPaletteOpen(false);
      if (resolved.view === 'tools') {
        setToolsInitialTab(resolved.toolId);
        setCurrentView('tools');
        setIsOnboardingOpen(false);
      } else if (resolved.view === 'home') {
        setHomeMobileView(resolved.homeMobileView);
        setCurrentView('home');
        if (resolved.homeMobileView === 'trips') {
          window.requestAnimationFrame(() => {
            window.scrollTo({ top: tripsScrollYRef.current, behavior: 'instant' as ScrollBehavior });
          });
        }
      } else {
        setCurrentView(resolved.view);
      }
    };
    window.addEventListener('popstate', handlePopState);
    return () => window.removeEventListener('popstate', handlePopState);
  }, []);

  // Keep page <title> & meta description in sync for SEO + browser tabs, and log direct /tools landings
  const didTrackDirectToolRef = React.useRef(false);
  useEffect(() => {
    applyToolDocumentMeta(currentView === 'tools' ? toolsInitialTab : null, lang);
    if (currentView === 'tools' && !didTrackDirectToolRef.current) {
      didTrackDirectToolRef.current = true;
      trackCadenceEvent('tool_opened', { tool: toolsInitialTab, source: 'direct-url' });
    }
  }, [currentView, toolsInitialTab, lang]);

  // Shareable Group Plan Link decoder (/p/<code>, ?p=<code>, ?plan=<token>, or #plan=<token>)
  useEffect(() => {
    if (typeof window === 'undefined') return;
    if (!hasSharedPlanInLocation(window.location)) return;

    let cancelled = false;

    const loadSharedPlan = async () => {
      const {
        extractSharedPlanFromLocation,
        decodePlanShareToken,
        applyPersonalLensToSharedTrip,
      } = await import('./utils/planShare');
      const sharedRef = extractSharedPlanFromLocation(window.location);
      if (!sharedRef || cancelled) return;

      const planToken =
        sharedRef.kind === 'short'
          ? await import('./services/planShareService').then((m) =>
              m.resolveShortPlanToken(sharedRef.code)
            )
          : sharedRef.token;

      if (cancelled || !planToken) return;

      const decoded = decodePlanShareToken(planToken, lang);
      if (!decoded) return;

      const hadSavedSpecs = hasSavedRiderBikeSpecs();
      const currentSpecs = loadRiderBikeSpecs();
      const finalTrip = hadSavedSpecs
        ? applyPersonalLensToSharedTrip(decoded.trip, currentSpecs, { lang })
        : decoded.trip;

      const stampedSharedTrip: TripProfile = {
        ...finalTrip,
        updatedAt: new Date().toISOString(),
      };
      clearTripTombstone(stampedSharedTrip.id);
      setTrips((prev) => [
        stampedSharedTrip,
        ...prev.filter((existing) => existing.id !== stampedSharedTrip.id),
      ]);
      setActiveTripId(stampedSharedTrip.id);
      saveActiveTripId(stampedSharedTrip.id);
      setSharedPlanBanner({
        name: finalTrip.name,
        needsPersonalization: !hadSavedSpecs,
        ...decoded.sharedMeta,
      });
      setCurrentView('dashboard');
      markOnboardingSeen();
      setIsOnboardingOpen(false);
      trackCadenceEvent('shared_plan_opened', { kind: sharedRef.kind });

      const params = new URLSearchParams(window.location.search);
      params.delete('plan');
      params.delete('p');
      const nextSearch = params.toString();
      const hashRaw = window.location.hash || '';
      const nextHash = hashRaw.includes('plan=') || hashRaw.includes('p=') ? '' : hashRaw;
      const cleanUrl = '/plan' + (nextSearch ? `?${nextSearch}` : '') + nextHash;
      window.history.replaceState(
        buildNavigationHistoryState('dashboard', 'home', 'hub'),
        '',
        cleanUrl
      );

      // Auto-fetch real DEM elevation in the background so shared links get true elevation curves
      const hydrateSharedDem = async () => {
        try {
          const { fetchDemElevationProfile } = await import('./services/elevationService');
          if (finalTrip.stages && finalTrip.stages.length > 0) {
            const demResults = await Promise.all(
              finalTrip.stages.map((st) =>
                st.route.coordinates && st.route.coordinates.length >= 2
                  ? fetchDemElevationProfile(st.route.coordinates, st.route.distanceKm)
                  : Promise.resolve(null)
              )
            );
            if (cancelled || !demResults.some(Boolean)) return;
            setTrips((prev) =>
              prev.map((t) => {
                if (t.id !== finalTrip.id || !t.stages) return t;
                const nextStages = t.stages.map((st, idx) => {
                  const dem = demResults[idx];
                  if (!dem) return st;
                  return {
                    ...st,
                    route: {
                      ...st.route,
                      elevationProfile: dem.elevationProfile,
                      elevationGainM: dem.elevationGainM,
                      elevationLossM: dem.elevationLossM,
                    },
                  };
                });
                const activeIdx = Math.min(
                  nextStages.length - 1,
                  Math.max(0, t.activeStageIndex ?? 0)
                );
                return {
                  ...t,
                  stages: nextStages,
                  route: {
                    ...t.route,
                    elevationProfile: nextStages[activeIdx]?.route.elevationProfile ?? t.route.elevationProfile,
                    elevationGainM: nextStages[activeIdx]?.route.elevationGainM ?? t.route.elevationGainM,
                    elevationLossM: nextStages[activeIdx]?.route.elevationLossM ?? t.route.elevationLossM,
                  },
                };
              })
            );
          } else if (finalTrip.route.coordinates && finalTrip.route.coordinates.length >= 2) {
            const dem = await fetchDemElevationProfile(
              finalTrip.route.coordinates,
              finalTrip.route.distanceKm
            );
            if (cancelled || !dem) return;
            setTrips((prev) =>
              prev.map((t) =>
                t.id === finalTrip.id
                  ? {
                      ...t,
                      route: {
                        ...t.route,
                        elevationProfile: dem.elevationProfile,
                        elevationGainM: dem.elevationGainM,
                        elevationLossM: dem.elevationLossM,
                      },
                    }
                  : t
              )
            );
          }
        } catch {
          // Non-fatal: keep synthetic elevation fallback if DEM API is unreachable
        }
      };
      void hydrateSharedDem();
    };

    void loadSharedPlan();

    return () => {
      cancelled = true;
    };
  }, []);

  // Trip being edited in configurator
  const [configuratorTrip, setConfiguratorTrip] = useState<TripProfile | null>(null);
  const [configuratorReturnView, setConfiguratorReturnView] = useState<'home' | 'dashboard'>('dashboard');
  const [isNewTrip, setIsNewTrip] = useState<boolean>(false);

  // Active trip object (null if 0 trips created yet)
  const activeTrip = trips.find((tripItem) => tripItem.id === activeTripId) || trips[0] || null;

  const latestTripsRef = React.useRef(trips);
  latestTripsRef.current = trips;
  const tripSaveTimeoutRef = React.useRef<ReturnType<typeof setTimeout> | null>(null);
  const isInitialTripsMountRef = React.useRef(true);

  // Persist to localStorage whenever trips change (debounced 500ms to avoid blocking slider drags/checklist ticks)
  useEffect(() => {
    if (isInitialTripsMountRef.current) {
      isInitialTripsMountRef.current = false;
      return;
    }
    if (tripSaveTimeoutRef.current) {
      clearTimeout(tripSaveTimeoutRef.current);
    }
    tripSaveTimeoutRef.current = setTimeout(() => {
      tripSaveTimeoutRef.current = null;
      saveTrips(trips);
    }, 500);
    return () => {
      if (tripSaveTimeoutRef.current) {
        clearTimeout(tripSaveTimeoutRef.current);
      }
    };
  }, [trips]);

  useEffect(() => {
    const flushPendingTripSave = () => {
      if (tripSaveTimeoutRef.current) {
        clearTimeout(tripSaveTimeoutRef.current);
        tripSaveTimeoutRef.current = null;
        saveTrips(latestTripsRef.current);
      }
    };
    window.addEventListener('beforeunload', flushPendingTripSave);
    return () => {
      window.removeEventListener('beforeunload', flushPendingTripSave);
      flushPendingTripSave();
    };
  }, []);

  // Handle Strava & Head-Unit OAuth redirect return query params lazily
  useEffect(() => {
    if (typeof window === 'undefined') return;
    const search = window.location.search || '';
    if (search.includes('strava')) {
      void import('./services/stravaIntegration').then((m) => m.consumeStravaOAuthRedirectParams());
    }
    if (
      search.includes('headunit') ||
      search.includes('wahoo') ||
      search.includes('hammerhead') ||
      search.includes('garmin')
    ) {
      void import('./services/headUnitIntegration').then((m) =>
        m.consumeHeadUnitOAuthRedirectParams()
      );
    }
  }, []);

  // PWA Share Target handler (?shared_file=1, ?shared_url=..., ?shared_text=...)
  useEffect(() => {
    if (typeof window === 'undefined') return;
    const params = new URLSearchParams(window.location.search);
    const hasSharedFile = params.get('shared_file') === '1';
    const sharedUrl = params.get('shared_url') || '';
    const sharedText = params.get('shared_text') || '';
    if (!hasSharedFile && !sharedUrl && !sharedText) return;

    // Clean URL immediately so reloads don't re-import
    window.history.replaceState({}, '', window.location.pathname + window.location.hash);

    (async () => {
      try {
        let parsedResult: Awaited<
          ReturnType<(typeof import('./utils/routeFileParser'))['parseRouteFile']>
        > | null = null;
        let fileName = 'shared-route.gpx';

        if (hasSharedFile && 'caches' in window) {
          const cache = await caches.open('cadence-share-v1');
          const cached = await cache.match('/__cadence_shared_route_file__');
          if (cached) {
            const rawName = cached.headers.get('X-Share-Filename');
            fileName = rawName ? decodeURIComponent(rawName) : fileName;
            const blob = await cached.blob();
            const file = new File([blob], fileName, { type: blob.type || 'application/octet-stream' });
            await cache.delete('/__cadence_shared_route_file__');
            const { parseRouteFile } = await import('./utils/routeFileParser');
            parsedResult = await parseRouteFile(file);
          }
        } else if (sharedUrl || sharedText) {
          const { importRouteFromUrl } = await import('./utils/routeUrlImporter');
          const outcome = await importRouteFromUrl(sharedUrl || sharedText);
          if (outcome.ok && outcome.parsed) {
            parsedResult = outcome.parsed;
            fileName = outcome.fileName || 'shared-route.gpx';
          }
        }

        if (parsedResult && parsedResult.distanceKm > 0) {
          const newId = `trip-${Date.now()}`;
          const base = buildDefaultNewTripTemplate(lang);
          const avgGradePct = Number(
            ((parsedResult.elevationGainM / (parsedResult.distanceKm * 1000)) * 100).toFixed(2)
          );
          const importedTrip: TripProfile = {
            ...base,
            id: newId,
            name: parsedResult.trackName || `${parsedResult.originLabel} → ${parsedResult.destLabel}`,
            updatedAt: new Date().toISOString(),
            physics: {
              ...base.physics,
              gradientPercent: Math.min(8, Math.max(0, avgGradePct * 0.35)),
            },
            route: {
              ...base.route,
              routeMode: 'gpx',
              gpxFileName: fileName,
              origin: parsedResult.originLabel,
              destination: parsedResult.destLabel,
              distanceKm: parsedResult.distanceKm,
              elevationGainM: parsedResult.elevationGainM,
              elevationLossM: parsedResult.elevationLossM,
              coordinates: parsedResult.coordinates,
              elevationProfile: parsedResult.elevationProfile,
              terrainSummary: parsedResult.terrainSummary,
            },
          };
          setTrips((prev) => [importedTrip, ...prev]);
          setActiveTripId(newId);
          saveActiveTripId(newId);
          if (parsedResult.distanceKm >= 180 && parsedResult.coordinates.length >= 2) {
            setAutoOpenSlicer(true);
          }
          navigateAppView('dashboard', { replace: true });
          markOnboardingSeen();
          setIsOnboardingOpen(false);
        }
      } catch (err) {
        console.error('Failed to process shared route:', err);
      }
    })();
  }, []);

  // Core serialized bidirectional cloud sync (per-row LWW + explicit tombstones)
  const runCloudSync = React.useCallback(
    async (
      targetUserId: string,
      reason: 'login' | 'auto' | 'focus' | 'manual'
    ): Promise<void> => {
      if (!targetUserId) return;

      if (syncInFlightRef.current) {
        if (reason !== 'focus') {
          pendingResyncRef.current = true;
        }
        await syncInFlightRef.current;
        return;
      }

      const execute = async () => {
        if (latestUserIdRef.current !== targetUserId) return;

        setSyncStatus(reason === 'login' || reason === 'focus' ? 'loading' : 'saving');

        try {
          // Never carry pending tombstones across distinct user accounts
          if (syncMetaRef.current.userId && syncMetaRef.current.userId !== targetUserId) {
            persistSyncMeta(createEmptySyncMeta(targetUserId));
          }

          const snapshotTrips = latestTripsRef.current;
          const snapshotSpecs = latestRiderSpecsRef.current;
          const snapshotActiveId = latestActiveTripIdRef.current;
          const snapshotUserProf = loadUserProfile();
          const snapshotMeta: LocalSyncMeta = {
            userId: targetUserId,
            profileUpdatedAt: syncMetaRef.current.profileUpdatedAt,
            bikeUpdatedAt: { ...syncMetaRef.current.bikeUpdatedAt },
            tombstones: {
              trips: { ...syncMetaRef.current.tombstones.trips },
              bikes: { ...syncMetaRef.current.tombstones.bikes },
            },
          };

          const snapshotTripUpdatedAt = new Map<string, string>(
            snapshotTrips.map((t) => [t.id, t.updatedAt || ''])
          );
          const snapshotTripIds = new Set(snapshotTrips.map((t) => t.id));

          const { syncCloudUserState } = await import('./services/cloudSync');
          const { data, error } = await syncCloudUserState(targetUserId, {
            trips: snapshotTrips,
            riderSpecs: snapshotSpecs,
            activeTripId: snapshotActiveId,
            userProfile: snapshotUserProf || undefined,
            profileUpdatedAt: snapshotMeta.profileUpdatedAt,
            bikeUpdatedAt: snapshotMeta.bikeUpdatedAt,
            tombstones: snapshotMeta.tombstones,
            hasSavedLocalSpecs: hasSavedRiderBikeSpecs(),
            hasLocalProfileChanges: Boolean(snapshotMeta.profileUpdatedAt),
          });

          if (latestUserIdRef.current !== targetUserId) return;

          if (error || !data) {
            console.error('Error syncing with Supabase cloud:', error);
            setSyncStatus('error');
            return;
          }

          // Prune ONLY tombstones whose timestamp matches what we just reconciled
          // (preserves any deletion the user made while this network request was in flight)
          const liveMeta = syncMetaRef.current;
          const nextTripTombstones = { ...liveMeta.tombstones.trips };
          for (const resolvedId of data.resolvedTripTombstones) {
            if (nextTripTombstones[resolvedId] === snapshotMeta.tombstones.trips[resolvedId]) {
              delete nextTripTombstones[resolvedId];
            }
          }
          const nextBikeTombstones = { ...liveMeta.tombstones.bikes };
          for (const resolvedId of data.resolvedBikeTombstones) {
            if (nextBikeTombstones[resolvedId] === snapshotMeta.tombstones.bikes[resolvedId]) {
              delete nextBikeTombstones[resolvedId];
            }
          }

          const hasInFlightProfileEdit =
            liveMeta.profileUpdatedAt !== snapshotMeta.profileUpdatedAt;
          const nextProfileUpdatedAt = hasInFlightProfileEdit
            ? liveMeta.profileUpdatedAt
            : data.profileUpdatedAt;

          const nextBikeUpdatedAt = { ...data.bikeUpdatedAt };
          for (const [bikeId, ts] of Object.entries(liveMeta.bikeUpdatedAt)) {
            if (ts !== snapshotMeta.bikeUpdatedAt[bikeId]) {
              nextBikeUpdatedAt[bikeId] = ts;
            }
          }

          persistSyncMeta({
            userId: targetUserId,
            profileUpdatedAt: nextProfileUpdatedAt,
            bikeUpdatedAt: nextBikeUpdatedAt,
            tombstones: {
              trips: nextTripTombstones,
              bikes: nextBikeTombstones,
            },
          });

          // Preserve any local trip edits/creations/deletions made while sync was in flight
          const liveTrips = latestTripsRef.current;
          const inFlightEditedById = new Map<string, TripProfile>();
          const inFlightNewTrips: TripProfile[] = [];
          for (const liveTrip of liveTrips) {
            if (!snapshotTripIds.has(liveTrip.id)) {
              inFlightNewTrips.push(liveTrip);
            } else if ((liveTrip.updatedAt || '') !== (snapshotTripUpdatedAt.get(liveTrip.id) || '')) {
              inFlightEditedById.set(liveTrip.id, liveTrip);
            }
          }

          let finalTrips = data.app_data.trips
            .filter((t) => !(t.id in nextTripTombstones))
            .map((t) => inFlightEditedById.get(t.id) ?? t);

          for (const newTrip of inFlightNewTrips) {
            if (!finalTrips.some((t) => t.id === newTrip.id) && !(newTrip.id in nextTripTombstones)) {
              finalTrips = [newTrip, ...finalTrips];
            }
          }

          const hasInFlightMutations =
            inFlightEditedById.size > 0 ||
            inFlightNewTrips.length > 0 ||
            hasInFlightProfileEdit ||
            Object.keys(nextTripTombstones).length > 0 ||
            Object.keys(nextBikeTombstones).length > 0;

          const finalSpecs = hasInFlightProfileEdit
            ? latestRiderSpecsRef.current
            : normalizeRiderBikeSpecs(data.app_data.riderSpecs, { skipLegacyGarageSeed: true });

          const currentActiveId = latestActiveTripIdRef.current;
          const resolvedActiveId =
            currentActiveId && finalTrips.some((t) => t.id === currentActiveId)
              ? currentActiveId
              : data.app_data.activeTripId && finalTrips.some((t) => t.id === data.app_data.activeTripId)
                ? data.app_data.activeTripId
                : finalTrips[0]?.id ?? '';

          isCloudApplyingRef.current = true;
          setTrips(finalTrips);
          saveTrips(finalTrips);

          if (!hasInFlightProfileEdit) {
            setRiderSpecs(finalSpecs);
            saveRiderBikeSpecs(finalSpecs);
            if (data.app_data.userProfile && data.app_data.userProfile.name) {
              saveUserProfile(data.app_data.userProfile);
            }
          }

          if (resolvedActiveId !== currentActiveId) {
            setActiveTripId(resolvedActiveId);
            saveActiveTripId(resolvedActiveId);
          }

          lastSyncedPayloadHashRef.current = JSON.stringify({
            trips: finalTrips,
            riderSpecs: finalSpecs,
          });
          hasHydratedCloudForUserRef.current = targetUserId;
          lastCloudSyncAtMsRef.current = Date.now();
          setSyncStatus('synced');
          setLastSyncedAt(data.updated_at ? new Date(data.updated_at) : new Date());

          if (hasInFlightMutations) {
            pendingResyncRef.current = true;
          }
        } catch (err) {
          console.error('Exception during Supabase cloud sync:', err);
          if (latestUserIdRef.current === targetUserId) {
            setSyncStatus('error');
          }
        }
      };

      const task = execute();
      syncInFlightRef.current = task;
      try {
        await task;
      } finally {
        if (syncInFlightRef.current === task) {
          syncInFlightRef.current = null;
        }
      }

      if (pendingResyncRef.current && latestUserIdRef.current === targetUserId) {
        pendingResyncRef.current = false;
        await runCloudSync(targetUserId, 'auto');
      }
    },
    [persistSyncMeta, setSyncStatus, setLastSyncedAt]
  );

  // Cloud sync on user login / initial session, and clean reset on sign-out
  useEffect(() => {
    const currentUserId = user?.id ?? null;
    if (!currentUserId) {
      if (saveTimeoutRef.current) {
        clearTimeout(saveTimeoutRef.current);
        saveTimeoutRef.current = null;
      }
      hasHydratedCloudForUserRef.current = null;
      lastSyncedPayloadHashRef.current = '';
      pendingResyncRef.current = false;
      if (syncMetaRef.current.userId) {
        persistSyncMeta(createEmptySyncMeta(null));
      }
      setSyncStatus('idle');
      return;
    }

    void runCloudSync(currentUserId, 'login');
  }, [user?.id, runCloudSync, persistSyncMeta, setSyncStatus]);

  // Auto-sync local edits to Supabase ONLY AFTER initial cloud sync has completed for this user
  useEffect(() => {
    const currentUserId = user?.id ?? null;
    if (!currentUserId) return;
    if (hasHydratedCloudForUserRef.current !== currentUserId) return;

    if (isCloudApplyingRef.current) {
      isCloudApplyingRef.current = false;
      return;
    }

    const currentHash = JSON.stringify({ trips, riderSpecs });
    const hasPendingTombstones =
      Object.keys(syncMetaRef.current.tombstones.trips).length > 0 ||
      Object.keys(syncMetaRef.current.tombstones.bikes).length > 0;

    if (currentHash === lastSyncedPayloadHashRef.current && !hasPendingTombstones) {
      return;
    }

    setSyncStatus('saving');

    if (saveTimeoutRef.current) {
      clearTimeout(saveTimeoutRef.current);
    }

    saveTimeoutRef.current = setTimeout(() => {
      saveTimeoutRef.current = null;
      void runCloudSync(currentUserId, 'auto');
    }, 1000);

    return () => {
      if (saveTimeoutRef.current) {
        clearTimeout(saveTimeoutRef.current);
        saveTimeoutRef.current = null;
      }
    };
  }, [trips, riderSpecs, user?.id, runCloudSync, setSyncStatus]);

  // Pull remote changes whenever the user returns to this browser tab or comes back online
  useEffect(() => {
    const currentUserId = user?.id ?? null;
    if (!currentUserId || typeof window === 'undefined') return;

    const triggerPullIfStale = (force = false) => {
      if (latestUserIdRef.current !== currentUserId) return;
      if (hasHydratedCloudForUserRef.current !== currentUserId) return;
      if (!force && Date.now() - lastCloudSyncAtMsRef.current < 5000) return;
      void runCloudSync(currentUserId, 'focus');
    };

    const handleVisibilityChange = () => {
      if (document.visibilityState === 'visible') {
        triggerPullIfStale(false);
      }
    };
    const handleFocus = () => triggerPullIfStale(false);
    const handleOnline = () => triggerPullIfStale(true);

    document.addEventListener('visibilitychange', handleVisibilityChange);
    window.addEventListener('focus', handleFocus);
    window.addEventListener('online', handleOnline);

    return () => {
      document.removeEventListener('visibilitychange', handleVisibilityChange);
      window.removeEventListener('focus', handleFocus);
      window.removeEventListener('online', handleOnline);
    };
  }, [user?.id, runCloudSync]);

  // Register manual force-sync trigger (full bidirectional reconcile, never a blind overwrite)
  useEffect(() => {
    registerForceSync(async () => {
      const currentUserId = latestUserIdRef.current;
      if (!currentUserId) return;
      if (saveTimeoutRef.current) {
        clearTimeout(saveTimeoutRef.current);
        saveTimeoutRef.current = null;
      }
      await runCloudSync(currentUserId, 'manual');
    });
  }, [registerForceSync, runCloudSync]);

  // Ensure scroll position resets to top on view changes
  useEffect(() => {
    window.scrollTo({ top: 0, left: 0, behavior: 'instant' });
  }, [currentView]);

  // Persist active id
  const handleSelectTrip = (id: string) => {
    setActiveTripId(id);
    saveActiveTripId(id);
    setTrips((currentTrips) => {
      const found = currentTrips.find((tripItem) => tripItem.id === id);
      if (found) {
        setConfiguratorTrip(found);
        setIsNewTrip(false);
      }
      return currentTrips;
    });
  };

  const handleLaunchDashboard = (id: string) => {
    if (currentView === 'home' && homeMobileView === 'trips' && typeof window !== 'undefined') {
      tripsScrollYRef.current = window.scrollY;
    }
    handleSelectTrip(id);
    navigateAppView('dashboard');
  };

  const handleCreateNewTrip = () => {
    const newId = `trip-${Date.now()}`;
    const activeBike = getActiveBike(riderSpecs);
    const baseTemplate = buildDefaultNewTripTemplate(lang);
    const newProfile: TripProfile = {
      ...baseTemplate,
      id: newId,
      name: '',
      tag: lang === 'fr' ? 'Vélotaf' : 'Commute',
      description: t('newTripDefaultDesc'),
      office: {
        ...baseTemplate.office,
        notes: '',
      },
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
      checklist: generateTripChecklist(lang === 'fr' ? 'Vélotaf' : 'Commute', baseTemplate.route.distanceKm, baseTemplate.weather, {
        lang,
        customChips: baseTemplate.customChips,
        isTubeless: activeBike.isTubeless,
        carbTargetGPerHr: riderSpecs.carbTargetGPerHr,
        nutritionPreference: riderSpecs.nutritionPreference,
      }),
      physics: {
        ...baseTemplate.physics,
        riderWeightKg: riderSpecs.riderWeightKg,
        bikeWeightKg: activeBike.weightKg,
        crr: activeBike.crr,
        cda: activeBike.cda,
      },
    };
    setConfiguratorTrip(newProfile);
    setConfiguratorReturnView(currentView === 'home' ? 'home' : 'dashboard');
    setIsNewTrip(true);
    navigateAppView('configurator');
  };

  const handleEditTrip = (trip: TripProfile) => {
    setConfiguratorTrip(trip);
    setConfiguratorReturnView(currentView === 'home' ? 'home' : 'dashboard');
    setIsNewTrip(false);
    navigateAppView('configurator');
  };

  const handleDuplicateTrip = (trip: TripProfile) => {
    const nowIso = new Date().toISOString();
    const duplicated: TripProfile = {
      ...trip,
      id: `trip-${Date.now()}`,
      name: `${trip.name} ${t('copySuffix')}`,
      tag: t('duplicateTag'),
      createdAt: nowIso,
      updatedAt: nowIso,
      checklist: (trip.checklist || []).map((c) => ({ ...c })),
    };
    clearTripTombstone(duplicated.id);
    const updated = [duplicated, ...trips];
    setTrips(updated);
    handleSelectTrip(duplicated.id);
  };

  const handleDeleteTrip = (id: string, skipConfirm = false) => {
    if (trips.length <= 1) {
      setConfirmDialog({ kind: 'minOneAlert' });
      return;
    }
    const target = trips.find((tripItem) => tripItem.id === id);
    const label = target?.name || id;
    if (skipConfirm !== true) {
      setConfirmDialog({ kind: 'deleteTrip', tripId: id, tripName: label });
      return;
    }
    markTripTombstone(id);
    const filtered = trips.filter((tripItem) => tripItem.id !== id);
    setTrips(filtered);
    if (activeTripId === id) {
      handleSelectTrip(filtered[0].id);
    }
  };

  const handleUpdateActiveTrip = (updated: TripProfile) => {
    const stamped: TripProfile = {
      ...updated,
      updatedAt: new Date().toISOString(),
    };
    clearTripTombstone(stamped.id);
    setTrips((prev) => prev.map((tripItem) => (tripItem.id === stamped.id ? stamped : tripItem)));
  };

  const handleToggleHeadwind = () => {
    if (!activeTrip) return;
    const newHeadwind = !activeTrip.weather.isHeadwindActive;
    const updated: TripProfile = {
      ...activeTrip,
      weather: {
        ...activeTrip.weather,
        effectiveHeadwindKmH: undefined,
        isHeadwindActive: newHeadwind,
        windDirection: newHeadwind ? 'headwind' : 'calm',
        baseWindSpeedKmH: newHeadwind ? 8 : 2,
      },
    };
    handleUpdateActiveTrip(updated);
  };

  const handleUpdateWeather = (newWeather: WeatherCondition) => {
    if (!activeTrip) return;
    const updated: TripProfile = {
      ...activeTrip,
      weather: newWeather,
    };
    handleUpdateActiveTrip(updated);
  };

  const handleSaveConfiguratorTrip = (tripToSave: TripProfile) => {
    const stamped: TripProfile = {
      ...tripToSave,
      updatedAt: new Date().toISOString(),
    };
    clearTripTombstone(stamped.id);
    setTrips((prev) => {
      const exists = prev.some((tripItem) => tripItem.id === stamped.id);
      if (!exists) {
        trackCadenceEvent('trip_created', { source: 'configurator', tag: stamped.tag });
      }
      const updated = exists
        ? prev.map((tripItem) => (tripItem.id === stamped.id ? stamped : tripItem))
        : [stamped, ...prev];
      saveTrips(updated);
      return updated;
    });
    setActiveTripId(stamped.id);
    saveActiveTripId(stamped.id);
    setConfiguratorTrip(stamped);
    setIsNewTrip(false);
  };

  const handleLaunchFromConfigurator = (tripToLaunch?: TripProfile) => {
    const target = tripToLaunch || configuratorTrip || activeTrip;
    if (target) {
      handleSaveConfiguratorTrip(target);
    }
    navigateAppView('dashboard');
  };

  const applySpecsToActiveTrip = (nextSpecs: RiderBikeSpecs) => {
    // Guard: first-run users may save specs before any trip exists
    if (!activeTrip) return;
    const selectedBike = getActiveBike(nextSpecs);
    const effective = getEffectiveRiderSpecs(nextSpecs);
    const freshChecklist = generateTripChecklist(
      activeTrip.tag,
      activeTrip.route?.distanceKm,
      activeTrip.weather,
      {
        lang,
        includeExtraRavito: (activeTrip.customChips || []).includes('real-food'),
        customChips: activeTrip.customChips || [],
        totalDays: activeTrip.stages?.length || 1,
        isTubeless: Boolean(selectedBike.isTubeless),
        carbTargetGPerHr: effective.carbTargetGPerHr ?? 60,
        nutritionPreference: nextSpecs.nutritionPreference ?? 'mixed',
        bidonSizeMl: nextSpecs.bidonSizeMl,
        frameBottleSlots: nextSpecs.frameBottleSlots,
      }
    );
    const checkedMap = new Map((activeTrip.checklist || []).map((item) => [item.id, item.checked]));
    const syncedChecklist = freshChecklist.map((item) => ({
      ...item,
      checked: checkedMap.has(item.id) ? Boolean(checkedMap.get(item.id)) : item.checked,
    }));

    const updatedActive: TripProfile = {
      ...activeTrip,
      updatedAt: new Date().toISOString(),
      checklist: syncedChecklist,
      physics: {
        ...activeTrip.physics,
        riderWeightKg: effective.riderWeightKg,
        bikeWeightKg: selectedBike.weightKg,
        cda: selectedBike.cda,
        crr: selectedBike.crr,
      },
    };
    setTrips((prev) =>
      prev.map((tripItem) => (tripItem.id === updatedActive.id ? updatedActive : tripItem))
    );
    if (configuratorTrip && configuratorTrip.id === updatedActive.id) {
      setConfiguratorTrip(updatedActive);
    }
  };

  const handleSaveRiderSpecs = (updated: RiderBikeSpecs) => {
    markProfileAndBikeChanges(latestRiderSpecsRef.current, updated);
    saveRiderBikeSpecs(updated);
    setRiderSpecs(updated);
    applySpecsToActiveTrip(updated);
  };

  const handleQuickSelectBike = (bikeId: string) => {
    const nextSpecs: RiderBikeSpecs = {
      ...riderSpecs,
      activeBikeId: bikeId,
    };
    markProfileAndBikeChanges(latestRiderSpecsRef.current, nextSpecs);
    saveRiderBikeSpecs(nextSpecs);
    setRiderSpecs(nextSpecs);
    applySpecsToActiveTrip(nextSpecs);
  };

  const handleCloseOnboarding = () => {
    markOnboardingSeen();
    setIsOnboardingOpen(false);
  };

  const handleQuickCreateTrip = (
    quickTrip: TripProfile,
    targetView: 'dashboard' | 'configurator',
    options?: { autoOpenSlicer?: boolean }
  ) => {
    markOnboardingSeen();
    const stampedQuick: TripProfile = {
      ...quickTrip,
      updatedAt: new Date().toISOString(),
    };
    clearTripTombstone(stampedQuick.id);
    trackCadenceEvent('trip_created', { source: 'quick_builder', tag: stampedQuick.tag });
    setTrips((prev) => {
      const updated = [stampedQuick, ...prev.filter((t) => t.id !== stampedQuick.id)];
      saveTrips(updated);
      return updated;
    });
    setActiveTripId(stampedQuick.id);
    saveActiveTripId(stampedQuick.id);
    setConfiguratorTrip(stampedQuick);
    setIsNewTrip(false);
    if (options?.autoOpenSlicer) {
      setAutoOpenSlicer(true);
    }
    if (targetView === 'configurator') {
      setConfiguratorReturnView('home');
    }
    navigateAppView(targetView);
  };

  const handleLaunchFromOnboarding = (calibratedTrip: TripProfile) => {
    markOnboardingSeen();

    const onboardingSpecsHint = (calibratedTrip as any).__onboardingSpecs as
      | {
          purpose?: 'commute' | 'sport' | 'bikepacking' | 'leisure';
          isTubeless?: boolean;
          tireWidthMm?: number;
          bikeCategory?: BikeCategory;
          riderLevel?: 'occasional' | 'regular' | 'pro';
          carbTargetGPerHr?: number;
          nutritionPreference?: 'real-food' | 'mixed' | 'sports-fuel';
          ftpWatts?: number;
          cockpitViewMode?: 'essential' | 'pro';
          telemetryMode?: 'quantitative' | 'fuel-first' | 'intuitive';
          pacingInputMode?: 'feel' | 'power';
        }
      | undefined;
    if ((calibratedTrip as any).__onboardingSpecs) {
      delete (calibratedTrip as any).__onboardingSpecs;
    }

    if (calibratedTrip.id.startsWith('trip-calibrated-') || onboardingSpecsHint) {
      const hadSavedSpecs = hasSavedRiderBikeSpecs();
      const isDataDrivenSport = onboardingSpecsHint?.purpose === 'sport';
      const defaultTelemetryFallback = isDataDrivenSport ? 'quantitative' : 'fuel-first';
      const defaultCockpitFallback = isDataDrivenSport ? 'pro' : 'essential';
      const matchedBike =
        riderSpecs.bikes.find((b) => Math.abs(b.cda - calibratedTrip.physics.cda) <= 0.03) ||
        getActiveBike(riderSpecs);
      const nextLevel = !hadSavedSpecs
        ? onboardingSpecsHint?.riderLevel ?? riderSpecs.riderLevel
        : riderSpecs.riderLevel;
      const syncedSpecs: RiderBikeSpecs = {
        ...riderSpecs,
        riderWeightKg: calibratedTrip.physics.riderWeightKg || riderSpecs.riderWeightKg,
        ftpWatts: onboardingSpecsHint?.ftpWatts ?? riderSpecs.ftpWatts,
        riderLevel: nextLevel,
        cockpitViewMode:
          onboardingSpecsHint?.cockpitViewMode ??
          (!hadSavedSpecs ? defaultCockpitFallback : riderSpecs.cockpitViewMode ?? defaultCockpitFallback),
        telemetryMode:
          onboardingSpecsHint?.telemetryMode ??
          (!hadSavedSpecs ? defaultTelemetryFallback : riderSpecs.telemetryMode ?? defaultTelemetryFallback),
        pacingInputMode:
          onboardingSpecsHint?.pacingInputMode ??
          (!hadSavedSpecs ? 'feel' : riderSpecs.pacingInputMode ?? 'feel'),
        carbTargetGPerHr: !hadSavedSpecs
          ? onboardingSpecsHint?.carbTargetGPerHr ?? riderSpecs.carbTargetGPerHr
          : riderSpecs.carbTargetGPerHr,
        nutritionPreference: !hadSavedSpecs
          ? onboardingSpecsHint?.nutritionPreference ?? riderSpecs.nutritionPreference
          : riderSpecs.nutritionPreference,
        activeBikeId: matchedBike.id,
        bikes: riderSpecs.bikes.map((b) =>
          b.id === matchedBike.id
            ? {
                ...b,
                weightKg: calibratedTrip.physics.bikeWeightKg,
                cda: calibratedTrip.physics.cda,
                crr: calibratedTrip.physics.crr,
                isTubeless:
                  typeof onboardingSpecsHint?.isTubeless === 'boolean'
                    ? onboardingSpecsHint.isTubeless
                    : b.isTubeless,
                tireWidthMm:
                  typeof onboardingSpecsHint?.tireWidthMm === 'number'
                    ? onboardingSpecsHint.tireWidthMm
                    : b.tireWidthMm,
                bikeCategory: onboardingSpecsHint?.bikeCategory ?? b.bikeCategory,
              }
            : b
        ),
      };
      markProfileAndBikeChanges(latestRiderSpecsRef.current, syncedSpecs);
      saveRiderBikeSpecs(syncedSpecs);
      setRiderSpecs(syncedSpecs);
    }

    const stampedCalibrated: TripProfile = {
      ...calibratedTrip,
      updatedAt: new Date().toISOString(),
    };
    clearTripTombstone(stampedCalibrated.id);
    setTrips((prev) => {
      const exists = prev.some((t) => t.id === stampedCalibrated.id);
      const updated = exists
        ? prev.map((t) => (t.id === stampedCalibrated.id ? stampedCalibrated : t))
        : [stampedCalibrated, ...prev];
      saveTrips(updated);
      return updated;
    });
    setActiveTripId(stampedCalibrated.id);
    saveActiveTripId(stampedCalibrated.id);
    setConfiguratorTrip(stampedCalibrated);
    setIsNewTrip(false);
    setIsOnboardingOpen(false);
    navigateAppView('dashboard');
    window.scrollTo({ top: 0, left: 0, behavior: 'instant' });
  };

  const handleResetDefaults = (skipConfirm = false) => {
    if (skipConfirm !== true) {
      setConfirmDialog({ kind: 'resetDefaults' });
    } else {
      const nowIso = new Date().toISOString();
      for (const existing of trips) {
        markTripTombstone(existing.id);
      }
      const freshPresets = generateRandomPresetTrips(
        3,
        trips.map((tripItem) => tripItem.id),
        lang
      ).map((preset) => ({ ...preset, updatedAt: nowIso }));
      for (const preset of freshPresets) {
        clearTripTombstone(preset.id);
      }
      setTrips(freshPresets);
      setActiveTripId(freshPresets[0].id);
      saveActiveTripId(freshPresets[0].id);
      setConfiguratorTrip(freshPresets[0]);
      setIsNewTrip(false);
      saveTrips(freshPresets);
    }
  };

  const handleLoadDemoTrips = () => {
    const nowIso = new Date().toISOString();
    const sampleTrips = generateRandomPresetTrips(3, [], lang).map((preset) => ({
      ...preset,
      updatedAt: nowIso,
    }));
    for (const preset of sampleTrips) {
      clearTripTombstone(preset.id);
    }
    setTrips(sampleTrips);
    setActiveTripId(sampleTrips[0].id);
    saveActiveTripId(sampleTrips[0].id);
    setConfiguratorTrip(sampleTrips[0]);
    setIsNewTrip(false);
    saveTrips(sampleTrips);
    navigateAppView('dashboard');
  };

  const handleOpenTripFromTool = (trip: TripProfile, sourceTool: FreeWebToolId) => {
    const stampedToolTrip: TripProfile = {
      ...trip,
      updatedAt: new Date().toISOString(),
    };
    clearTripTombstone(stampedToolTrip.id);
    setTrips((prev) => {
      const exists = prev.some((t) => t.id === stampedToolTrip.id);
      const updated = exists
        ? prev.map((t) => (t.id === stampedToolTrip.id ? stampedToolTrip : t))
        : [stampedToolTrip, ...prev];
      saveTrips(updated);
      return updated;
    });
    setActiveTripId(stampedToolTrip.id);
    saveActiveTripId(stampedToolTrip.id);
    setConfiguratorTrip(stampedToolTrip);
    setIsNewTrip(false);
    markOnboardingSeen();
    setIsOnboardingOpen(false);
    navigateAppView('dashboard');
    trackCadenceEvent('tool_opened_full_plan', { tool: sourceTool });
  };

  const handlePrint = () => {
    window.print();
  };

  const handleBackFromDashboard = () => {
    const returnToMobileTrips = homeMobileView === 'trips';
    navigateAppView('home', { homeMobileView: returnToMobileTrips ? 'trips' : 'home' });
    if (returnToMobileTrips && typeof window !== 'undefined') {
      window.requestAnimationFrame(() => {
        window.scrollTo({ top: tripsScrollYRef.current, behavior: 'instant' as ScrollBehavior });
      });
    }
  };

  const handleBackFromConfigurator = () => {
    setIsNewTrip(false);
    if (configuratorReturnView === 'home') {
      navigateAppView('home', { homeMobileView });
    } else {
      navigateAppView('dashboard');
    }
  };

  // Global keyboard shortcuts: ⌘K / Ctrl+K quick switcher + 1–4 primary views
  const shortcutHandlersRef = React.useRef({
    navigateView: (_v: AppView) => {},
    openToolsHub: () => {},
  });
  shortcutHandlersRef.current = {
    navigateView: (v: AppView) => {
      if (v === 'configurator') {
        if (!isNewTrip) setConfiguratorTrip(activeTrip);
        setConfiguratorReturnView(currentView === 'home' ? 'home' : 'dashboard');
      }
      navigateAppView(v, v === 'home' ? { homeMobileView: 'home' } : undefined);
    },
    openToolsHub: () => handleOpenTools('hub', 'shortcut'),
  };

  useEffect(() => {
    const handleGlobalKeyDown = (e: KeyboardEvent) => {
      // ⌘K or Ctrl+K toggles Quick Command Switcher from anywhere
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        setIsTopMenuOpen(false);
        setIsCommandPaletteOpen((prev) => !prev);
        return;
      }

      if (
        e.target instanceof HTMLInputElement ||
        e.target instanceof HTMLTextAreaElement ||
        e.target instanceof HTMLSelectElement ||
        (e.target as HTMLElement | null)?.isContentEditable
      ) {
        return;
      }

      if (
        e.metaKey ||
        e.ctrlKey ||
        e.altKey ||
        document.querySelector('[role="dialog"][aria-modal="true"]')
      ) {
        return;
      }

      if (e.key === '1') {
        shortcutHandlersRef.current.navigateView('home');
      } else if (e.key === '2') {
        shortcutHandlersRef.current.navigateView('dashboard');
      } else if (e.key === '3') {
        shortcutHandlersRef.current.navigateView('configurator');
      } else if (e.key === '4') {
        shortcutHandlersRef.current.openToolsHub();
      }
    };

    window.addEventListener('keydown', handleGlobalKeyDown);
    return () => window.removeEventListener('keydown', handleGlobalKeyDown);
  }, []);

  return (
    <div
      className={`min-h-screen print:min-h-0 print:h-auto w-full max-w-full overflow-x-clip ${
        isDark ? 'dark' : 'light'
      } bg-canvas text-ink flex flex-col font-sans selection:bg-volt selection:text-[#111111] transition-colors duration-200`}
    >
      {/* Unified Sticky Top Navigation Bar (Persistent across all views on desktop & mobile) */}
      <TopTelemetryBar
        activeTrip={activeTrip}
        allTrips={trips}
        currentView={currentView}
        homeMobileView={homeMobileView}
        toolsActiveTab={toolsInitialTab}
        configuratorReturnView={configuratorReturnView}
        dashboardBackTarget={homeMobileView}
        onOpenMobileWeather={homeMobileView === 'home' ? () => setIsMobileWeatherOpen(true) : undefined}
        onBackFromTrips={() => navigateAppView('home', { homeMobileView: 'home' })}
        onBackFromDashboard={handleBackFromDashboard}
        onBackFromConfigurator={handleBackFromConfigurator}
        onSelectTrip={handleSelectTrip}
        onCreateNewTrip={handleCreateNewTrip}
        onNavigate={(view) => {
          if (view === 'configurator') {
            if (!isNewTrip) {
              setConfiguratorTrip(activeTrip);
            }
            setConfiguratorReturnView(currentView === 'home' ? 'home' : 'dashboard');
          }
          navigateAppView(view, view === 'home' ? { homeMobileView: 'home' } : undefined);
        }}
        onOpenSpecs={() => setIsSpecsModalOpen(true)}
        onPrint={handlePrint}
        onShareReceipt={() => setIsShareModalOpen(true)}
        onOpenFeedback={() => setIsFeedbackModalOpen(true)}
        onOpenRideBrief={() => {
          navigateAppView('dashboard');
          setIsRideBriefOpen(true);
        }}
        onOpenTools={(tab) => handleOpenTools(tab || 'hub', 'top-bar')}
        onOpenCommandPalette={() => {
          setIsTopMenuOpen(false);
          setIsCommandPaletteOpen(true);
        }}
        riderSpecs={riderSpecs}
        isMenuOpen={isTopMenuOpen}
        onMenuOpenChange={setIsTopMenuOpen}
      />

      {/* Screen Views */}
      <main className="flex-1 min-w-0 w-full max-w-full pb-[calc(2rem+env(safe-area-inset-bottom,0px))] sm:pb-12 print:hidden no-print">
        {currentView === 'home' && (
          <Suspense fallback={<ViewLoadingFallback />}>
            <HomeScreen
            trips={trips}
            activeTrip={activeTrip}
            onSelectTrip={handleSelectTrip}
            onCreateNewTrip={handleCreateNewTrip}
            onEditTrip={handleEditTrip}
            onDuplicateTrip={handleDuplicateTrip}
            onDeleteTrip={handleDeleteTrip}
            onLaunchDashboard={handleLaunchDashboard}
            onUpdateWeather={handleUpdateWeather}
            onResetDefaults={handleResetDefaults}
            onOpenOnboarding={() => setIsOnboardingOpen(true)}
            onLoadDemoTrip={handleLoadDemoTrips}
            onOpenTools={(tab) => handleOpenTools(tab || 'hub', 'home-card')}
            onQuickCreateTrip={handleQuickCreateTrip}
            riderSpecs={riderSpecs}
            mobileView={homeMobileView}
            onMobileViewChange={handleHomeMobileViewChange}
            isMobileWeatherOpen={isMobileWeatherOpen}
            onMobileWeatherOpenChange={setIsMobileWeatherOpen}
          />
          </Suspense>
        )}

        {currentView === 'configurator' && (
          <Suspense fallback={<ViewLoadingFallback />}>
            <ConfiguratorScreen
              key={(configuratorTrip || activeTrip)?.id || 'new-trip'}
              initialTrip={configuratorTrip || activeTrip || buildDefaultNewTripTemplate(lang)}
              isNew={isNewTrip}
              onSave={handleSaveConfiguratorTrip}
              onAutoSync={handleSaveConfiguratorTrip}
              onCancel={handleBackFromConfigurator}
              onLaunch={(savedTrip) => handleLaunchFromConfigurator(savedTrip || configuratorTrip || activeTrip)}
            />
          </Suspense>
        )}

        {currentView === 'dashboard' && (
          !activeTrip || trips.length === 0 ? (
            <DashboardEmptyState
              onCreateFirstTrip={handleCreateNewTrip}
              onLoadDemoTrip={handleLoadDemoTrips}
            />
          ) : (
            <CockpitErrorBoundary
              key={activeTrip.id}
              onResetCockpit={() => {
                const freshPresets = generateRandomPresetTrips(3, [], lang);
                setTrips(freshPresets);
                setActiveTripId(freshPresets[0].id);
                saveActiveTripId(freshPresets[0].id);
                setConfiguratorTrip(freshPresets[0]);
                saveTrips(freshPresets);
              }}
            >
              <Suspense fallback={<ViewLoadingFallback />}>
                <BentoDashboard
                  trip={activeTrip}
                  onUpdateTrip={handleUpdateActiveTrip}
                  onToggleHeadwind={handleToggleHeadwind}
                  onPrint={handlePrint}
                  riderSpecs={riderSpecs}
                  onUpdateRiderSpecs={handleSaveRiderSpecs}
                  onSelectBike={handleQuickSelectBike}
                  onOpenSpecs={() => setIsSpecsModalOpen(true)}
                  onOpenConfigurator={() => handleEditTrip(activeTrip)}
                  onShareReceipt={() => setIsShareModalOpen(true)}
                  onOpenFeedback={() => setIsFeedbackModalOpen(true)}
                  isRideBriefOpen={isRideBriefOpen}
                  onOpenRideBrief={() => setIsRideBriefOpen(true)}
                  onCloseRideBrief={() => setIsRideBriefOpen(false)}
                  onOpenTools={(tab) => handleOpenTools(tab || 'hub', 'home-card')}
                  sharedPlanBanner={sharedPlanBanner}
                  onApplyPartnerPersonalization={(nextSpecs, luggageWeightKg) => {
                    markProfileAndBikeChanges(latestRiderSpecsRef.current, nextSpecs);
                    saveRiderBikeSpecs(nextSpecs);
                    setRiderSpecs(nextSpecs);
                    void import('./utils/planShare').then(({ applyPersonalLensToSharedTrip }) => {
                      const updatedTrip = applyPersonalLensToSharedTrip(activeTrip, nextSpecs, {
                        luggageWeightKg,
                        lang,
                      });
                      handleUpdateActiveTrip(updatedTrip);
                      setSharedPlanBanner((prev) =>
                        prev ? { ...prev, needsPersonalization: false } : prev
                      );
                    });
                  }}
                  onDismissSharedPlanBanner={() => setSharedPlanBanner(null)}
                  autoOpenSlicer={autoOpenSlicer}
                  onAutoOpenSlicerConsumed={() => setAutoOpenSlicer(false)}
                />
              </Suspense>
            </CockpitErrorBoundary>
          )
        )}

        {currentView === 'tools' && (
          <Suspense fallback={<ViewLoadingFallback />}>
            <FreeWebToolsView
              initialTab={toolsInitialTab}
              activeTrip={activeTrip}
              riderSpecs={riderSpecs}
              onSelectTool={handleSelectToolInView}
              onOpenTripInCadence={handleOpenTripFromTool}
              onBackToCockpit={() => navigateAppView('home', { homeMobileView: 'home' })}
            />
          </Suspense>
        )}
      </main>

      {/* ⌘K Quick Command & Trip Switcher Palette */}
      {isCommandPaletteOpen && (
        <Suspense fallback={null}>
          <QuickCommandModal
            isOpen={isCommandPaletteOpen}
            onClose={() => setIsCommandPaletteOpen(false)}
            currentView={currentView}
            trips={trips}
            activeTrip={activeTrip}
            riderSpecs={riderSpecs}
            onNavigateView={(view) => {
              if (view === 'configurator') {
                if (!isNewTrip) setConfiguratorTrip(activeTrip);
                setConfiguratorReturnView(currentView === 'home' ? 'home' : 'dashboard');
              }
              navigateAppView(view, view === 'home' ? { homeMobileView: 'home' } : undefined);
            }}
            onLaunchTrip={handleLaunchDashboard}
            onEditTrip={handleEditTrip}
            onCreateNewTrip={handleCreateNewTrip}
            onOpenTool={(toolId) => handleOpenTools(toolId, 'command-palette')}
            onOpenSpecs={() => setIsSpecsModalOpen(true)}
            onShareReceipt={() => setIsShareModalOpen(true)}
            onPrint={handlePrint}
          />
        </Suspense>
      )}

      {/* Printable A4 Flight Sheet Layout (Hidden on Screen, Active on Print) */}
      {isSpecsModalOpen && (
        <Suspense fallback={null}>
          <RiderBikeSpecsModal
            isOpen={isSpecsModalOpen}
            onClose={() => setIsSpecsModalOpen(false)}
            specs={riderSpecs}
            onSave={handleSaveRiderSpecs}
          />
        </Suspense>
      )}

      <ConfirmModal
        isOpen={confirmDialog !== null}
        onClose={() => setConfirmDialog(null)}
        isAlertOnly={confirmDialog?.kind === 'minOneAlert'}
        tone={confirmDialog?.kind === 'deleteTrip' || confirmDialog?.kind === 'resetDefaults' ? 'danger' : 'neutral'}
        title={
          confirmDialog?.kind === 'minOneAlert'
            ? lang === 'fr'
              ? 'Profil requis'
              : 'Keep at least one ride'
            : confirmDialog?.kind === 'deleteTrip'
            ? lang === 'fr'
              ? 'Supprimer ce trajet ?'
              : 'Remove this ride?'
            : lang === 'fr'
            ? 'Réinitialiser Cadence ?'
            : 'Reset to defaults?'
        }
        description={
          confirmDialog?.kind === 'minOneAlert'
            ? t('minOneProfileAlert')
            : confirmDialog?.kind === 'deleteTrip'
            ? t('deleteProfileConfirm', { name: confirmDialog.tripName })
            : confirmDialog?.kind === 'resetDefaults'
            ? t('resetDefaultsConfirm')
            : ''
        }
        confirmLabel={
          confirmDialog?.kind === 'deleteTrip'
            ? lang === 'fr'
              ? 'Supprimer'
              : 'Remove'
            : confirmDialog?.kind === 'resetDefaults'
            ? lang === 'fr'
              ? 'Réinitialiser'
              : 'Reset'
            : undefined
        }
        onConfirm={() => {
          if (confirmDialog?.kind === 'deleteTrip') {
            handleDeleteTrip(confirmDialog.tripId, true);
          } else if (confirmDialog?.kind === 'resetDefaults') {
            handleResetDefaults(true);
          }
        }}
      />

      {/* Standalone Interactive Onboarding & Calibration Wizard */}
      {isOnboardingOpen && (
        <Suspense fallback={null}>
          <OnboardingModal
            isOpen={isOnboardingOpen}
            onClose={handleCloseOnboarding}
            onLaunch={handleLaunchFromOnboarding}
          />
        </Suspense>
      )}

      {/* Supabase Authentication & Cloud Sync Modal */}
      {isAuthModalOpen && (
        <Suspense fallback={null}>
          <AuthModal />
        </Suspense>
      )}

      {/* Supabase Password Recovery Modal */}
      {isPasswordRecoveryOpen && (
        <Suspense fallback={null}>
          <ResetPasswordModal />
        </Suspense>
      )}

      {/* Cadence Feedback Modal */}
      {isFeedbackModalOpen && (
        <Suspense fallback={null}>
          <FeedbackModal
            isOpen={isFeedbackModalOpen}
            onClose={() => setIsFeedbackModalOpen(false)}
            tripName={activeTrip?.name}
          />
        </Suspense>
      )}

      {/* Sortie Telemetry Share Receipt Modal */}
      {isShareModalOpen && (
        <Suspense fallback={null}>
          <ShareTelemetryModal
            isOpen={isShareModalOpen}
            onClose={() => setIsShareModalOpen(false)}
            trip={activeTrip || undefined}
            riderSpecs={riderSpecs}
          />
        </Suspense>
      )}

      {activeTrip && currentView === 'dashboard' && (
        <div className="hidden print:block print-only">
          <Suspense fallback={null}>
            <PrintFlightSheet trip={activeTrip} riderSpecs={riderSpecs} />
          </Suspense>
        </div>
      )}
    </div>
  );
}

export function App() {
  const [lang, setLang] = useState<Language>(loadInitialLanguage);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY_LANG, lang);
    } catch (e) {
      console.error('Error saving language to localStorage', e);
    }
    document.documentElement.lang = lang;
  }, [lang]);

  return (
    <ThemeProvider>
      <LanguageProvider lang={lang} setLang={setLang}>
        <AuthProvider>
          <IconContext.Provider value={{ weight: 'duotone' }}>
            <AppContent />
            <Analytics />
          </IconContext.Provider>
        </AuthProvider>
      </LanguageProvider>
    </ThemeProvider>
  );
}

export default App;
