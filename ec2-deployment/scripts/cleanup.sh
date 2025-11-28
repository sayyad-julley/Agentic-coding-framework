#!/bin/bash

set -e

echo "🧹 Starting cleanup process..."

# Load configuration if available
if [ -f "deployment-config.env" ]; then
    source deployment-config.env
fi

# Check if required variables are set
if [ -z "$INSTANCE_ID" ] || [ -z "$SG_ID" ] || [ -z "$KEY_PAIR_NAME" ]; then
    echo "❌ Error: INSTANCE_ID, SG_ID, and KEY_PAIR_NAME must be set"
    echo ""
    echo "Either:"
    echo "  1. Source deployment-config.env: source deployment-config.env"
    echo "  2. Or set environment variables manually"
    exit 1
fi

# Confirm deletion
echo "⚠️  WARNING: This will delete the following AWS resources:"
echo "   - EC2 Instance: $INSTANCE_ID"
echo "   - Security Group: $SG_ID"
echo "   - Key Pair: $KEY_PAIR_NAME"
echo "   - CloudWatch Alarms"
echo ""
read -p "Are you sure you want to proceed? (type 'yes' to confirm): " -r
echo

if [ "$REPLY" != "yes" ]; then
    echo "Cleanup cancelled."
    exit 0
fi

# Terminate EC2 instance
if [ ! -z "$INSTANCE_ID" ] && [ "$INSTANCE_ID" != "None" ]; then
    echo "🛑 Terminating EC2 instance: $INSTANCE_ID"
    aws ec2 terminate-instances --instance-ids "$INSTANCE_ID" 2>/dev/null || {
        echo "⚠️  Instance may already be terminated or not found"
    }
    
    echo "⏳ Waiting for instance to terminate..."
    aws ec2 wait instance-terminated --instance-ids "$INSTANCE_ID" 2>/dev/null || {
        echo "⚠️  Instance termination may have already completed"
    }
    echo "✅ Instance terminated"
else
    echo "⚠️  No instance ID found. Skipping instance termination."
fi

# Delete CloudWatch alarms
echo ""
echo "📊 Deleting CloudWatch alarms..."
if [ ! -z "$INSTANCE_ID" ] && [ "$INSTANCE_ID" != "None" ]; then
    aws cloudwatch delete-alarms \
        --alarm-names "t3-small-HighCPU-$INSTANCE_ID" "t3-small-StatusCheck-$INSTANCE_ID" \
        2>/dev/null && echo "✅ CloudWatch alarms deleted" || echo "⚠️  Alarms may not exist"
fi

# Delete security group
if [ ! -z "$SG_ID" ] && [ "$SG_ID" != "None" ]; then
    echo ""
    echo "🔒 Deleting security group: $SG_ID"
    # First, remove all ingress rules
    aws ec2 describe-security-groups --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions' --output json > /tmp/sg-rules.json 2>/dev/null || true
    
    if [ -f /tmp/sg-rules.json ] && [ -s /tmp/sg-rules.json ]; then
        aws ec2 revoke-security-group-ingress --group-id "$SG_ID" --ip-permissions file:///tmp/sg-rules.json 2>/dev/null || true
        rm -f /tmp/sg-rules.json
    fi
    
    # Delete the security group
    aws ec2 delete-security-group --group-id "$SG_ID" 2>/dev/null && echo "✅ Security group deleted" || {
        echo "⚠️  Security group may not exist or has dependencies"
    }
else
    echo "⚠️  No security group ID found. Skipping security group deletion."
fi

# Delete key pair
if [ ! -z "$KEY_PAIR_NAME" ]; then
    echo ""
    echo "🔑 Deleting key pair: $KEY_PAIR_NAME"
    aws ec2 delete-key-pair --key-name "$KEY_PAIR_NAME" 2>/dev/null && echo "✅ Key pair deleted" || {
        echo "⚠️  Key pair may not exist"
    }
    
    # Delete local key file
    if [ -f "${KEY_PAIR_NAME}.pem" ]; then
        read -p "Delete local key file ${KEY_PAIR_NAME}.pem? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            rm -f "${KEY_PAIR_NAME}.pem"
            echo "✅ Local key file deleted"
        fi
    fi
else
    echo "⚠️  No key pair name found. Skipping key pair deletion."
fi

# Clean up local files
echo ""
read -p "Delete local deployment-config.env file? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    rm -f deployment-config.env
    echo "✅ Configuration file deleted"
fi

echo ""
echo "🧹 Cleanup completed!"
echo ""
echo "Note: EBS volumes attached to the instance will be automatically deleted"
echo "      if DeleteOnTermination was set to true during instance creation."

