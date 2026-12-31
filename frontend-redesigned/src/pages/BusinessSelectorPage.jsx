import React, { useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import { Layers, ArrowRight } from 'lucide-react';
import FinLendLogo from '../components/FinLendLogo';

export default function BusinessSelectorPage() {
  const navigate = useNavigate();

  useEffect(() => {
    document.title = 'Select Business Workspace | Chit Manager & FinLend Pro';
  }, []);

  return (
    <div className="min-h-screen bg-[#f5f6f8] text-[#172033] flex flex-col justify-between font-sans">
      <header className="px-6 sm:px-10 py-5 flex items-center justify-between border-b border-[#e8ebf0] bg-white">
        <div className="flex items-center gap-3">
          <FinLendLogo size={34} variant="app-icon" className="shrink-0" />
          <div>
            <div className="font-extrabold text-[#18243a] text-base tracking-tight leading-tight">
              CHIT <span className="text-[#2463c7]">MANAGER</span> &amp; FINLEND PRO
            </div>
            <p className="text-[11px] text-[#566378] font-medium">
              Select operational workspace
            </p>
          </div>
        </div>
      </header>

      <main className="flex-1 max-w-3xl mx-auto w-full px-6 flex flex-col justify-center py-10">
        <div className="text-center mb-8 space-y-2">
          <h1 className="text-2xl sm:text-3xl font-extrabold text-[#18243a] tracking-tight">
            Select Your Business
          </h1>
          <p className="text-xs sm:text-sm text-[#566378]">
            Choose the operational business workspace you want to open.
          </p>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-5 items-stretch">
          {/* Card 1: ChitFund Pro */}
          <button
            type="button"
            onClick={() => navigate('/login?business=chitfund')}
            className="cm-card p-6 sm:p-7 flex flex-col justify-between text-left cursor-pointer hover:border-[#2463c7]"
          >
            <div className="space-y-4 w-full">
              <div className="w-11 h-11 rounded-xl bg-[#edf3ff] text-[#2463c7] flex items-center justify-center border border-[#dce7fb]">
                <Layers className="w-5 h-5" />
              </div>

              <div>
                <h2 className="text-lg sm:text-xl font-bold text-[#18243a]">
                  ChitFund Pro
                </h2>
                <p className="text-xs text-[#566378] mt-1">
                  Chit Schemes, Bidding Auctions &amp; Collections
                </p>
              </div>
            </div>

            <div className="pt-6 w-full">
              <span className="cm-btn-primary w-full py-2.5 text-xs">
                <span>Enter ChitFund Pro</span>
                <ArrowRight className="w-3.5 h-3.5" />
              </span>
            </div>
          </button>

          {/* Card 2: FinLend Pro */}
          <button
            type="button"
            onClick={() => navigate('/login?business=interest')}
            className="cm-card p-6 sm:p-7 flex flex-col justify-between text-left cursor-pointer hover:border-[#2463c7]"
          >
            <div className="space-y-4 w-full">
              <FinLendLogo size={44} variant="app-icon" />

              <div>
                <h2 className="text-lg sm:text-xl font-bold text-[#18243a]">
                  FinLend Pro
                </h2>
                <p className="text-xs text-[#566378] mt-1">
                  Interest Business &amp; Lending Portfolios
                </p>
              </div>
            </div>

            <div className="pt-6 w-full">
              <span className="cm-btn-primary w-full py-2.5 text-xs">
                <span>Enter FinLend Pro</span>
                <ArrowRight className="w-3.5 h-3.5" />
              </span>
            </div>
          </button>
        </div>
      </main>

      <footer className="py-4 text-center text-[11px] text-[#566378] border-t border-[#e8ebf0] bg-white">
        ChitFund Pro &amp; FinLend Pro · Strict Data Segregation
      </footer>
    </div>
  );
}
