#!/bin/bash

set -e

echo "🚀 Starting AWS infrastructure setup for t3.small deployment..."

# 1. Verify AWS CLI is installed and configured
echo "Verifying AWS CLI..."
if ! command -v aws &> /dev/null; then
    echo "❌ AWS CLI is not installed. Please install it first."
    exit 1
fi

aws --version
aws sts get-caller-identity

# 2. Set environment variables
export AWS_REGION="${AWS_REGION:-us-east-1}"
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export KEY_PAIR_NAME="${KEY_PAIR_NAME:-t3-small-keypair}"
export INSTANCE_NAME="${INSTANCE_NAME:-t3-small-docker-apps}"

echo "Account ID: $ACCOUNT_ID"
echo "Region: $AWS_REGION"
echo "Key Pair Name: $KEY_PAIR_NAME"
echo "Instance Name: $INSTANCE_NAME"

# 3. Create working directory
WORK_DIR="$(pwd)"
echo "Working directory: $WORK_DIR"

# 4. Create EC2 Key Pair
echo ""
echo "📝 Creating EC2 Key Pair..."
if aws ec2 describe-key-pairs --key-names "$KEY_PAIR_NAME" &>/dev/null; then
    echo "⚠️  Key pair $KEY_PAIR_NAME already exists. Skipping creation."
else
    aws ec2 create-key-pair \
        --key-name "$KEY_PAIR_NAME" \
        --query 'KeyMaterial' \
        --output text > "${KEY_PAIR_NAME}.pem"
    chmod 400 "${KEY_PAIR_NAME}.pem"
    echo "✅ Key pair created: ${KEY_PAIR_NAME}.pem"
fi

# 5. Get default VPC ID
echo ""
echo "🔍 Getting default VPC..."
VPC_ID=$(aws ec2 describe-vpcs \
    --filters "Name=is-default,Values=true" \
    --query 'Vpcs[0].VpcId' \
    --output text)

if [ "$VPC_ID" == "None" ] || [ -z "$VPC_ID" ]; then
    echo "❌ No default VPC found. Please create a VPC first."
    exit 1
fi

echo "Using VPC: $VPC_ID"

# 6. Create Security Group
echo ""
echo "🔒 Creating security group..."
SG_NAME="t3-small-docker-sg"

# Check if security group already exists
SG_ID=$(aws ec2 describe-security-groups \
    --filters "Name=group-name,Values=$SG_NAME" "Name=vpc-id,Values=$VPC_ID" \
    --query 'SecurityGroups[0].GroupId' \
    --output text 2>/dev/null)

if [ "$SG_ID" != "None" ] && [ ! -z "$SG_ID" ]; then
    echo "⚠️  Security group $SG_NAME already exists. Using existing: $SG_ID"
else
    SG_ID=$(aws ec2 create-security-group \
        --group-name "$SG_NAME" \
        --description "Security group for t3.small Docker deployment" \
        --vpc-id "$VPC_ID" \
        --query 'GroupId' \
        --output text)
    echo "✅ Security group created: $SG_ID"
fi

# 7. Add inbound rules
echo ""
echo "🔓 Configuring security group rules..."

# Check and add SSH rule
SSH_RULE=$(aws ec2 describe-security-groups \
    --group-ids "$SG_ID" \
    --query 'SecurityGroups[0].IpPermissions[?FromPort==`22`]' \
    --output text 2>/dev/null)

if [ -z "$SSH_RULE" ]; then
    aws ec2 authorize-security-group-ingress \
        --group-id "$SG_ID" \
        --protocol tcp \
        --port 22 \
        --cidr 0.0.0.0/0
    echo "✅ SSH rule added (port 22)"
else
    echo "⚠️  SSH rule already exists"
fi

# Check and add HTTP rule
HTTP_RULE=$(aws ec2 describe-security-groups \
    --group-ids "$SG_ID" \
    --query 'SecurityGroups[0].IpPermissions[?FromPort==`80`]' \
    --output text 2>/dev/null)

if [ -z "$HTTP_RULE" ]; then
    aws ec2 authorize-security-group-ingress \
        --group-id "$SG_ID" \
        --protocol tcp \
        --port 80 \
        --cidr 0.0.0.0/0
    echo "✅ HTTP rule added (port 80)"
else
    echo "⚠️  HTTP rule already exists"
fi

# Check and add HTTPS rule
HTTPS_RULE=$(aws ec2 describe-security-groups \
    --group-ids "$SG_ID" \
    --query 'SecurityGroups[0].IpPermissions[?FromPort==`443`]' \
    --output text 2>/dev/null)

if [ -z "$HTTPS_RULE" ]; then
    aws ec2 authorize-security-group-ingress \
        --group-id "$SG_ID" \
        --protocol tcp \
        --port 443 \
        --cidr 0.0.0.0/0
    echo "✅ HTTPS rule added (port 443)"
else
    echo "⚠️  HTTPS rule already exists"
fi

# 8. Get latest Amazon Linux 2 AMI ID
echo ""
echo "🖼️  Getting latest Amazon Linux 2 AMI..."
AMI_ID=$(aws ec2 describe-images \
    --owners amazon \
    --filters "Name=name,Values=amzn2-ami-hvm-*-x86_64-gp2" \
    --query 'Images | sort_by(@, &CreationDate) | [-1].ImageId' \
    --output text)

if [ "$AMI_ID" == "None" ] || [ -z "$AMI_ID" ]; then
    echo "❌ Could not find Amazon Linux 2 AMI"
    exit 1
fi

echo "Using AMI: $AMI_ID"

# 9. Prepare user data script
echo ""
echo "📄 Preparing user data script..."
USER_DATA_FILE="$WORK_DIR/../user-data/user-data.sh"
if [ ! -f "$USER_DATA_FILE" ]; then
    echo "❌ User data script not found at $USER_DATA_FILE"
    exit 1
fi

# 10. Launch EC2 Instance
echo ""
echo "🚀 Launching EC2 t3.small instance..."

# Check if instance with same name already exists
EXISTING_INSTANCE=$(aws ec2 describe-instances \
    --filters "Name=tag:Name,Values=$INSTANCE_NAME" "Name=instance-state-name,Values=running,pending,stopped" \
    --query 'Reservations[0].Instances[0].InstanceId' \
    --output text 2>/dev/null)

if [ "$EXISTING_INSTANCE" != "None" ] && [ ! -z "$EXISTING_INSTANCE" ]; then
    echo "⚠️  Instance with name $INSTANCE_NAME already exists: $EXISTING_INSTANCE"
    read -p "Do you want to terminate it and create a new one? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "Terminating existing instance..."
        aws ec2 terminate-instances --instance-ids "$EXISTING_INSTANCE"
        aws ec2 wait instance-terminated --instance-ids "$EXISTING_INSTANCE"
    else
        echo "Using existing instance: $EXISTING_INSTANCE"
        INSTANCE_ID="$EXISTING_INSTANCE"
    fi
fi

if [ -z "$INSTANCE_ID" ]; then
    INSTANCE_ID=$(aws ec2 run-instances \
        --image-id "$AMI_ID" \
        --count 1 \
        --instance-type t3.small \
        --key-name "$KEY_PAIR_NAME" \
        --security-group-ids "$SG_ID" \
        --user-data "file://$USER_DATA_FILE" \
        --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$INSTANCE_NAME}]" \
        --block-device-mappings '[{
            "DeviceName": "/dev/xvda",
            "Ebs": {
                "VolumeSize": 20,
                "VolumeType": "gp3",
                "DeleteOnTermination": true
            }
        }]' \
        --query 'Instances[0].InstanceId' \
        --output text)
    
    echo "✅ Instance launched: $INSTANCE_ID"
fi

# 11. Wait for instance to be running
echo ""
echo "⏳ Waiting for instance to be running..."
aws ec2 wait instance-running --instance-ids "$INSTANCE_ID"

# 12. Get public IP
PUBLIC_IP=$(aws ec2 describe-instances \
    --instance-ids "$INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].PublicIpAddress' \
    --output text)

echo "✅ Instance running at: $PUBLIC_IP"

# 13. Create CloudWatch Alarms
echo ""
echo "📊 Creating CloudWatch alarms..."

# High CPU alarm
aws cloudwatch put-metric-alarm \
    --alarm-name "t3-small-HighCPU-$INSTANCE_ID" \
    --alarm-description "High CPU utilization for t3.small instance" \
    --metric-name CPUUtilization \
    --namespace AWS/EC2 \
    --statistic Average \
    --period 300 \
    --threshold 70 \
    --comparison-operator GreaterThanThreshold \
    --dimensions Name=InstanceId,Value="$INSTANCE_ID" \
    --evaluation-periods 2 \
    --alarm-actions "" \
    2>/dev/null && echo "✅ High CPU alarm created" || echo "⚠️  High CPU alarm may already exist"

# Status check alarm
aws cloudwatch put-metric-alarm \
    --alarm-name "t3-small-StatusCheck-$INSTANCE_ID" \
    --alarm-description "EC2 instance status check failed" \
    --metric-name StatusCheckFailed \
    --namespace AWS/EC2 \
    --statistic Maximum \
    --period 300 \
    --threshold 1 \
    --comparison-operator GreaterThanOrEqualToThreshold \
    --dimensions Name=InstanceId,Value="$INSTANCE_ID" \
    --evaluation-periods 1 \
    --alarm-actions "" \
    2>/dev/null && echo "✅ Status check alarm created" || echo "⚠️  Status check alarm may already exist"

# 14. Save configuration
echo ""
echo "💾 Saving configuration..."
cat > "$WORK_DIR/deployment-config.env" << EOF
# AWS Deployment Configuration
# Generated on $(date)

export AWS_REGION="$AWS_REGION"
export ACCOUNT_ID="$ACCOUNT_ID"
export KEY_PAIR_NAME="$KEY_PAIR_NAME"
export INSTANCE_NAME="$INSTANCE_NAME"
export INSTANCE_ID="$INSTANCE_ID"
export PUBLIC_IP="$PUBLIC_IP"
export SG_ID="$SG_ID"
export VPC_ID="$VPC_ID"
export AMI_ID="$AMI_ID"
EOF

echo "✅ Configuration saved to: $WORK_DIR/deployment-config.env"

# 15. Display summary
echo ""
echo "═══════════════════════════════════════════════════════════"
echo "🎉 AWS Infrastructure Setup Complete!"
echo "═══════════════════════════════════════════════════════════"
echo ""
echo "📋 Summary:"
echo "   Instance ID: $INSTANCE_ID"
echo "   Public IP: $PUBLIC_IP"
echo "   Security Group: $SG_ID"
echo "   Key Pair: $KEY_PAIR_NAME.pem"
echo "   Region: $AWS_REGION"
echo ""
echo "🔗 Connection:"
echo "   ssh -i ${KEY_PAIR_NAME}.pem ec2-user@$PUBLIC_IP"
echo ""
echo "⏳ Next Steps:"
echo "   1. Wait 5 minutes for instance initialization"
echo "   2. Test SSH connection: ./connect.sh"
echo "   3. Copy files to instance: scp -i ${KEY_PAIR_NAME}.pem ..."
echo "   4. Run deployment: ./deploy.sh"
echo ""
echo "📄 Configuration saved to: deployment-config.env"
echo "   Source it with: source deployment-config.env"
echo ""

