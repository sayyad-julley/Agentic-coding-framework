import { useState, useEffect } from 'react';
import { Tooltip, Switch } from 'antd';
import { DashboardOutlined, GitlabOutlined, RocketOutlined, LinkOutlined, BookOutlined, BugOutlined, DatabaseOutlined, SafetyOutlined, SunOutlined, MoonOutlined } from '@ant-design/icons';
import { useTheme } from '../../contexts/ThemeContext';
import './TopHeader.css';

const navItems = [
  {
    key: 'dashboard',
    label: 'DASHBOARD',
    icon: <DashboardOutlined />,
  },
  {
    key: 'git',
    label: 'GIT',
    icon: <GitlabOutlined />,
  },
  {
    key: 'deployments',
    label: 'DEPLOYMENTS',
    icon: <RocketOutlined />,
  },
];

const externalLinks = [
  {
    key: 'backstage',
    label: 'Backstage',
    icon: <LinkOutlined />,
    url: 'https://backstage.io',
  },
  {
    key: 'mintlify',
    label: 'Mintlify',
    icon: <BookOutlined />,
    url: 'https://mintlify.com',
  },
  {
    key: 'linear',
    label: 'Linear',
    icon: <BugOutlined />,
    url: 'https://linear.app',
  },
  {
    key: 'langfuse',
    label: 'Langfuse',
    icon: <DatabaseOutlined />,
    url: 'https://langfuse.com',
  },
  {
    key: 'kwalitee',
    label: 'Kwalitee',
    icon: <SafetyOutlined />,
    url: 'https://kwalitee.com',
  },
];

export function TopHeader() {
  const [activeSection, setActiveSection] = useState('dashboard');
  const { theme, toggleTheme } = useTheme();

  useEffect(() => {
    const handleScroll = () => {
      const sections = navItems.map(item => document.getElementById(item.key));
      const scrollPosition = window.scrollY + 100;

      for (let i = sections.length - 1; i >= 0; i--) {
        const section = sections[i];
        if (section && section.offsetTop <= scrollPosition) {
          setActiveSection(navItems[i].key);
          break;
        }
      }
    };

    window.addEventListener('scroll', handleScroll);
    return () => window.removeEventListener('scroll', handleScroll);
  }, []);

  const handleNavClick = (key: string) => {
    if (key === 'dashboard') {
      window.scrollTo({ top: 0, behavior: 'smooth' });
    } else {
      const element = document.getElementById(key);
      if (element) {
        const headerHeight = 64;
        const elementPosition = element.getBoundingClientRect().top;
        const offsetPosition = elementPosition + window.pageYOffset - headerHeight;

        window.scrollTo({
          top: offsetPosition,
          behavior: 'smooth'
        });
      }
    }
  };

  return (
    <header className={`top-header ${theme}`}>
      <div className="header-container">
        <div className="header-logo-section" onClick={() => handleNavClick('dashboard')}>
          <img 
            src="/julley-logo.jpeg" 
            alt="Julley Logo" 
            className="header-logo-image"
          />
          <div className="header-banner">
            <span className="banner-text">Julley Agentic Coding Studio</span>
          </div>
        </div>
        <nav className="header-nav">
          {navItems.map((item) => (
            <Tooltip key={item.key} title={item.label} placement="bottom">
              <button
                className={`nav-link ${activeSection === item.key ? 'active' : ''}`}
                onClick={() => handleNavClick(item.key)}
              >
                <span className="nav-link-icon">{item.icon}</span>
                <span className="nav-link-text">{item.label}</span>
              </button>
            </Tooltip>
          ))}
          <div className="nav-divider" />
          {externalLinks.map((link) => (
            <Tooltip key={link.key} title={link.label} placement="bottom">
              <a
                href={link.url}
                target="_blank"
                rel="noopener noreferrer"
                className="external-link"
              >
                <span className="nav-link-icon">{link.icon}</span>
                <span className="nav-link-text">{link.label}</span>
              </a>
            </Tooltip>
          ))}
          <div className="nav-divider" />
          <Tooltip title={theme === 'dark' ? 'Switch to Light Mode' : 'Switch to Dark Mode'} placement="bottom">
            <div className="theme-toggle">
              <Switch
                checked={theme === 'dark'}
                onChange={toggleTheme}
                checkedChildren={<MoonOutlined />}
                unCheckedChildren={<SunOutlined />}
                className="theme-switch"
              />
            </div>
          </Tooltip>
        </nav>
      </div>
    </header>
  );
}

