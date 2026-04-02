# Module 0: Environment Setup — Deploying Infrastructure to AWS

This guide walks you through deploying the `infra/` Terraform configuration to your AWS account.

> **Automated setup available:** You can skip this entire module by running the setup script from the repo root:
>
> ```bash
> git clone https://github.com/chrislau-cdt/gitlab-kiro-integration.git && cd gitlab-kiro-integration && bash setup.sh
> ```
>
> The script automates all steps below — Terraform deploy, GitLab SSL, OIDC configuration, project creation, CI/CD variables, and initial code push. The only input required is a GitLab root password. Once complete, proceed directly to **Module 1**.

## What Gets Deployed

- VPC with public/private subnets across 2 AZs (CIDR `10.1.0.0/16`)
- Internet Gateway, NAT Gateway, route tables, VPC Flow Logs
- EKS cluster (Auto Mode + Fargate profiles, K8s 1.35) with ALB controller IRSA
- ECR repository for the hotel reservation app
- DynamoDB tables (`hotels`, `reservations`)
- GitLab CE self-hosted on EC2 (Docker-based)
- IAM roles: GitLab OIDC provider, CI runner role, EC2 instance profile

## Prerequisites

The lab EC2 instance comes pre-installed with AWS CLI, Terraform, kubectl, and eksctl. AWS credentials are provided via the instance's IAM role — no profile configuration is needed.

Verify the tools are available:

```bash
aws --version
terraform -version
kubectl version --client
eksctl version
aws sts get-caller-identity
```

> **Outside the lab:** You will need to install these tools manually and configure an AWS profile with admin-level permissions:
>
> ```bash
> aws configure --profile gitlab-kiro
> export AWS_PROFILE=gitlab-kiro
> ```
>
> Or add `profile = "gitlab-kiro"` to the `provider "aws"` block in `provider.tf`.

## A Note on Terraform State

This setup uses **local state** (`terraform.tfstate` stored on disk) for simplicity during the workshop.

> **Best practice for production:** Use a remote backend such as S3 with DynamoDB locking. This enables team collaboration, state locking to prevent concurrent modifications, and encrypted state storage. The commented-out S3 backend block in `provider.tf` shows the recommended configuration. To use it, create the S3 bucket and DynamoDB table first:
>
> ```bash
> # Create state bucket
> aws s3api create-bucket \
>   --bucket gitlab-kiro-terraform-state \
>   --region ap-southeast-1 \
>   --create-bucket-configuration LocationConstraint=ap-southeast-1
>
> aws s3api put-bucket-versioning \
>   --bucket gitlab-kiro-terraform-state \
>   --versioning-configuration Status=Enabled
>
> # Create lock table
> aws dynamodb create-table \
>   --table-name terraform-lock \
>   --attribute-definitions AttributeName=LockID,AttributeType=S \
>   --key-schema AttributeName=LockID,KeyType=HASH \
>   --billing-mode PAY_PER_REQUEST \
>   --region ap-southeast-1
> ```
>
> Then uncomment the `backend "s3"` block in `provider.tf` and run `terraform init`.

## Step 1: Create an EC2 Key Pair

Required for SSH access to the GitLab instance.

```bash
aws ec2 create-key-pair \
  --key-name my-gitlab-key \
  --query 'KeyMaterial' \
  --output text \
  --region ap-southeast-1 > my-gitlab-key.pem

chmod 400 my-gitlab-key.pem
```

## Step 2: Create Your `terraform.tfvars`

```bash
cd infra
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` and update these values for your environment:

| Variable               | What to change                                               |
| ---------------------- | ------------------------------------------------------------ |
| `gitlab_key_pair_name` | Must match the key pair name from Step 1                     |
| `gitlab_url`           | Your actual GitLab URL (after deploy, use the EC2 public IP) |
| `aws_region`           | Change if not using `ap-southeast-1`                         |
| `availability_zones`   | Must match your chosen region                                |

## Step 3: Initialize Terraform

```bash
cd infra
terraform init
```

This will initialize the local backend and download required providers.

## Step 4: Review the Plan

```bash
terraform plan -out=tfplan
```

Review the output carefully. You should see approximately:

- 1 VPC, 4 subnets, 1 IGW, 1 NAT GW, 2 route tables
- 1 EKS cluster with Fargate profiles
- 1 ECR repository
- 2 DynamoDB tables
- 1 EC2 instance (GitLab)
- Several IAM roles and policies
- VPC Flow Logs + CloudWatch log group

## Step 5: Apply

```bash
terraform apply tfplan
```

> EKS cluster creation takes ~10-15 minutes. Be patient.

## Step 6: Verify Outputs

After apply completes:

```bash
terraform output
```

Key outputs to note:

- `gitlab_public_ip` — access GitLab at `http://<ip>`
- `eks_cluster_name` — needed for kubectl config and CI variable
- `ecr_repository_url` — needed for Docker push in CI
- `gitlab_ci_role_arn` — needed for GitLab CI OIDC config (`AWS_ROLE_ARN`)
- `hotel_app_role_arn` — needed for app pod IRSA config (`APP_ROLE_ARN`)

## Step 7: Configure kubectl for EKS

```bash
aws eks update-kubeconfig \
  --name gitlab-kiro-eks \
  --region ap-southeast-1

kubectl get nodes
```

## Step 8: Access GitLab

1. Open `http://<gitlab_public_ip>` in your browser
2. GitLab takes a few minutes to boot on first launch
3. Get the initial root password:

   ```bash
   ssh -i my-gitlab-key.pem ec2-user@<gitlab_public_ip>
   sudo docker exec -it gitlab grep 'Password:' /etc/gitlab/initial_root_password
   ```

4. Log in as `root` with that password and change it immediately

## Step 9: Configure SSL on GitLab

The default Docker GitLab setup serves HTTP only. OIDC requires HTTPS, so you need to set up SSL first.

SSH into the EC2 instance and run:

```bash
ssh -i my-gitlab-key.pem -o ProxyCommand=none ec2-user@<gitlab_public_ip>
```

Then create a self-signed certificate and reconfigure GitLab:

```bash
sudo docker exec -it gitlab bash -c "
  mkdir -p /etc/gitlab/ssl
  openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/gitlab/ssl/<gitlab_public_ip>.key \
    -out /etc/gitlab/ssl/<gitlab_public_ip>.crt \
    -subj '/CN=<gitlab_public_ip>'
"

sudo docker exec -it gitlab bash -c "
  echo \"external_url 'https://<gitlab_public_ip>'\" >> /etc/gitlab/gitlab.rb
  echo \"nginx['ssl_certificate'] = '/etc/gitlab/ssl/<gitlab_public_ip>.crt'\" >> /etc/gitlab/gitlab.rb
  echo \"nginx['ssl_certificate_key'] = '/etc/gitlab/ssl/<gitlab_public_ip>.key'\" >> /etc/gitlab/gitlab.rb
"

sudo docker exec -it gitlab gitlab-ctl reconfigure
```

Replace `<gitlab_public_ip>` with your actual EC2 public IP. After reconfigure completes, GitLab will be accessible at `https://<gitlab_public_ip>` (your browser will warn about the self-signed cert — that's expected).

## Step 10: Update OIDC Configuration

After GitLab is running with HTTPS, update the OIDC thumbprint and URL:

1. Get your GitLab instance's actual URL (the EC2 public IP)

2. Update `terraform.tfvars`:

   ```hcl
   gitlab_url = "https://<gitlab_public_ip>"
   ```

3. Get the OIDC thumbprint (run this from your laptop):

   ```bash
   echo | openssl s_client -connect <gitlab_public_ip>:443 2>/dev/null | \
     openssl x509 -fingerprint -noout | \
     sed 's/://g' | awk -F= '{print tolower($2)}'
   ```

4. Update the `thumbprint_list` and `client_id_list` in `iam.tf`:

   ```hcl
   thumbprint_list = ["<fingerprint_from_step_3>"]
   client_id_list  = ["https://<gitlab_public_ip>"]
   ```

   Also update the OIDC condition in the `gitlab_ci` role's assume policy to match your GitLab URL.

5. Re-apply:

   ```bash
   terraform plan -out=tfplan
   terraform apply tfplan
   ```

## Step 11: Create GitLab Project and Push Code

With GitLab running and SSL configured, create the project and push the application code.

### 11a: Create the project

1. Log in to GitLab at `https://<gitlab_public_ip>`
2. Click **New project → Create blank project**
3. Set the project name to `gitlab-kiro-integration`
4. Set visibility to **Private**
5. Uncheck **Initialize repository with a README** (you have existing code)
6. Click **Create project**

### 11b: Add GitLab as a remote and push

```bash
# From the repo root on your laptop
git remote add gitlab https://<gitlab_public_ip>/root/gitlab-kiro-integration.git

# Push the main branch
git push gitlab main
```

You will be prompted for credentials — use `root` and the password you set in Step 8.

> If your browser warns about the self-signed certificate, you may also need to tell Git to skip SSL verification for this remote:
>
> ```bash
> git config --global http."https://<gitlab_public_ip>".sslVerify false
> ```

After pushing, navigate to the project in GitLab. You should see the repository contents.

## Step 12: Configure GitLab CI/CD Variables

The pipeline needs AWS credentials and config. Go to **Settings → CI/CD → Variables** and add the following:

| Variable | Value | Mask |
| --- | --- | --- |
| `AWS_ACCOUNT_ID` | Your 12-digit AWS account ID | Yes |
| `AWS_ROLE_ARN` | Output of `terraform output gitlab_ci_role_arn` | Yes |
| `APP_ROLE_ARN` | Output of `terraform output hotel_app_role_arn` | Yes |
| `EKS_CLUSTER_NAME` | Output of `terraform output eks_cluster_name` (e.g. `gitlab-kiro-eks`) | No |

Get all values at once:

```bash
cd infra
terraform output gitlab_ci_role_arn
terraform output hotel_app_role_arn
terraform output eks_cluster_name
```

Set each variable as **Masked** to prevent it from appearing in job logs.

## Step 13: Understand the Initial App State

The application code in `training-material/` is **intentionally flawed** for training purposes. When first deployed, you will observe the following known issues:

| Location | Flaw |
| --- | --- |
| `src/db/dynamodb.ts` | Hardcoded fake AWS credentials (`AKIAIOSFODNN7EXAMPLE`) |
| `src/index.ts` | No error handler or logger middleware |
| `src/routes/reservations.ts` | No input validation |
| `package.json` | Vulnerable `lodash@4.17.20` dependency |

Because the DynamoDB client is initialised with fake credentials, **API calls to `/hotels` and `/reservations` will return errors** even though the container starts successfully. This is expected — the flaws will be fixed progressively throughout Modules 1–6.

## Step 14: Trigger the Initial Pipeline

Push a commit to trigger the pipeline:

```bash
git push gitlab main
```

Navigate to **Build → Pipelines** in your GitLab project. You should see a pipeline start automatically.

### Pipeline stages

```
security-scan → test → build → image-scan → deploy
```

The pipeline will:

1. Run Trivy and Checkov security scans (will find issues — expected)
2. Build the Docker image with Kaniko
3. Scan the built image with Trivy
4. Push the image to ECR
5. Deploy to EKS via `app:deploy-eks`

For the Terraform track, `tf:plan` runs automatically but `tf:apply` requires a **manual approval**. Once `tf:plan` finishes, click the **Play** button next to `tf:apply` to apply any infrastructure changes.

## Step 15: Verify the Initial Deployment

Once `app:deploy-eks` completes, check that the pods are running:

```bash
aws eks update-kubeconfig --name gitlab-kiro-eks --region ap-southeast-1

kubectl get pods -n hotel-app
# Expected: 2 pods in Running state

kubectl get svc hotel-reservation-app -n hotel-app
# Note the EXTERNAL-IP (wait 1–3 min if it shows <pending>)
```

Test the API:

```bash
LB=<EXTERNAL-IP from above>

# Health check — should return 200
curl http://$LB/
# {"message":"Hotel Reservation API","version":"1.0.0"}

# Hotels endpoint — will FAIL with an error (expected — hardcoded credentials)
curl http://$LB/hotels
# Error response or 500
```

The health check passes because it doesn't touch DynamoDB. The `/hotels` endpoint fails because `dynamodb.ts` uses the fake key `AKIAIOSFODNN7EXAMPLE` instead of the IAM role injected by IRSA.

**This broken state is the starting point for the training.** Modules 1–6 will identify and fix each flaw. After Module 6, the same endpoint will return live hotel data from DynamoDB.

## Important Security Notes

- The GitLab security group opens ports 22, 80, 443 to `0.0.0.0/0`. For production, restrict these to your IP range.
- The EKS public endpoint is open to `0.0.0.0/0`. Consider restricting `cluster_endpoint_public_access_cidrs` in `eks.tf`.
- The OIDC thumbprint in `iam.tf` is a placeholder — you must update it after GitLab is running with SSL (Step 10).
- The `client_id_list` in the OIDC provider is hardcoded to `https://gitlab.example.com` — update it to match your actual GitLab URL.
- With local state, your `terraform.tfstate` file contains sensitive data. Add it to `.gitignore` and do not commit it.

## Teardown

Delete the Kubernetes resources first (otherwise the LoadBalancer will block VPC deletion):

```bash
kubectl delete namespace hotel-app
```

Then destroy all AWS infrastructure:

```bash
cd infra
terraform destroy
```
