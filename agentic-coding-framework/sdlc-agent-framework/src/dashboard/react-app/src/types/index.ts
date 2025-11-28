export interface ExecutionEvent {
  timestamp: string;
  session_id: string;
  hook_event: string;
  tool_name?: string;
  agent_name?: string;
  phase?: string;
  status: 'success' | 'error';
  duration_ms?: number;
}

export interface WebSocketMessage {
  type: 'initial_data' | 'new_execution';
  executions?: ExecutionEvent[];
  data?: ExecutionEvent;
}

export interface Agent {
  name: string;
  status: 'idle' | 'running' | 'completed' | 'error';
  lastExecution?: ExecutionEvent;
}

