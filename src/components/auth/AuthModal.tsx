import React, { useState, useEffect, useId } from 'react';
import { useAuth } from '../../context/AuthContext';
import { useTranslation } from '../../context/LanguageContext';
import { ModalPortal } from '../common/ModalPortal';
import { Button } from "@/components/arc/button/button";
import {
  Eye,
  EyeOff,
  Loader2,
  Mail,
  Lock,
  X,
  Cloud,
  CheckCircle2,
  AlertCircle,
  Sparkles,
} from '@/components/icons';
import {
  CHIP_DUOTONE_ISOLATION_CLASSES,
  CHIP_TOKENS,
  CHIP_RING_BASE,
} from '../../tokens/chipTokens';

export const AuthModal: React.FC = () => {
  const {
    isAuthModalOpen,
    closeAuthModal,
    authModalMode,
    setAuthModalMode,
    signIn,
    signUp,
    signInWithMagicLink,
    resetPassword,
  } = useAuth();
  const { t, lang } = useTranslation();
  const isFr = lang === 'fr';
  const titleId = useId();

  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [isMagicLinkLoading, setIsMagicLinkLoading] = useState(false);
  const [isResetLoading, setIsResetLoading] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [successNotice, setSuccessNotice] = useState<string | null>(null);

  useEffect(() => {
    if (isAuthModalOpen) {
      setErrorMessage(null);
      setSuccessNotice(null);
    }
  }, [isAuthModalOpen, authModalMode]);

  const handleMagicLink = async () => {
    setErrorMessage(null);
    setSuccessNotice(null);

    const cleanEmail = email.trim();
    if (!cleanEmail) {
      setErrorMessage(t('enterEmailFirstError'));
      return;
    }

    setIsMagicLinkLoading(true);
    try {
      const { error } = await signInWithMagicLink(cleanEmail);
      if (error) {
        setErrorMessage(error.message);
      } else {
        setSuccessNotice(t('magicLinkSentNotice'));
      }
    } catch (err: any) {
      setErrorMessage(err.message || 'Failed to send magic link.');
    } finally {
      setIsMagicLinkLoading(false);
    }
  };

  const handleForgotPassword = async () => {
    setErrorMessage(null);
    setSuccessNotice(null);

    const cleanEmail = email.trim();
    if (!cleanEmail) {
      setErrorMessage(t('enterEmailFirstError'));
      return;
    }

    setIsResetLoading(true);
    try {
      const { error } = await resetPassword(cleanEmail);
      if (error) {
        setErrorMessage(error.message);
      } else {
        setSuccessNotice(t('resetPasswordSentNotice'));
      }
    } catch (err: any) {
      setErrorMessage(err.message || 'Failed to send reset link.');
    } finally {
      setIsResetLoading(false);
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMessage(null);
    setSuccessNotice(null);

    const cleanEmail = email.trim();
    if (!cleanEmail) {
      setErrorMessage(t('enterEmailFirstError'));
      return;
    }
    if (!password || password.length < 6) {
      setErrorMessage(t('passwordPlaceholder'));
      return;
    }

    setIsLoading(true);

    try {
      if (authModalMode === 'login') {
        const { error } = await signIn(cleanEmail, password);
        if (error) {
          setErrorMessage(error.message);
        } else {
          closeAuthModal();
        }
      } else {
        const { error, unconfirmed } = await signUp(cleanEmail, password);
        if (error) {
          setErrorMessage(error.message);
        } else if (unconfirmed) {
          setSuccessNotice(t('authCheckEmail'));
        } else {
          closeAuthModal();
        }
      }
    } catch (err: any) {
      setErrorMessage(err.message || 'An unexpected error occurred. Please try again.');
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <ModalPortal
      isOpen={isAuthModalOpen}
      onClose={closeAuthModal}
      labelledBy={titleId}
      zIndexClass="z-[1000]"
      panelClassName="bg-card text-ink ring-1 ring-inset ring-hairline-strong rounded-card p-6 sm:p-8 max-w-md w-full shadow-2xl relative my-auto overflow-y-auto animate-apple-modal"
    >
      {/* Dismiss Button */}
      <Button
        variant="secondary"
        size="sm"
        onClick={closeAuthModal}
        className="relative before:content-[''] before:absolute before:-inset-1.5 w-9 h-9 p-0 rounded-full bg-pod dark:bg-canvas hover:bg-surface-active flex items-center justify-center text-ink-muted hover:text-ink transition-all duration-150 active:scale-95 cursor-pointer focus:outline-none ml-auto float-right"
        aria-label={isFr ? 'Fermer' : 'Close'}
      >
        <X className="w-4.5 h-4.5" />
      </Button>

      {/* Brand Icon Header */}
      <div className="flex items-center gap-3 mb-5 animate-apple-in stagger-1">
        <div
          className={`w-11 h-11 rounded-2xl flex items-center justify-center shrink-0 shadow-xs ${CHIP_TOKENS['yellow-vest'].surface} ${CHIP_TOKENS['yellow-vest'].primary} ${CHIP_RING_BASE} ${CHIP_TOKENS['yellow-vest'].selectedRing} ${CHIP_DUOTONE_ISOLATION_CLASSES}`}
        >
          <Cloud className="w-5 h-5" />
        </div>
        <div>
          <h2 id={titleId} className="text-lg sm:text-xl font-bold font-rounded tracking-tight text-ink">
            {t('authModalTitle')}
          </h2>
          <p className="text-xs text-ink-muted font-body">
            {isFr ? 'Sauvegarde & synchronisation' : 'Encrypted ride sync'}
          </p>
        </div>
      </div>

        <p className="text-xs sm:text-[13px] text-ink-secondary mb-6 leading-relaxed">
          {t('authModalSubtitle')}
        </p>

        {/* Tab Switcher: Log In vs Sign Up */}
        <div className="flex rounded-full bg-pod p-1 mb-6 ring-1 ring-inset ring-hairline">
          <Button
            variant="ghost"
            size="sm"
            onClick={() => {
              setAuthModalMode('login');
              setErrorMessage(null);
            }}
            className={`flex-1 py-2 rounded-full text-xs sm:text-sm font-semibold transition-all cursor-pointer ${
              authModalMode === 'login'
                ? 'bg-card text-ink shadow-xs font-bold'
                : 'text-ink-muted hover:text-ink'
            }`}
          >
            {t('logIn')}
          </Button>
          <Button
            variant="ghost"
            size="sm"
            onClick={() => {
              setAuthModalMode('signup');
              setErrorMessage(null);
            }}
            className={`flex-1 py-2 rounded-full text-xs sm:text-sm font-semibold transition-all cursor-pointer ${
              authModalMode === 'signup'
                ? 'bg-card text-ink shadow-xs font-bold'
                : 'text-ink-muted hover:text-ink'
            }`}
          >
            {t('signUp')}
          </Button>
        </div>

        {/* Status / Feedback Banners */}
        {errorMessage && (
          <div className="mb-4 p-3 rounded-2xl bg-rose-500/10 border border-rose-500/20 text-rose-600 dark:text-rose-400 text-xs flex items-start gap-2.5 leading-relaxed">
            <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
            <span>{errorMessage}</span>
          </div>
        )}

        {successNotice && (
          <div className="mb-4 p-3 rounded-2xl bg-emerald-500/10 border border-emerald-500/20 text-emerald-600 dark:text-emerald-400 text-xs flex items-start gap-2.5 leading-relaxed">
            <CheckCircle2 className="w-4 h-4 shrink-0 mt-0.5" />
            <span>{successNotice}</span>
          </div>
        )}

        {/* Auth Form */}
        <form onSubmit={handleSubmit} className="space-y-4">
          <div>
            <label className="block text-xs font-rounded font-semibold text-ink-secondary mb-1.5">
              {t('emailLabel')}
            </label>
            <div className="relative">
              <Mail className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-ink-muted pointer-events-none" />
              <input
                type="email"
                required
                autoFocus
                autoComplete="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder={t('emailPlaceholder')}
                className="w-full min-h-[44px] pl-10 pr-4 py-2.5 rounded-pod bg-pod dark:bg-canvas border border-black/10 dark:border-white/10 focus:border-transparent focus:ring-2 focus:ring-inset focus:ring-volt outline-none text-base sm:text-sm text-ink placeholder:text-ink-muted transition-colors font-body"
              />
            </div>
          </div>

          {/* Magic Link (No Password) Trigger Button */}
          {authModalMode === 'login' && (
            <div className="pt-0.5">
              <Button
                variant="secondary"
                size="md"
                onClick={handleMagicLink}
                disabled={isMagicLinkLoading || isLoading || isResetLoading}
                className="w-full min-h-[44px] py-2.5 px-4 rounded-full font-rounded font-semibold text-xs sm:text-[13px] bg-pod dark:bg-canvas hover:bg-surface-active text-ink ring-1 ring-inset ring-black/8 dark:ring-white/10 transition-colors cursor-pointer flex items-center justify-center gap-2 shadow-xs group"
              >
                {isMagicLinkLoading ? (
                  <>
                    <Loader2 className="w-3.5 h-3.5 animate-spin text-ink-muted" />
                    <span>{t('sendingMagicLink')}</span>
                  </>
                ) : (
                  <>
                    <Sparkles className="w-3.5 h-3.5 text-volt group-hover:rotate-12 transition-transform" />
                    <span>{t('sendMagicLinkBtn')}</span>
                  </>
                )}
              </Button>
            </div>
          )}

          {/* Divider between Magic Link & Password Flow */}
          {authModalMode === 'login' && (
            <div className="relative my-3 flex items-center justify-center">
              <div className="border-t border-ink/10 dark:border-white/10 w-full" />
              <span className="bg-card px-2.5 text-[10px] font-rounded font-semibold uppercase tracking-wider text-ink-muted absolute">
                {t('orDivider')}
              </span>
            </div>
          )}

          <div>
            <div className="flex items-center justify-between mb-1.5">
              <label className="block text-xs font-rounded font-semibold text-ink-secondary">
                {t('passwordLabel')}
              </label>
              {authModalMode === 'login' && (
                <Button
                  variant="ghost"
                  size="sm"
                  onClick={handleForgotPassword}
                  disabled={isResetLoading || isMagicLinkLoading || isLoading}
                  className="p-0 h-auto text-xs font-normal text-ink-muted hover:text-ink hover:bg-transparent hover:underline decoration-ink/30 cursor-pointer focus:outline-none transition-colors"
                >
                  {isResetLoading ? t('sendingResetLink') : t('forgotPasswordBtn')}
                </Button>
              )}
            </div>
            <div className="relative">
              <Lock className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-ink-muted pointer-events-none" />
              <input
                type={showPassword ? 'text' : 'password'}
                required
                minLength={6}
                autoComplete={authModalMode === 'signup' ? 'new-password' : 'current-password'}
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder={t('passwordPlaceholder')}
                className="w-full min-h-[44px] pl-10 pr-11 py-2.5 rounded-pod bg-pod dark:bg-canvas border border-black/10 dark:border-white/10 focus:border-transparent focus:ring-2 focus:ring-inset focus:ring-volt outline-none text-base sm:text-sm text-ink placeholder:text-ink-muted transition-colors font-body"
              />
              <Button
                variant="ghost"
                size="sm"
                onClick={() => setShowPassword(!showPassword)}
                className="relative before:content-[''] before:absolute before:-inset-2 absolute right-3.5 top-1/2 -translate-y-1/2 p-0 h-auto hover:bg-transparent text-ink-muted hover:text-ink focus:outline-none cursor-pointer"
                aria-label={showPassword ? (isFr ? 'Masquer' : 'Hide password') : (isFr ? 'Afficher' : 'Show password')}
              >
                {showPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
              </Button>
            </div>
          </div>

          <Button
            type="submit"
            variant="primary"
            size="lg"
            disabled={isLoading}
            className="w-full min-h-[46px] mt-2 py-3 px-4 rounded-pod font-rounded font-bold text-sm bg-volt text-[#111111] hover:brightness-105 active:scale-[0.99] disabled:opacity-50 disabled:cursor-not-allowed transition-all cursor-pointer flex items-center justify-center gap-2 shadow-sm"
          >
            {isLoading ? (
              <>
                <Loader2 className="w-4 h-4 animate-spin" />
                <span>{authModalMode === 'login' ? t('logIn') : t('signUp')}...</span>
              </>
            ) : (
              <span>{authModalMode === 'login' ? t('logInBtn') : t('createAccountBtn')}</span>
            )}
          </Button>
        </form>

        {/* Footer Toggle */}
        <div className="mt-5 text-center">
          <Button
            variant="ghost"
            size="sm"
            onClick={() => {
              setAuthModalMode(authModalMode === 'login' ? 'signup' : 'login');
              setErrorMessage(null);
            }}
            className="p-0 h-auto text-xs font-normal text-ink-secondary hover:text-ink hover:bg-transparent underline decoration-ink/30 underline-offset-4 cursor-pointer focus:outline-none transition-colors"
          >
            {authModalMode === 'login' ? t('dontHaveAccount') : t('alreadyHaveAccount')}
          </Button>
        </div>

        {/* Subtitle helper note */}
        <div className="mt-6 pt-4 border-t border-ink/5 text-center">
          <p className="text-[11px] text-ink-muted leading-relaxed">
            {t('cloudSyncHelp')}
          </p>
        </div>
    </ModalPortal>
  );
};
