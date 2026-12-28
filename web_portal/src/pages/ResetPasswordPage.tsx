import React, { useState, useEffect } from 'react';
import {
  KeyRound,
  Eye,
  EyeOff,
  CheckCircle2,
  AlertCircle,
  ArrowLeft,
  Mail,
  Loader2,
} from 'lucide-react';
import confetti from 'canvas-confetti';
import { supabase } from '../lib/supabase';
import { AppDownloadBanner } from '../components/AppDownloadBanner';

interface ResetPasswordPageProps {
  navigate: (route: string) => void;
}

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

export const ResetPasswordPage: React.FC<ResetPasswordPageProps> = ({ navigate }) => {
  const [mode, setMode] = useState<'update' | 'request'>('request');
  const [email, setEmail] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [showConfirm, setShowConfirm] = useState(false);

  const [loading, setLoading] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [successMsg, setSuccessMsg] = useState<string | null>(null);
  const [isUpdated, setIsUpdated] = useState(false);

  useEffect(() => {
    let active = true;
    const hash = window.location.hash;
    const search = window.location.search;
    const isRecoveryLink =
      hash.includes('type=recovery') || search.includes('type=recovery');

    if (isRecoveryLink) {
      setMode('update');
    }

    const scrubUrl = () => {
      if (window.location.hash || window.location.search) {
        window.history.replaceState(null, '', '/reset-password');
      }
    };

    const { data: authListener } = supabase.auth.onAuthStateChange((event) => {
      if (!active) return;
      if (event === 'PASSWORD_RECOVERY') {
        setMode('update');
        scrubUrl();
      }
    });

    supabase.auth
      .getSession()
      .then(({ data }) => {
        if (!active) return;
        if (data.session && isRecoveryLink) {
          setMode('update');
          scrubUrl();
        }
      })
      .catch(() => {});

    return () => {
      active = false;
      authListener.subscription.unsubscribe();
    };
  }, []);

  const getPasswordStrength = (pass: string) => {
    if (!pass) return { score: 0, label: '', color: 'transparent' };
    let score = 0;
    if (pass.length >= 8) score++;
    if (pass.length >= 12) score++;
    if (/[A-Z]/.test(pass)) score++;
    if (/[0-9]/.test(pass)) score++;
    if (/[^A-Za-z0-9]/.test(pass)) score++;

    if (score <= 2) return { score, label: 'Weak', color: 'var(--danger)' };
    if (score <= 4) return { score, label: 'Moderate', color: 'var(--accent-amber)' };
    return { score, label: 'Strong', color: 'var(--primary)' };
  };

  const strength = getPasswordStrength(newPassword);
  const passwordsMismatch =
    confirmPassword.length > 0 && newPassword !== confirmPassword;

  const handleRequestReset = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg(null);
    setSuccessMsg(null);

    const trimmed = email.trim();
    if (!EMAIL_RE.test(trimmed)) {
      setErrorMsg('Please enter a valid email address.');
      return;
    }

    setLoading(true);
    try {
      const redirectUrl = `${window.location.origin}/reset-password`;
      const { error } = await supabase.auth.resetPasswordForEmail(trimmed, {
        redirectTo: redirectUrl,
      });

      if (error) {
        setErrorMsg('Unable to send a reset email right now. Please try again later.');
      } else {
        setSuccessMsg(
          'If an account exists for that email address, a password reset link has been sent. Check your inbox and spam folder.',
        );
      }
    } catch (err: any) {
      setErrorMsg(err?.message || 'An unexpected error occurred. Please try again.');
    } finally {
      setLoading(false);
    }
  };

  const handleUpdatePassword = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg(null);
    setSuccessMsg(null);

    if (newPassword.length < 8) {
      setErrorMsg('Password must be at least 8 characters long.');
      return;
    }

    if (newPassword !== confirmPassword) {
      setErrorMsg('Passwords do not match. Please re-enter.');
      return;
    }

    setLoading(true);
    try {
      const { error } = await supabase.auth.updateUser({
        password: newPassword,
      });

      if (error) {
        setErrorMsg(error.message);
      } else {
        setIsUpdated(true);
        try {
          confetti({
            particleCount: 90,
            spread: 76,
            origin: { y: 0.6 },
            disableForReducedMotion: true,
            colors: ['#0F4C3A', '#9A6F22', '#5CC4A0', '#FCFBF7'],
          });
        } catch {
          // Non-fatal celebration failure
        }
      }
    } catch (err: any) {
      setErrorMsg(
        err?.message || 'Failed to update password. Your recovery link may have expired.',
      );
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="page-shell-narrow" style={{ maxWidth: '580px' }}>
      <button
        type="button"
        onClick={() => navigate('home')}
        className="btn-secondary"
        style={{ padding: '8px 14px', minHeight: '40px', fontSize: '0.86rem', marginBottom: '22px' }}
      >
        <ArrowLeft size={16} />
        <span>Return to Overview</span>
      </button>

      <div className="glass-panel">
        {/* Header Ribbon */}
        <div
          style={{
            padding: '22px 24px',
            backgroundColor: 'var(--primary-subtle)',
            borderBottom: '1px solid var(--border-subtle)',
            display: 'flex',
            alignItems: 'center',
            gap: '14px',
          }}
        >
          <div
            style={{
              width: '46px',
              height: '46px',
              borderRadius: '12px',
              backgroundColor: 'var(--bg-surface)',
              border: '1px solid color-mix(in srgb, var(--primary) 30%, transparent)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: 'var(--primary)',
              flexShrink: 0,
            }}
          >
            <KeyRound size={22} aria-hidden="true" />
          </div>
          <div>
            <h1 style={{ fontSize: '1.35rem', fontWeight: 600, margin: 0 }}>
              {mode === 'update' ? 'Set New Password' : 'Reset Your Password'}
            </h1>
            <p style={{ color: 'var(--text-secondary)', fontSize: '0.86rem', marginTop: '4px' }}>
              {mode === 'update'
                ? 'Choose a strong password for your PetConnect AI account.'
                : 'Recover access to your PetConnect AI mobile app profile.'}
            </p>
          </div>
        </div>

        {/* Form Body */}
        <div style={{ padding: 'clamp(20px, 4vw, 28px)' }}>
          {errorMsg && (
            <div
              role="alert"
              style={{
                display: 'flex',
                alignItems: 'flex-start',
                gap: '10px',
                padding: '14px 16px',
                borderRadius: '10px',
                backgroundColor: 'var(--danger-subtle)',
                border: '1px solid color-mix(in srgb, var(--danger) 40%, transparent)',
                color: 'var(--danger)',
                fontSize: '0.88rem',
                marginBottom: '18px',
              }}
            >
              <AlertCircle size={18} style={{ flexShrink: 0, marginTop: '2px' }} aria-hidden="true" />
              <div>
                <div style={{ fontWeight: 700 }}>Notice</div>
                <div style={{ marginTop: '2px', color: 'var(--text-primary)' }}>{errorMsg}</div>
                {mode === 'update' && (
                  <button
                    type="button"
                    onClick={() => {
                      setMode('request');
                      setErrorMsg(null);
                    }}
                    style={{
                      marginTop: '8px',
                      minHeight: '32px',
                      color: 'var(--primary)',
                      fontSize: '0.84rem',
                      fontWeight: 700,
                      textDecoration: 'underline',
                    }}
                  >
                    Request a new reset link
                  </button>
                )}
              </div>
            </div>
          )}

          {successMsg && (
            <div
              role="status"
              aria-live="polite"
              style={{
                display: 'flex',
                alignItems: 'flex-start',
                gap: '10px',
                padding: '14px 16px',
                borderRadius: '10px',
                backgroundColor: 'var(--primary-subtle)',
                border: '1px solid color-mix(in srgb, var(--primary) 34%, transparent)',
                color: 'var(--primary)',
                fontSize: '0.88rem',
                lineHeight: 1.5,
                marginBottom: '18px',
              }}
            >
              <CheckCircle2 size={18} style={{ flexShrink: 0, marginTop: '2px' }} aria-hidden="true" />
              <div>
                <div style={{ fontWeight: 700 }}>Request Received</div>
                <div style={{ marginTop: '3px', color: 'var(--text-secondary)' }}>{successMsg}</div>
              </div>
            </div>
          )}

          {isUpdated ? (
            <div style={{ textAlign: 'center', padding: '12px 0' }} role="status">
              <div
                style={{
                  width: '60px',
                  height: '60px',
                  borderRadius: '50%',
                  backgroundColor: 'var(--primary-subtle)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  margin: '0 auto 16px',
                  color: 'var(--primary)',
                }}
              >
                <CheckCircle2 size={32} aria-hidden="true" />
              </div>
              <h2 style={{ fontSize: '1.4rem', fontWeight: 600, marginBottom: '8px' }}>
                Password Updated
              </h2>
              <p
                style={{
                  color: 'var(--text-secondary)',
                  fontSize: '0.94rem',
                  lineHeight: 1.6,
                  marginBottom: '22px',
                }}
              >
                Your credentials have been updated. You can now sign in with your new password in the PetConnect AI mobile app.
              </p>
              <button type="button" onClick={() => navigate('home')} className="btn-primary">
                Return to Overview
              </button>
            </div>
          ) : mode === 'update' ? (
            <form onSubmit={handleUpdatePassword}>
              <div style={{ marginBottom: '16px' }}>
                <label
                  htmlFor="reset-new-password"
                  style={{
                    display: 'block',
                    fontSize: '0.84rem',
                    fontWeight: 600,
                    color: 'var(--text-secondary)',
                    marginBottom: '6px',
                  }}
                >
                  New Password *
                </label>
                <div style={{ position: 'relative' }}>
                  <input
                    id="reset-new-password"
                    type={showPassword ? 'text' : 'password'}
                    required
                    minLength={8}
                    autoComplete="new-password"
                    placeholder="Enter at least 8 characters"
                    value={newPassword}
                    onChange={(e) => {
                      setNewPassword(e.target.value);
                      if (errorMsg) setErrorMsg(null);
                    }}
                    className="field-input"
                    style={{ paddingRight: '46px' }}
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword((v) => !v)}
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                    aria-pressed={showPassword}
                    style={{
                      position: 'absolute',
                      right: '4px',
                      top: '50%',
                      transform: 'translateY(-50%)',
                      width: '38px',
                      height: '38px',
                      borderRadius: '8px',
                      display: 'inline-flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      color: 'var(--text-muted)',
                    }}
                  >
                    {showPassword ? <EyeOff size={18} /> : <Eye size={18} />}
                  </button>
                </div>

                {newPassword.length > 0 && (
                  <div style={{ marginTop: '8px' }}>
                    <div
                      style={{
                        display: 'flex',
                        justifyContent: 'space-between',
                        fontSize: '0.76rem',
                        marginBottom: '4px',
                      }}
                    >
                      <span style={{ color: 'var(--text-muted)' }}>Strength</span>
                      <span style={{ color: strength.color, fontWeight: 700 }}>{strength.label}</span>
                    </div>
                    <div
                      style={{
                        height: '5px',
                        backgroundColor: 'var(--bg-surface-active)',
                        borderRadius: '3px',
                        overflow: 'hidden',
                      }}
                    >
                      <div
                        style={{
                          height: '100%',
                          width: `${(strength.score / 5) * 100}%`,
                          backgroundColor: strength.color,
                          transition: 'width 0.28s ease, background-color 0.28s ease',
                        }}
                      />
                    </div>
                  </div>
                )}
              </div>

              <div style={{ marginBottom: '22px' }}>
                <label
                  htmlFor="reset-confirm-password"
                  style={{
                    display: 'block',
                    fontSize: '0.84rem',
                    fontWeight: 600,
                    color: 'var(--text-secondary)',
                    marginBottom: '6px',
                  }}
                >
                  Confirm New Password *
                </label>
                <div style={{ position: 'relative' }}>
                  <input
                    id="reset-confirm-password"
                    type={showConfirm ? 'text' : 'password'}
                    required
                    minLength={8}
                    autoComplete="new-password"
                    placeholder="Re-enter your new password"
                    value={confirmPassword}
                    onChange={(e) => {
                      setConfirmPassword(e.target.value);
                      if (errorMsg) setErrorMsg(null);
                    }}
                    aria-invalid={passwordsMismatch}
                    className="field-input"
                    style={{ paddingRight: '46px' }}
                  />
                  <button
                    type="button"
                    onClick={() => setShowConfirm((v) => !v)}
                    aria-label={showConfirm ? 'Hide confirm password' : 'Show confirm password'}
                    aria-pressed={showConfirm}
                    style={{
                      position: 'absolute',
                      right: '4px',
                      top: '50%',
                      transform: 'translateY(-50%)',
                      width: '38px',
                      height: '38px',
                      borderRadius: '8px',
                      display: 'inline-flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      color: 'var(--text-muted)',
                    }}
                  >
                    {showConfirm ? <EyeOff size={18} /> : <Eye size={18} />}
                  </button>
                </div>
                {passwordsMismatch && (
                  <p
                    role="alert"
                    style={{
                      color: 'var(--danger)',
                      fontSize: '0.78rem',
                      fontWeight: 600,
                      marginTop: '5px',
                    }}
                  >
                    Passwords do not match yet.
                  </p>
                )}
              </div>

              <button
                type="submit"
                disabled={loading || passwordsMismatch}
                className="btn-primary"
                style={{ width: '100%', padding: '13px' }}
              >
                {loading ? (
                  <>
                    <Loader2 size={16} style={{ animation: 'spin 1s linear infinite' }} />
                    <span>Updating Credentials...</span>
                  </>
                ) : (
                  <span>Save New Password</span>
                )}
              </button>
            </form>
          ) : (
            <form onSubmit={handleRequestReset}>
              <div style={{ marginBottom: '20px' }}>
                <label
                  htmlFor="reset-email"
                  style={{
                    display: 'block',
                    fontSize: '0.84rem',
                    fontWeight: 600,
                    color: 'var(--text-secondary)',
                    marginBottom: '6px',
                  }}
                >
                  Account Email Address *
                </label>
                <div style={{ position: 'relative' }}>
                  <input
                    id="reset-email"
                    type="email"
                    required
                    autoComplete="email"
                    placeholder="you@example.com"
                    value={email}
                    onChange={(e) => {
                      setEmail(e.target.value);
                      if (errorMsg) setErrorMsg(null);
                    }}
                    className="field-input"
                    style={{ paddingLeft: '42px' }}
                  />
                  <Mail
                    size={18}
                    aria-hidden="true"
                    style={{
                      position: 'absolute',
                      left: '14px',
                      top: '50%',
                      transform: 'translateY(-50%)',
                      color: 'var(--text-muted)',
                      pointerEvents: 'none',
                    }}
                  />
                </div>
                <p style={{ color: 'var(--text-muted)', fontSize: '0.78rem', marginTop: '6px' }}>
                  We&apos;ll send a one-time recovery link to your registered email address.
                </p>
              </div>

              <button
                type="submit"
                disabled={loading}
                className="btn-primary"
                style={{ width: '100%', padding: '13px' }}
              >
                {loading ? (
                  <>
                    <Loader2 size={16} style={{ animation: 'spin 1s linear infinite' }} />
                    <span>Sending Request...</span>
                  </>
                ) : (
                  <span>Send Secure Reset Link</span>
                )}
              </button>
            </form>
          )}
        </div>
      </div>

      <AppDownloadBanner
        compact
        title="Sign in on the PetConnect AI Android app"
        description="Account dashboards live in the mobile app — web links handle QR passes, registry checks, and password recovery."
      />
    </div>
  );
};
