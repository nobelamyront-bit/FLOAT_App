import React from 'react';
import { DataService } from '../../services/dataService';
import { CARD_SURFACE_STYLE } from '../../utils/styles';

interface ErrorBoundaryProps {
  children: React.ReactNode;
}

interface ErrorBoundaryState {
  hasError: boolean;
  errorMessage: string;
}

export class ErrorBoundary extends React.Component<ErrorBoundaryProps, ErrorBoundaryState> {
  constructor(props: ErrorBoundaryProps) {
    super(props);
    this.state = { hasError: false, errorMessage: '' };
  }

  static getDerivedStateFromError(error: Error): ErrorBoundaryState {
    return { hasError: true, errorMessage: error?.message || 'Unexpected UI error' };
  }

  componentDidCatch(error: Error, info: React.ErrorInfo): void {
    console.error('FLOAT UI ErrorBoundary caught error:', error, info.componentStack);
  }

  render() {
    if (this.state.hasError) {
      return (
        <div className="min-h-screen bg-[#06080D] text-[#FAF8F5] flex items-center justify-center p-6">
          <div
            className="max-w-md w-full rounded-[1.75rem] p-7 border border-white/[0.12] shadow-[0_20px_50px_rgba(0,0,0,0.65)] space-y-4 text-center"
            style={CARD_SURFACE_STYLE}
          >
            <h2 className="text-xl font-black text-white">FLOAT Sandbox Recovery</h2>
            <p className="text-xs text-slate-300">{this.state.errorMessage}</p>
            <button
              type="button"
              onClick={() => {
                DataService.resetToSeed();
                this.setState({ hasError: false, errorMessage: '' });
              }}
              className="px-5 py-3 rounded-2xl bg-gradient-to-r from-[#FF4D2D] to-orange-500 text-white text-xs font-bold uppercase tracking-wider"
            >
              Reset Sandbox & Reload
            </button>
          </div>
        </div>
      );
    }
    return this.props.children;
  }
}
