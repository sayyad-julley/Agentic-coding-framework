import { useEffect } from 'react';
import { ConfigProvider, theme } from 'antd';
import { ThemeProvider, useTheme } from './contexts/ThemeContext';
import { TopHeader } from './components/shared/TopHeader';
import { RealTimeFeed } from './components/AgentExecution/RealTimeFeed';
import './index.css';

function AppContent() {
  const { theme: currentTheme } = useTheme();

  useEffect(() => {
    document.body.className = currentTheme;
  }, [currentTheme]);

  const darkTheme = {
    algorithm: theme.darkAlgorithm,
    token: {
      colorPrimary: '#6366f1',
      colorBgBase: '#0f172a',
      colorBgContainer: '#1e293b',
      colorBgElevated: '#334155',
      colorText: '#f1f5f9',
      colorTextSecondary: '#cbd5e1',
      colorBorder: '#334155',
      borderRadius: 8,
      wireframe: false,
    },
    components: {
      Card: {
        headerBg: '#1e293b',
        actionsBg: '#1e293b',
      },
      Table: {
        headerBg: '#1e293b',
        rowHoverBg: '#334155',
      },
      Menu: {
        itemHoverBg: '#334155',
        itemSelectedBg: '#475569',
      },
    },
  };

  const lightTheme = {
    algorithm: theme.defaultAlgorithm,
    token: {
      colorPrimary: '#6366f1',
      colorBgBase: '#ffffff',
      colorBgContainer: '#f8fafc',
      colorBgElevated: '#ffffff',
      colorText: '#1e293b',
      colorTextSecondary: '#64748b',
      colorBorder: '#e2e8f0',
      borderRadius: 8,
      wireframe: false,
    },
    components: {
      Card: {
        headerBg: '#ffffff',
        actionsBg: '#f8fafc',
      },
      Table: {
        headerBg: '#f8fafc',
        rowHoverBg: '#f1f5f9',
      },
      Menu: {
        itemHoverBg: '#f1f5f9',
        itemSelectedBg: '#e2e8f0',
      },
    },
  };

  return (
    <ConfigProvider theme={currentTheme === 'dark' ? darkTheme : lightTheme}>
      <TopHeader />
      <div className={`app-container ${currentTheme}`}>
        <div id="dashboard">
          <RealTimeFeed />
        </div>
      </div>
    </ConfigProvider>
  );
}

function App() {
  return (
    <ThemeProvider>
      <AppContent />
    </ThemeProvider>
  );
}

export default App;
