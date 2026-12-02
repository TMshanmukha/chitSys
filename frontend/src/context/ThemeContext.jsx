import React, { createContext, useContext, useState, useEffect } from 'react';
import { updateNativeStatusBar } from '../utils/nativeApp';

const ThemeContext = createContext(null);

export function ThemeProvider({ children }) {
  const [theme, setTheme] = useState(() => {
    try {
      const saved = localStorage.getItem('chitfund_theme');
      if (saved === 'dark' || saved === 'light') return saved;
    } catch (e) {}
    // Default to dark mode for rich luxury dark gold aesthetic
    return 'dark';
  });

  useEffect(() => {
    const root = document.documentElement;
    const isDarkTheme = theme === 'dark';
    if (isDarkTheme) {
      root.classList.add('dark');
      root.setAttribute('data-theme', 'dark');
      root.style.colorScheme = 'dark';
    } else {
      root.classList.remove('dark');
      root.setAttribute('data-theme', 'light');
      root.style.colorScheme = 'light';
    }
    try {
      localStorage.setItem('chitfund_theme', theme);
    } catch (e) {}

    // Synchronize native mobile status bar style
    updateNativeStatusBar(isDarkTheme);
  }, [theme]);

  const toggleTheme = () => {
    setTheme((prev) => (prev === 'dark' ? 'light' : 'dark'));
  };

  return (
    <ThemeContext.Provider value={{ theme, toggleTheme, isDark: theme === 'dark' }}>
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
