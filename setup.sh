#!/bin/bash
set -euo pipefail

# ─── Colors ──────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info()  { echo -e "${GREEN}[✓]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
err()   { echo -e "${RED}[✗]${NC} $1"; exit 1; }
step()  { echo -e "\n${GREEN}── $1 ──${NC}"; }

WORK_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$WORK_DIR"

# ─── Pre-flight checks ──────────────────────────────────────────────────────
step "Pre-flight checks"

for cmd in aws terraform kubectl git jq openssl ssh curl; do
  command -v "$cmd" &>/dev/null || err "$cmd not found"
done
info "All tools installed"

# Detect region: CLI config → EC2 metadata → prompt
AWS_REGION=$(aws configure get region 2>/dev/null || true)
if [ -z "$AWS_REGION" ]; then
  AWS_REGION=$(curl -sf --max-time 2 http://169.254.169.254/latest/meta-data/placement/region 2>/dev/null || true)
fi
if [ -z "$AWS_REGION" ]; then
  read -rp "Enter AWS region [us-west-2]: " AWS_REGION
  AWS_REGION=${AWS_REGION:-us-west-2}
fi
export AWS_DEFAULT_REGION="$AWS_REGION"
info "Region: $AWS_REGION"

aws sts get-caller-identity &>/dev/null || err "AWS credentials not configured"
info "AWS credentials valid"

# Verify repo structure
[ -d "$WORK_DIR/infra" ] || err "Run this script from the repo root (infra/ not found)"

# ─── User input ──────────────────────────────────────────────────────────────
step "Configuration"

read -rsp "Enter a password for GitLab root user (min 8 chars): " GITLAB_ROOT_PASSWORD
echo ""
[ ${#GITLAB_ROOT_PASSWORD} -ge 8 ] || err "Password must be at least 8 characters"
info "GitLab root password set"

# ─── Create key pair ─────────────────────────────────────────────────────────
step "Creating EC2 key pair"

KEY_NAME="gitlab-kiro-key"
if aws ec2 describe-key-pairs --key-names "$KEY_NAME" &>/dev/null; then
  warn "Key pair $KEY_NAME already exists, skipping"
else
  aws ec2 create-key-pair \
    --key-name "$KEY_NAME" \
    --query 'KeyMaterial' \
    --output text > "${WORK_DIR}/${KEY_NAME}.pem"
  chmod 400 "${WORK_DIR}/${KEY_NAME}.pem"
  info "Key pair created: ${KEY_NAME}.pem"
fi

# ─── Generate terraform.tfvars ───────────────────────────────────────────────
step "Generating terraform.tfvars"

AZS=$(aws ec2 describe-availability-zones --query 'AvailabilityZones[:2].ZoneName' --output json)
AZ1=$(echo "$AZS" | jq -r '.[0]')
AZ2=$(echo "$AZS" | jq -r '.[1]')

cat > infra/terraform.tfvars <<EOF
aws_region           = "$AWS_REGION"
project_name         = "gitlab-kiro"
environment          = "dev"
vpc_cidr             = "10.1.0.0/16"
availability_zones   = ["$AZ1", "$AZ2"]
public_subnet_cidrs  = ["10.1.1.0/24", "10.1.2.0/24"]
private_subnet_cidrs = ["10.1.3.0/24", "10.1.4.0/24"]
gitlab_instance_type = "t3.large"
gitlab_key_pair_name = "$KEY_NAME"
gitlab_volume_size   = 50
eks_cluster_version  = "1.35"
gitlab_url           = "https://gitlab.example.com"
EOF
info "terraform.tfvars generated"

# ─── Terraform ───────────────────────────────────────────────────────────────
step "Running Terraform (this takes ~15 minutes)"

cd infra
terraform init -input=false
terraform plan -out=tfplan -input=false
terraform apply -auto-approve tfplan
cd "$WORK_DIR"
info "Infrastructure deployed"

# ─── Capture outputs ─────────────────────────────────────────────────────────
step "Capturing Terraform outputs"

GITLAB_IP=$(cd infra && terraform output -raw gitlab_public_ip)
EKS_CLUSTER=$(cd infra && terraform output -raw eks_cluster_name)
ECR_URL=$(cd infra && terraform output -raw ecr_repository_url)
CI_ROLE_ARN=$(cd infra && terraform output -raw gitlab_ci_role_arn)
APP_ROLE_ARN=$(cd infra && terraform output -raw hotel_app_role_arn)
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

info "GitLab IP:      $GITLAB_IP"
info "EKS Cluster:    $EKS_CLUSTER"
info "ECR URL:        $ECR_URL"
info "CI Role ARN:    $CI_ROLE_ARN"
info "App Role ARN:   $APP_ROLE_ARN"

# ─── Configure kubectl ───────────────────────────────────────────────────────
step "Configuring kubectl"

aws eks update-kubeconfig --name "$EKS_CLUSTER" --region "$AWS_REGION"
info "kubectl configured for $EKS_CLUSTER"

# ─── Wait for GitLab ─────────────────────────────────────────────────────────
step "Waiting for GitLab to boot (this takes 3-5 minutes)"

for i in $(seq 1 60); do
  if curl -sk --max-time 5 "http://${GITLAB_IP}/-/readiness" &>/dev/null; then
    info "GitLab is up"
    break
  fi
  [ "$i" -eq 60 ] && err "GitLab did not become ready in time"
  printf "."
  sleep 10
done

# ─── Configure SSL ───────────────────────────────────────────────────────────
step "Configuring SSL on GitLab"

SSH_OPTS="-i ${WORK_DIR}/${KEY_NAME}.pem -o StrictHostKeyChecking=no -o ConnectTimeout=10"

ssh $SSH_OPTS ec2-user@"$GITLAB_IP" bash <<REMOTE_SSL
  sudo docker exec gitlab bash -c "
    mkdir -p /etc/gitlab/ssl
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
      -keyout /etc/gitlab/ssl/${GITLAB_IP}.key \
      -out /etc/gitlab/ssl/${GITLAB_IP}.crt \
      -subj '/CN=${GITLAB_IP}' 2>/dev/null
  "
  sudo docker exec gitlab bash -c "
    sed -i '/^external_url/d' /etc/gitlab/gitlab.rb
    sed -i '/nginx..ssl_certificate/d' /etc/gitlab/gitlab.rb
    echo \"external_url 'https://${GITLAB_IP}'\" >> /etc/gitlab/gitlab.rb
    echo \"nginx['ssl_certificate'] = '/etc/gitlab/ssl/${GITLAB_IP}.crt'\" >> /etc/gitlab/gitlab.rb
    echo \"nginx['ssl_certificate_key'] = '/etc/gitlab/ssl/${GITLAB_IP}.key'\" >> /etc/gitlab/gitlab.rb
  "
  sudo docker exec gitlab gitlab-ctl reconfigure >/dev/null 2>&1
REMOTE_SSL
info "SSL configured"

# ─── Set GitLab root password ────────────────────────────────────────────────
step "Setting GitLab root password"

PASSWORD_SET=false
for attempt in 1 2 3; do
  ESCAPED_PASSWORD=$(printf '%s' "$GITLAB_ROOT_PASSWORD" | sed "s/'/\\\\'/g")

  RESULT=$(ssh $SSH_OPTS ec2-user@"$GITLAB_IP" bash <<REMOTE_PASS 2>&1
    sudo docker exec gitlab gitlab-rails runner "
      user = User.find_by(username: 'root')
      user.password = '${ESCAPED_PASSWORD}'
      user.password_confirmation = '${ESCAPED_PASSWORD}'
      user.save!
    "
REMOTE_PASS
  )

  if [ $? -eq 0 ]; then
    PASSWORD_SET=true
    info "Root password set"
    break
  else
    warn "Password rejected by GitLab (attempt $attempt/3)"
    if [ "$attempt" -lt 3 ]; then
      echo "  GitLab requires a strong password (avoid common words like 'password')."
      read -rsp "  Enter a different password (min 8 chars): " GITLAB_ROOT_PASSWORD
      echo ""
      if [ ${#GITLAB_ROOT_PASSWORD} -lt 8 ]; then
        warn "Password too short, try again"
        continue
      fi
    fi
  fi
done

if [ "$PASSWORD_SET" != "true" ]; then
  err "Failed to set GitLab password after 3 attempts. You can reset it manually later:
  ssh -i ${KEY_NAME}.pem ec2-user@${GITLAB_IP}
  sudo docker exec gitlab gitlab-rails runner \"user = User.find_by(username: 'root'); user.password = 'YourNewPass123'; user.password_confirmation = 'YourNewPass123'; user.save!\""
fi

# Wait for HTTPS
for i in $(seq 1 30); do
  curl -sk --max-time 5 "https://${GITLAB_IP}/-/readiness" &>/dev/null && break
  sleep 5
done

# ─── Update OIDC ─────────────────────────────────────────────────────────────
step "Updating OIDC configuration"

THUMBPRINT=$(echo | openssl s_client -connect "${GITLAB_IP}:443" 2>/dev/null | \
  openssl x509 -fingerprint -noout 2>/dev/null | \
  sed 's/://g' | awk -F= '{print tolower($2)}')

[ -n "$THUMBPRINT" ] || err "Failed to get SSL thumbprint"

sed -i "s|thumbprint_list = \[\"[^\"]*\"\]|thumbprint_list = [\"${THUMBPRINT}\"]|" infra/iam.tf
sed -i "s|client_id_list  = \[\"https://gitlab.example.com\"\]|client_id_list  = [\"https://${GITLAB_IP}\"]|" infra/iam.tf
# Update OIDC audience in assume role policy and CI jobs
sed -i "s|\"https://gitlab.example.com\"|\"https://${GITLAB_IP}\"|g" infra/iam.tf
sed -i "s|gitlab_url.*=.*|gitlab_url           = \"https://${GITLAB_IP}\"|" infra/terraform.tfvars

cd infra
terraform plan -out=tfplan -input=false
terraform apply -auto-approve tfplan
cd "$WORK_DIR"
info "OIDC updated (thumbprint: ${THUMBPRINT:0:12}...)"

# ─── Create GitLab project ───────────────────────────────────────────────────
step "Creating GitLab project and configuring CI/CD"

TOKEN=$(ssh $SSH_OPTS ec2-user@"$GITLAB_IP" bash <<'REMOTE_TOKEN'
  sudo docker exec gitlab gitlab-rails runner "
    user = User.find_by(username: 'root')
    token = user.personal_access_tokens.create!(
      name: 'setup-script',
      scopes: ['api', 'write_repository'],
      expires_at: 1.day.from_now
    )
    puts token.token
  " 2>/dev/null
REMOTE_TOKEN
)
TOKEN=$(echo "$TOKEN" | tail -1 | tr -d '\r\n')
[ -n "$TOKEN" ] || err "Failed to create GitLab API token"
info "API token created"

curl -sk --fail -X POST "https://${GITLAB_IP}/api/v4/projects" \
  -H "PRIVATE-TOKEN: ${TOKEN}" \
  -d "name=gitlab-kiro-integration&visibility=private&initialize_with_readme=false" >/dev/null
info "Project created"

PROJECT_ID=$(curl -sk "https://${GITLAB_IP}/api/v4/projects?search=gitlab-kiro-integration" \
  -H "PRIVATE-TOKEN: ${TOKEN}" | jq '.[0].id')

declare -A VARS=(
  [AWS_ACCOUNT_ID]="$AWS_ACCOUNT_ID"
  [AWS_ROLE_ARN]="$CI_ROLE_ARN"
  [APP_ROLE_ARN]="$APP_ROLE_ARN"
  [EKS_CLUSTER_NAME]="$EKS_CLUSTER"
)
for key in "${!VARS[@]}"; do
  curl -sk --fail -X POST "https://${GITLAB_IP}/api/v4/projects/${PROJECT_ID}/variables" \
    -H "PRIVATE-TOKEN: ${TOKEN}" \
    -d "key=${key}&value=${VARS[$key]}&masked=true" >/dev/null
  info "Set CI/CD variable: $key"
done

# ─── Push code ────────────────────────────────────────────────────────────────
step "Pushing code to GitLab"

git config http."https://${GITLAB_IP}".sslVerify false
git remote remove gitlab 2>/dev/null || true
git remote add gitlab "https://root:${TOKEN}@${GITLAB_IP}/root/gitlab-kiro-integration.git"
git push gitlab main 2>&1 | tail -3
info "Code pushed — pipeline triggered"

# ─── Done ─────────────────────────────────────────────────────────────────────
cat <<SUMMARY

════════════════════════════════════════════════════════════════
$(echo -e "${GREEN}  Setup complete! ✅${NC}")
════════════════════════════════════════════════════════════════

  GitLab URL:     https://${GITLAB_IP}
  Username:       root
  Password:       (the one you entered)

  EKS Cluster:    $EKS_CLUSTER
  ECR Repo:       $ECR_URL
  CI Role ARN:    $CI_ROLE_ARN
  App Role ARN:   $APP_ROLE_ARN

  SSH Key:        ${WORK_DIR}/${KEY_NAME}.pem
  SSH to GitLab:  ssh -i ${KEY_NAME}.pem ec2-user@${GITLAB_IP}

  Pipeline:       https://${GITLAB_IP}/root/gitlab-kiro-integration/-/pipelines

  You can now proceed to Module 1: Kiro Pre-Push Hooks
════════════════════════════════════════════════════════════════
SUMMARY
