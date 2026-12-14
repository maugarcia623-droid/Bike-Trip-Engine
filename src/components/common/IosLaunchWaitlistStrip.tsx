import React, { useState } from 'react';
import { Button } from '@/components/arc/button/button';
import { CheckCircle2, LoaderCircle, Rocket, X } from '@/components/icons';
import { useTranslation } from '../../context/LanguageContext';
import { isSupabaseConfigured, supabase } from '../../services/supabase';
import { getStoredAttribution } from '../../utils/attribution';
import { trackCadenceEvent } from '../../utils/analytics';
import {
  CHIP_DUOTONE_ISOLATION_CLASSES,
  CHIP_RING_BASE,
  CHIP_RING_UNSELECTED,
  CHIP_TOKENS,
} from '../../tokens/chipTokens';

const WAITLIST_LOCAL_KEY = 'cadence_ios_waitlist_v1';

type HeadUnitChoice = 'garmin' | 'wahoo' | 'none';

export interface IosLaunchWaitlistStripProps {
  sourcePage: string;
  className?: string;
}

function readInitialState(): 'idle' | 'joined' | 'dismissed' {
  if (typeof window === 'undefined') return 'idle';
  try {
    const saved = window.localStorage.getItem(WAITLIST_LOCAL_KEY);
    if (saved === 'joined') return 'joined';
    if (saved === 'dismissed') return 'dismissed';
  } catch {
    // Ignore storage access errors
  }
  return 'idle';
}

export const IosLaunchWaitlistStrip: React.FC<IosLaunchWaitlistStripProps> = ({
  sourcePage,
  className = '',
}) => {
  const { lang } = useTranslation();
  const isFr = lang === 'fr';

  const [status, setStatus] = useState<'idle' | 'joined' | 'dismissed'>(readInitialState);
  const [email, setEmail] = useState('');
  const [headUnit, setHeadUnit] = useState<HeadUnitChoice | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  if (status === 'dismissed') return null;

  const handleDismiss = () => {
    setStatus('dismissed');
    try {
      window.localStorage.setItem(WAITLIST_LOCAL_KEY, 'dismissed');
    } catch {
      // Ignore storage access errors
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = email.trim().toLowerCase();
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(trimmed)) {
      setErrorMsg(
        isFr ? 'Entre une adresse e-mail valide.' : 'Please enter a valid email address.'
      );
      return;
    }

    setErrorMsg(null);
    setIsSubmitting(true);

    try {
      const attr = getStoredAttribution();
      if (isSupabaseConfigured) {
        const { error } = await supabase.rpc('join_launch_waitlist', {
          p_email: trimmed,
          p_locale: lang,
          p_source_page: sourcePage,
          p_ref_code: attr?.refCode ?? null,
          p_utm_source: attr?.utmSource ?? null,
          p_wants_testflight: true,
          p_head_unit: headUnit ?? null,
        });
        if (error) {
          throw error;
        }
      }

      trackCadenceEvent('waitlist_joined', {
        source: sourcePage,
        head_unit: headUnit || 'unspecified',
      });

      setStatus('joined');
      try {
        window.localStorage.setItem(WAITLIST_LOCAL_KEY, 'joined');
      } catch {
        // Ignore storage access errors
      }
    } catch {
      setErrorMsg(
        isFr
          ? 'Impossible d’enregistrer ton e-mail pour le moment. Réessaie dans un instant.'
          : 'Could not save your email right now. Please try again in a moment.'
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  if (status === 'joined') {
    return (
      <section
        aria-label={isFr ? 'Liste d’attente iPhone' : 'iPhone early access'}
        className={`rounded-card bg-card dark:bg-pod p-4 sm:p-5 ring-1 ring-inset ring-black/8 dark:ring-white/10 shadow-xs flex items-center justify-between gap-3 ${className}`}
      >
        <div className="flex items-center gap-3 min-w-0">
          <span
            className={`w-9 h-9 rounded-full flex items-center justify-center shrink-0 ${CHIP_TOKENS.emerald.surface} ${CHIP_TOKENS.emerald.primary} ${CHIP_DUOTONE_ISOLATION_CLASSES}`}
          >
            <CheckCircle2 className="w-4.5 h-4.5 text-current" />
          </span>
          <div className="min-w-0">
            <p className="text-sm font-extrabold font-rounded text-ink">
              {isFr ? 'Tu es sur la liste !' : "You're on the list!"}
            </p>
            <p className="text-xs font-body text-ink-muted">
              {isFr
                ? 'On t’enverra ton accès TestFlight et les avantages Founding Rider avant la sortie de mars 2027.'
                : 'We will send your TestFlight invite and Founding Rider perks ahead of the March 2027 iOS launch.'}
            </p>
          </div>
        </div>
        <button
          type="button"
          onClick={handleDismiss}
          aria-label={isFr ? 'Fermer' : 'Dismiss'}
          className="w-8 h-8 rounded-full bg-pod dark:bg-chip hover:bg-chip dark:hover:bg-elevated flex items-center justify-center text-ink-muted hover:text-ink transition-colors shrink-0 cursor-pointer"
        >
          <X className="w-4 h-4" />
        </button>
      </section>
    );
  }

  const headUnitOptions: { id: HeadUnitChoice; label: string }[] = [
    { id: 'garmin', label: 'Garmin' },
    { id: 'wahoo', label: 'Wahoo' },
    { id: 'none', label: isFr ? 'Aucun' : 'None' },
  ];

  return (
    <section
      aria-label={isFr ? 'Cadence sur iPhone' : 'Cadence for iPhone'}
      className={`relative rounded-card bg-card dark:bg-pod p-4 sm:p-5 ring-1 ring-inset ring-black/8 dark:ring-white/10 shadow-xs ${className}`}
    >
      <button
        type="button"
        onClick={handleDismiss}
        aria-label={isFr ? 'Masquer cette invitation' : 'Dismiss'}
        className="absolute top-3.5 right-3.5 w-8 h-8 rounded-full bg-pod dark:bg-chip hover:bg-chip dark:hover:bg-elevated flex items-center justify-center text-ink-muted hover:text-ink transition-colors cursor-pointer"
      >
        <X className="w-4 h-4" />
      </button>

      <div className="flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4 pr-8 lg:pr-10">
        <div className="flex items-start gap-3 min-w-0">
          <span
            className={`w-9 h-9 rounded-full flex items-center justify-center shrink-0 mt-0.5 ${CHIP_TOKENS.sky.surface} ${CHIP_TOKENS.sky.primary} ${CHIP_DUOTONE_ISOLATION_CLASSES}`}
          >
            <Rocket className="w-4.5 h-4.5 text-current" />
          </span>
          <div className="min-w-0 space-y-1">
            <h2 className="text-sm sm:text-base font-extrabold font-rounded text-ink tracking-tight leading-snug">
              {isFr ? 'Cadence sur iPhone — Mars 2027' : 'Cadence for iPhone — March 2027'}
            </h2>
            <p className="text-xs font-body text-ink-muted leading-relaxed">
              {isFr
                ? 'Reçois l’accès TestFlight en avant-première et les avantages Founding Rider.'
                : 'Get early TestFlight access & Founding Rider perks when iOS opens.'}
            </p>
            <div className="pt-1 flex flex-wrap items-center gap-1.5">
              <span className="text-[11px] font-body text-ink-muted mr-1">
                {isFr
                  ? 'Tu roules avec Wahoo ou Garmin ? Aide-nous à tester la synchro sans fil :'
                  : 'Riding with Wahoo or Garmin? Help us test wireless sync early:'}
              </span>
              {headUnitOptions.map((opt) => {
                const selected = headUnit === opt.id;
                return (
                  <button
                    key={opt.id}
                    type="button"
                    onClick={() => setHeadUnit(selected ? null : opt.id)}
                    className={`px-2.5 py-1 rounded-full text-[11px] font-rounded font-bold transition-all cursor-pointer ${CHIP_RING_BASE} ${
                      selected
                        ? `${CHIP_TOKENS.sky.surface} ${CHIP_TOKENS.sky.primary} ${CHIP_TOKENS.sky.selectedRing}`
                        : `bg-pod dark:bg-chip text-ink-muted hover:text-ink ${CHIP_RING_UNSELECTED}`
                    }`}
                  >
                    {opt.label}
                  </button>
                );
              })}
            </div>
          </div>
        </div>

        <form onSubmit={handleSubmit} className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2 shrink-0">
          <input
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder={isFr ? 'ton@email.com' : 'you@email.com'}
            aria-label={isFr ? 'Adresse e-mail' : 'Email address'}
            disabled={isSubmitting}
            className="min-h-[40px] px-3.5 rounded-sub-pod bg-pod dark:bg-chip text-sm font-body text-ink placeholder:text-ink-muted/70 ring-1 ring-inset ring-black/10 dark:ring-white/10 focus:outline-none focus:ring-2 focus:ring-ink/40 dark:focus:ring-white/40 sm:w-56"
          />
          <Button
            type="submit"
            variant="primary"
            size="sm"
            disabled={isSubmitting}
            className="min-h-[40px] px-4 rounded-sub-pod font-rounded font-bold text-xs whitespace-nowrap inline-flex items-center justify-center gap-1.5 cursor-pointer"
          >
            {isSubmitting ? (
              <>
                <LoaderCircle className="w-3.5 h-3.5 animate-spin" />
                <span>{isFr ? 'Envoi...' : 'Joining...'}</span>
              </>
            ) : (
              <span>{isFr ? 'Rejoindre l’accès anticipé' : 'Join early access'}</span>
            )}
          </Button>
        </form>
      </div>

      {errorMsg && (
        <p className="mt-2 text-xs font-body text-red-600 dark:text-red-400 pl-12">
          {errorMsg}
        </p>
      )}
    </section>
  );
};
