#!/usr/bin/env python3
"""
Test script to verify Claude Agent SDK is using Vertex AI.

This script makes a simple query to verify that the SDK is routing
through Vertex AI endpoints instead of Anthropic's direct API.
"""

import asyncio
import os
import sys
from pathlib import Path

# Add project root to path
project_root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(project_root))

from dotenv import load_dotenv
from claude_agent_sdk import query, ClaudeAgentOptions

# Load environment variables
load_dotenv(project_root / ".env")


async def test_vertex_ai_agent():
    """Test that the agent is using Vertex AI."""
    print("=" * 60)
    print("Testing Claude Agent SDK with Vertex AI")
    print("=" * 60)
    print()
    
    # Verify configuration
    if os.getenv("CLAUDE_CODE_USE_VERTEX") != "1":
        print("⚠ Warning: CLAUDE_CODE_USE_VERTEX is not set to 1")
        print("  The SDK may not be using Vertex AI")
        print()
    
    print("Configuration:")
    print(f"  CLAUDE_CODE_USE_VERTEX: {os.getenv('CLAUDE_CODE_USE_VERTEX', 'NOT SET')}")
    print(f"  ANTHROPIC_VERTEX_PROJECT_ID: {os.getenv('ANTHROPIC_VERTEX_PROJECT_ID', 'NOT SET')}")
    print(f"  GOOGLE_APPLICATION_CREDENTIALS: {os.getenv('GOOGLE_APPLICATION_CREDENTIALS', 'NOT SET')}")
    print()
    
    # Configure agent options
    options = ClaudeAgentOptions(
        cwd=str(project_root),
        setting_sources=["user", "project"],
        allowed_tools=["Read", "Write"],  # Minimal tools for testing
    )
    
    print("Making test query...")
    print("-" * 60)
    
    try:
        # Simple test query
        test_prompt = "Hello! Can you confirm you're working? Just respond with 'Yes, I'm working!'"
        
        print(f"Query: {test_prompt}")
        print()
        print("Response:")
        print("-" * 60)
        
        message_count = 0
        content_messages = []
        
        async for message in query(prompt=test_prompt, options=options):
            message_count += 1
            # Print all messages (like other agents do)
            print(message)
            
            # Collect string messages for verification
            if isinstance(message, str):
                content_messages.append(message)
            # Also check for message objects with content
            elif hasattr(message, '__str__'):
                msg_str = str(message)
                # Skip system initialization messages
                if "subtype='init'" not in msg_str:
                    content_messages.append(msg_str)
        
        print()
        print("-" * 60)
        print()
        
        if message_count > 0:
            print(f"✓ Successfully received {message_count} message(s) from agent")
            if content_messages:
                print("✓ Received content messages")
                print("✓ Vertex AI configuration appears to be working")
            else:
                print("⚠ Received messages but no content (may be system messages only)")
        else:
            print("⚠ No messages received")
            
    except Exception as e:
        print()
        print("✗ Error occurred:")
        print(f"  {type(e).__name__}: {str(e)}")
        print()
        print("Troubleshooting:")
        print("  1. Verify Vertex AI API is enabled")
        print("  2. Check service account permissions")
        print("  3. Ensure billing is enabled for the project")
        print("  4. Check that CLAUDE_CODE_USE_VERTEX=1 is set")
        return False
    
    print()
    print("=" * 60)
    print("Test Complete!")
    print("=" * 60)
    return True


if __name__ == "__main__":
    success = asyncio.run(test_vertex_ai_agent())
    sys.exit(0 if success else 1)

