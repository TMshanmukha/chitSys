import { useEffect } from 'react';

export default function WelcomeCelebrationModal() {
  useEffect(() => {
    try {
      sessionStorage.removeItem('chitfund_celebrate_welcome');
    } catch (_) {}
  }, []);

  // Removed celebratory confetti/ribbon animation per user design directive
  return null;
}
