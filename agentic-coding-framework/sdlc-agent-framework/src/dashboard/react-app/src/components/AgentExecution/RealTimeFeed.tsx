import { Card, Statistic, Row, Col, Tag, Alert } from 'antd';
import { useWebSocket } from '../../hooks/useWebSocket';
import { ExecutionLog } from './ExecutionLog';
import { WifiOutlined, DisconnectOutlined } from '@ant-design/icons';
import { useEffect, useState } from 'react';
import type { ExecutionEvent } from '../../types';
import './RealTimeFeed.css';

export function RealTimeFeed() {
  const { events, isConnected, error } = useWebSocket();
  const [recentEvents, setRecentEvents] = useState<ExecutionEvent[]>([]);

  useEffect(() => {
    setRecentEvents(events.slice(0, 100));
  }, [events]);

  const stats = {
    total: events.length,
    success: events.filter((e) => e.status === 'success').length,
    errors: events.filter((e) => e.status === 'error').length,
    avgDuration: events.length > 0
      ? Math.round(
          events
            .filter((e) => e.duration_ms)
            .reduce((sum, e) => sum + (e.duration_ms || 0), 0) /
            events.filter((e) => e.duration_ms).length
        )
      : 0,
  };

  const statCards = [
    {
      title: 'Total Events',
      value: stats.total,
      color: '#6366f1',
      icon: '📊',
      delay: 0,
    },
    {
      title: 'Successful',
      value: stats.success,
      color: '#10b981',
      icon: '✅',
      delay: 0.1,
    },
    {
      title: 'Errors',
      value: stats.errors,
      color: '#ef4444',
      icon: '❌',
      delay: 0.2,
    },
    {
      title: 'Avg Duration',
      value: stats.avgDuration,
      suffix: 'ms',
      color: '#8b5cf6',
      icon: '⏱️',
      delay: 0.3,
    },
  ];

  return (
    <div className="realtime-feed">
      <Card className="dashboard-header-card">
        <div className="dashboard-header">
          <div className="header-content">
            <h1 className="dashboard-title">Agent Execution Dashboard</h1>
            <p className="dashboard-subtitle">Real-time monitoring of agent activities</p>
          </div>
          <div className="connection-status">
            {isConnected ? (
              <Tag 
                icon={<WifiOutlined />} 
                color="success"
                className="status-tag connected"
              >
                Connected
              </Tag>
            ) : (
              <Tag 
                icon={<DisconnectOutlined />} 
                color="error"
                className="status-tag disconnected"
              >
                Disconnected
              </Tag>
            )}
          </div>
        </div>

        {error && (
          <Alert
            title="Connection Error"
            description={error.message}
            type="error"
            closable
            className="error-alert"
            style={{ marginBottom: '24px', animation: 'slideUp 0.4s ease-out' }}
          />
        )}

        <Row gutter={[16, 16]} className="stats-row">
          {statCards.map((stat) => (
            <Col xs={24} sm={12} md={6} key={stat.title}>
              <Card 
                className="stat-card"
                style={{ 
                  animationDelay: `${stat.delay}s`,
                  borderLeft: `3px solid ${stat.color}`,
                }}
              >
                <div className="stat-icon" style={{ color: stat.color }}>
                  {stat.icon}
                </div>
                <Statistic
                  title={stat.title}
                  value={stat.value}
                  suffix={stat.suffix}
                  styles={{ 
                    content: { 
                      color: stat.color,
                      fontSize: '28px',
                      fontWeight: 600,
                    }
                  }}
                  className="statistic-animated"
                />
              </Card>
            </Col>
          ))}
        </Row>
      </Card>

      <Card 
        title={<span className="card-title">Execution Log</span>}
        className="execution-log-card"
        style={{ animationDelay: '0.4s' }}
      >
        <ExecutionLog events={recentEvents} />
      </Card>
    </div>
  );
}

