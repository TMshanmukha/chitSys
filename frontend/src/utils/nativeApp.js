import { Capacitor } from '@capacitor/core';
import { App as CapApp } from '@capacitor/app';
import { StatusBar, Style } from '@capacitor/status-bar';
import { SplashScreen } from '@capacitor/splash-screen';
import { Haptics, ImpactStyle } from '@capacitor/haptics';

export const isNative = () => {
  return Capacitor.isNativePlatform();
};

export const getPlatform = () => {
  return Capacitor.getPlatform(); // 'android', 'ios', or 'web'
};

export const initNativeApp = () => {
  if (!isNative()) return;

  // 1. Hide Splash Screen smoothly once UI is mounted
  SplashScreen.hide().catch(() => {});

  // 2. Configure Status Bar - Explicitly disable overlays so Android status bar is completely above the app
  try {
    StatusBar.setOverlaysWebView({ overlay: false }).catch(() => {});
    const isDark = document.documentElement.classList.contains('dark');
    StatusBar.setStyle({
      style: isDark ? Style.Dark : Style.Light,
    }).catch(() => {});

    if (Capacitor.getPlatform() === 'android') {
      StatusBar.setBackgroundColor({
        color: isDark ? '#0f172a' : '#ffffff',
      }).catch(() => {});
    }
  } catch (_) {}

  // 3. Android Hardware Back Button listener
  try {
    let lastBackPressTime = 0;
    CapApp.addListener('backButton', ({ canGoBack }) => {
      // Allow modals/sheets to intercept back press via custom event
      const customEvent = new CustomEvent('mobile:backpress', { cancelable: true });
      const wasPrevented = !window.dispatchEvent(customEvent);
      if (wasPrevented) return;

      const currentPath = window.location.pathname;
      const isRootPage =
        currentPath === '/' ||
        currentPath === '/login' ||
        currentPath === '/admin/dashboard' ||
        currentPath === '/agent/tasks' ||
        currentPath === '/interest/home' ||
        currentPath === '/interest/agent/collections';

      if (!isRootPage && canGoBack) {
        window.history.back();
      } else {
        const now = Date.now();
        if (now - lastBackPressTime < 2000) {
          CapApp.exitApp();
        } else {
          lastBackPressTime = now;
          // Simple visual hint if on root screen
          const toast = document.createElement('div');
          toast.textContent = 'Press back again to exit';
          toast.style.cssText =
            'position:fixed;bottom:60px;left:50%;transform:translateX(-50%);background:rgba(15,23,42,0.9);color:#fff;padding:8px 18px;border-radius:20px;font-size:13px;z-index:999999;box-shadow:0 4px 12px rgba(0,0,0,0.25);pointer-events:none;transition:opacity 0.3s;';
          document.body.appendChild(toast);
          setTimeout(() => {
            toast.style.opacity = '0';
            setTimeout(() => toast.remove(), 300);
          }, 1500);
        }
      }
    });
  } catch (_) {}
};

export const updateNativeStatusBar = (isDark) => {
  if (!isNative()) return;
  try {
    StatusBar.setStyle({
      style: isDark ? Style.Dark : Style.Light,
    }).catch(() => {});

    if (Capacitor.getPlatform() === 'android') {
      StatusBar.setBackgroundColor({
        color: isDark ? '#0f172a' : '#ffffff',
      }).catch(() => {});
    }
  } catch (_) {}
};

export const triggerHaptic = (style = 'light') => {
  if (!isNative()) return;
  try {
    const impact =
      style === 'medium'
        ? ImpactStyle.Medium
        : style === 'heavy'
        ? ImpactStyle.Heavy
        : ImpactStyle.Light;
    Haptics.impact({ style: impact }).catch(() => {});
  } catch (_) {}
};
