import { useEffect, useState, useCallback, type RefCallback } from 'react';

const seenCounts = new Map<string, number>();

/**
 * One-shot IntersectionObserver scroll reveal hook backed by a callback ref.
 * Safely attaches even when the target element mounts asynchronously after
 * data loads (e.g., Supabase-backed spotlight sections).
 */
export function useInViewReveal<T extends HTMLElement = HTMLDivElement>(
  threshold = 0.12,
): [RefCallback<T>, boolean] {
  const [node, setNode] = useState<T | null>(null);
  const [visible, setVisible] = useState(false);

  const ref = useCallback<RefCallback<T>>((el) => {
    setNode(el);
  }, []);

  useEffect(() => {
    if (!node || visible) return;

    if (
      typeof window !== 'undefined' &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches
    ) {
      setVisible(true);
      return;
    }

    if (typeof IntersectionObserver === 'undefined') {
      setVisible(true);
      return;
    }

    let rafId = 0;
    const observer = new IntersectionObserver(
      (entries) => {
        if (entries.some((entry) => entry.isIntersecting)) {
          setVisible(true);
          observer.disconnect();
        }
      },
      { threshold },
    );

    observer.observe(node);

    // Fallback check for elements already visible in the initial viewport.
    rafId = window.requestAnimationFrame(() => {
      const rect = node.getBoundingClientRect();
      const viewportH = window.innerHeight || document.documentElement.clientHeight;
      if (rect.top < viewportH * 0.96 && rect.bottom > 0) {
        setVisible(true);
        observer.disconnect();
      }
    });

    return () => {
      window.cancelAnimationFrame(rafId);
      observer.disconnect();
    };
  }, [node, threshold, visible]);

  return [ref, visible];
}

/**
 * Smooth ease-out tabular counter roll from 0 -> target once loaded.
 * Pass `cacheKey` to skip redundant re-rolls when revisiting the same view.
 */
export function useRollingCount(
  target: number | null,
  durationMs = 700,
  cacheKey?: string,
): number | null {
  const [display, setDisplay] = useState<number | null>(() => {
    if (target === null) return null;
    if (cacheKey && seenCounts.get(cacheKey) === target) return target;
    return target;
  });

  useEffect(() => {
    if (target === null) {
      setDisplay(null);
      return;
    }

    if (cacheKey && seenCounts.get(cacheKey) === target) {
      setDisplay(target);
      return;
    }

    if (
      typeof window !== 'undefined' &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches
    ) {
      if (cacheKey) seenCounts.set(cacheKey, target);
      setDisplay(target);
      return;
    }

    let raf = 0;
    const start = performance.now();
    const tick = (now: number) => {
      const progress = Math.min(1, (now - start) / durationMs);
      const eased = 1 - Math.pow(1 - progress, 3);
      setDisplay(Math.round(target * eased));
      if (progress < 1) {
        raf = requestAnimationFrame(tick);
      } else if (cacheKey) {
        seenCounts.set(cacheKey, target);
      }
    };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
  }, [target, durationMs, cacheKey]);

  return display;
}

/**
 * Tracks pointer coordinates inside `.dossier-card` elements to drive
 * the subtle radial paper-sheen highlight.
 */
export function usePointerSheen() {
  return useCallback((e: React.MouseEvent<HTMLElement>) => {
    const rect = e.currentTarget.getBoundingClientRect();
    e.currentTarget.style.setProperty('--mx', `${e.clientX - rect.left}px`);
    e.currentTarget.style.setProperty('--my', `${e.clientY - rect.top}px`);
  }, []);
}
