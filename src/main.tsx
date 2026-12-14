import React from 'react';
import ReactDOM from 'react-dom/client';
import 'allo-font';
import App from './App';
import './index.css';
import '@/components/arc/foundation.css';
import { initWebTelemetry } from './utils/analytics';

initWebTelemetry();

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>
);
