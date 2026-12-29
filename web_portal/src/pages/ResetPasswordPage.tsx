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
  ShieldCheck,
} from 'lucide-react';
import confetti from 'canvas-confetti';
import { supabase } from '../lib/supabase';
import { AppDownloadBanner } from '../components/AppDownloadBanner';

interface ResetPasswordPageProps {
  navigate: (route: string) => void;
}

type ResetMode = 'request' | 'confirm-token' | 'verify-otp' | 'update';

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

function parseAuthParams(): URLSearchParams {
  const merged = new URLSearchParams(window.location.search);
  const rawHash = window.location.hash.replace(/^#/, '');
  if (rawHash) {
    const hashParams = new URLSearchParams(rawHash);
    hashParams.forEach((value, key) => {
      if (!merged.has(key)) merged.set(key, value);
    });
  }
  return merged;
}

export const ResetPasswordPage: React.FC<ResetPasswordPageProps> = ({ navigate }) => {
  const [mode, setMode] = useState<ResetMode>('request');
  const [email, setEmail] = useState('');
  const [otpCode, setOtpCode] = useState('');
  const [pendingTokenHash, setPendingTokenHash] = useState<string | null>(null);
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
    const params = parseAuthParams();
    const errorCode = params.get('error_code') ?? params.get('error');
    const errorDesc = params.get('error_description');
    const tokenHash = params.get('token_hash');
    const type = params.get('type');
    const code = params.get('code');

    const scrubUrl = () => {
      if (window.location.hash || window.location.search) {
        window.history.replaceState(null, '', '/reset-password');
      }
    };

    // 1. Surface expired/invalid link errors returned by Supabase instead of showing a blank form.
    if (errorCode || errorDesc) {
      scrubUrl();
      if (errorCode === 'otp_expired' || /expired/i.test(errorDesc ?? '')) {
        setErrorMsg(
          'This password reset link has expired or was already used. Request a new email below, or enter the 6-digit code from your latest email.',
        );
      } else {
        setErrorMsg(
          errorDesc
            ? decodeURIComponent(errorDesc.replace(/\+/g, ' '))
            : 'Unable to verify this recovery link. Please request a fresh reset email.',
        );
      }
      setMode('request');
      return () => {
        active = false;
      };
    }

    // 2. Prefetch-safe cross-device token_hash link: wait for user click before calling verifyOtp
    // so corporate email scanners cannot consume the single-use token.
    if (tokenHash && type === 'recovery') {
      setPendingTokenHash(tokenHash);
      setMode('confirm-token');
      return () => {
        active = false;
      };
    }

    // 3. Handle PKCE `?code=` links explicitly and explain cross-device verifier mismatch clearly.
    if (code) {
      setLoading(true);
      supabase.auth
        .exchangeCodeForSession(code)
        .then(({ error }) => {
          if (!active) return;
          scrubUrl();
          setLoading(false);
          if (error) {
            setErrorMsg(
              'This reset link was opened on a different device or browser than where it was requested. Enter your email and the 6-digit code from the same email below instead.',
            );
            setMode('verify-otp');
          } else {
            setMode('update');
          }
        })
        .catch(() => {
          if (!active) return;
          scrubUrl();
          setLoading(false);
          setErrorMsg(
            'Could not verify this browser session link. Enter your email and the 6-digit code from the email below instead.',
          );
          setMode('verify-otp');
        });
      return () => {
        active = false;
      };
    }

    // 4. Implicit recovery hash (`#access_token=...&type=recovery`).
    const isImplicitRecovery = type === 'recovery';
    if (isImplicitRecovery) {
      setMode('update');
    }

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
        if (data.session && isImplicitRecovery) {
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

  const scrubUrlNow = () => {
    if (window.location.hash || window.location.search) {
      window.history.replaceState(null, '', '/reset-password');
    }
  };

  const handleConfirmTokenHash = async () => {
    if (!pendingTokenHash) return;
    setErrorMsg(null);
    setSuccessMsg(null);
    setLoading(true);
    try {
      const { error } = await supabase.auth.verifyOtp({
        token_hash: pendingTokenHash,
        type: 'recovery',
      });
      scrubUrlNow();
      setPendingTokenHash(null);
      if (error) {
        setErrorMsg(
          'This reset link has expired or was already used. Request a fresh reset email or enter your 6-digit code below.',
        );
        setMode('request');
      } else {
        setMode('update');
      }
    } catch {
      scrubUrlNow();
      setPendingTokenHash(null);
      setErrorMsg('Unable to verify this reset link. Please try requesting a new one.');
      setMode('request');
    } finally {
      setLoading(false);
    }
  };

  const handleVerifyOtp = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg(null);
    setSuccessMsg(null);

    const trimmedEmail = email.trim();
    const trimmedCode = otpCode.replace(/\D/g, '');
    if (!EMAIL_RE.test(trimmedEmail)) {
      setErrorMsg('Please enter your account email address.');
      return;
    }
    if (trimmedCode.length !== 6) {
      setErrorMsg('Please enter the 6-digit code from your email.');
      return;
    }

    setLoading(true);
    try {
      const { error } = await supabase.auth.verifyOtp({
        email: trimmedEmail,
        token: trimmedCode,
        type: 'recovery',
      });
      if (error) {
        setErrorMsg('That 6-digit code is invalid or expired. Request a new code and try again.');
      } else {
        scrubUrlNow();
        setMode('update');
      }
    } catch {
      setErrorMsg('Unable to verify code right now. Please try again.');
    } finally {
      setLoading(false);
    }
  };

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
        if (error.status === 429 || /rate limit/i.test(error.message)) {
          setErrorMsg('Too many reset requests. Please wait a minute before trying again.');
        } else {
          setErrorMsg('Unable to send a reset email right now. Please try again later.');
        }
      } else {
        setSuccessMsg(
          'If an account exists for that email address, we sent a 6-digit reset code and a secure link. Check your inbox and spam folder.',
        );
      }
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : '';
      setErrorMsg(message || 'An unexpected error occurred. Please try again.');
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
        try {
          await supabase.auth.signOut({ scope: 'local' });
        } catch {
          // Non-fatal cleanup
        }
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
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : '';
      setErrorMsg(
        message || 'Failed to update password. Your recovery session may have expired.',
      );
    } finally {
      setLoading(false);
    }
  };

  const headerTitle =
    mode === 'update'
      ? 'Set New Password'
      : mode === 'confirm-token'
        ? 'Confirm Password Reset'
        : mode === 'verify-otp'
          ? 'Enter 6-Digit Code'
          : 'Reset Your Password';

  const headerSubtitle =
    mode === 'update'
      ? 'Choose a strong password for your PetConnect AI account.'
      : mode === 'confirm-token'
        ? 'Confirm below to verify your single-use recovery link.'
        : mode === 'verify-otp'
          ? 'Verify the 6-digit code sent to your email to continue.'
          : 'Recover access to your PetConnect AI mobile app profile.';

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
            {mode === 'confirm-token' ? (
              <ShieldCheck size={22} aria-hidden="true" />
            ) : (
              <KeyRound size={22} aria-hidden="true" />
            )}
          </div>
          <div>
            <h1 style={{ fontSize: '1.35rem', fontWeight: 600, margin: 0 }}>
              {headerTitle}
            </h1>
            <p style={{ color: 'var(--text-secondary)', fontSize: '0.86rem', marginTop: '4px' }}>
              {headerSubtitle}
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
                    Request a new reset email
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
          ) : mode === 'confirm-token' ? (
            <div style={{ textAlign: 'center', padding: '8px 0' }}>
              <p
                style={{
                  color: 'var(--text-secondary)',
                  fontSize: '0.94rem',
                  lineHeight: 1.6,
                  marginBottom: '22px',
                }}
              >
                Click the button below to confirm your password recovery link and choose a new password. This extra step prevents automated email scanners from expiring your link.
              </p>
              <button
                type="button"
                disabled={loading}
                onClick={handleConfirmTokenHash}
                className="btn-primary"
                style={{ width: '100%', padding: '13px' }}
              >
                {loading ? (
                  <>
                    <Loader2 size={16} style={{ animation: 'spin 1s linear infinite' }} />
                    <span>Verifying Link...</span>
                  </>
                ) : (
                  <span>Continue to Set New Password</span>
                )}
              </button>
              <button
                type="button"
                onClick={() => {
                  scrubUrlNow();
                  setPendingTokenHash(null);
                  setMode('verify-otp');
                  setErrorMsg(null);
                }}
                style={{
                  marginTop: '14px',
                  color: 'var(--primary)',
                  fontSize: '0.86rem',
                  fontWeight: 600,
                  textDecoration: 'underline',
                }}
              >
                Enter the 6-digit code instead
              </button>
            </div>
          ) : mode === 'verify-otp' ? (
            <form onSubmit={handleVerifyOtp}>
              <div style={{ marginBottom: '16px' }}>
                <label
                  htmlFor="otp-email"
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
                <input
                  id="otp-email"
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
                />
              </div>

              <div style={{ marginBottom: '20px' }}>
                <label
                  htmlFor="otp-code"
                  style={{
                    display: 'block',
                    fontSize: '0.84rem',
                    fontWeight: 600,
                    color: 'var(--text-secondary)',
                    marginBottom: '6px',
                  }}
                >
                  6-Digit Reset Code *
                </label>
                <input
                  id="otp-code"
                  type="text"
                  inputMode="numeric"
                  autoComplete="one-time-code"
                  maxLength={6}
                  required
                  placeholder="000000"
                  value={otpCode}
                  onChange={(e) => {
                    setOtpCode(e.target.value.replace(/\D/g, '').slice(0, 6));
                    if (errorMsg) setErrorMsg(null);
                  }}
                  className="field-input"
                  style={{
                    fontFamily: 'var(--font-mono)',
                    letterSpacing: '0.32em',
                    fontSize: '1.15rem',
                    textAlign: 'center',
                    fontWeight: 700,
                  }}
                />
              </div>

              <button
                type="submit"
                disabled={loading || otpCode.length !== 6}
                className="btn-primary"
                style={{ width: '100%', padding: '13px' }}
              >
                {loading ? (
                  <>
                    <Loader2 size={16} style={{ animation: 'spin 1s linear infinite' }} />
                    <span>Verifying Code...</span>
                  </>
                ) : (
                  <span>Verify 6-Digit Code</span>
                )}
              </button>

              <div style={{ textAlign: 'center', marginTop: '14px' }}>
                <button
                  type="button"
                  onClick={() => {
                    setMode('request');
                    setErrorMsg(null);
                  }}
                  style={{
                    color: 'var(--primary)',
                    fontSize: '0.85rem',
                    fontWeight: 600,
                    textDecoration: 'underline',
                  }}
                >
                  Need a new reset email?
                </button>
              </div>
            </form>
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
                  We&apos;ll send a 6-digit recovery code and a secure browser link to your email.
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
                  <span>Send Reset Code &amp; Link</span>
                )}
              </button>

              <div style={{ textAlign: 'center', marginTop: '14px' }}>
                <button
                  type="button"
                  onClick={() => {
                    setMode('verify-otp');
                    setErrorMsg(null);
                  }}
                  style={{
                    color: 'var(--primary)',
                    fontSize: '0.85rem',
                    fontWeight: 600,
                    textDecoration: 'underline',
                  }}
                >
                  Already have a 6-digit code?
                </button>
              </div>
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
