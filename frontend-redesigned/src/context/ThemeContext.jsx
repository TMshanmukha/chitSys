import React, { createContext, useContext, useEffect } from 'react';
import { updateNativeStatusBar } from '../utils/nativeApp';

const ThemeContext = createContext(null);

export function ThemeProvider({ children }) {
  useEffect(() => {
    const root = document.documentElement;
    root.classList.remove('dark');
    root.setAttribute('data-theme', 'light');
    root.style.colorScheme = 'light';
    try {
      localStorage.setItem('chitfund_theme', 'light');
    } catch (e) {}
    updateNativeStatusBar(false);
  }, []);

  const toggleTheme = () => {
    // Calm porcelain light interface only — background theme switching removed
  };

  return (
    <ThemeContext.Provider value={{ theme: 'light', toggleTheme, isDark: false }}>
      {children}
    </ThemeContext.Provider>
  );
}

export function useTheme() {
  const context = useContext(ThemeContext);
  if (!context) {
    throw new Error('useTheme must be used within a ThemeProvider');
  }
  return context;
}

export default ThemeContext;
