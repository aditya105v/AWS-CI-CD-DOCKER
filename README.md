<div align="center">

<img src="https://img.shields.io/badge/Terraform-7B42BC?style=for-the-badge&logo=terraform&logoColor=white"/>
<img src="https://img.shields.io/badge/AWS-FF9900?style=for-the-badge&logo=amazonaws&logoColor=white"/>
<img src="https://img.shields.io/badge/GitLab_CI/CD-FC6D26?style=for-the-badge&logo=gitlab&logoColor=white"/>
<img src="https://img.shields.io/badge/Docker-2496ED?style=for-the-badge&logo=docker&logoColor=white"/>

# 🚀 AWS EC2 Docker Stack — Infrastructure as Code

**Automated deployment of a full observability stack on AWS using Terraform + GitLab CI/CD**

*One push to `main` → GitLab validates → plans → deploys → your stack is live on AWS.*

---

[🏁 Quick Start](#-quick-start) · [🏗️ Architecture](#️-architecture) · [📦 What's Deployed](#-whats-deployed) · [⚙️ Configuration](#️-configuration) · [🔁 Pipeline](#-cicd-pipeline) · [🌐 Accessing Services](#-accessing-services) · [🧹 Cleanup](#-cleanup)

</div>

---

## 📖 What Is This Project?

This project provisions a **complete cloud infrastructure on AWS** — fully automated — by just pushing code to GitLab. No clicking around in the AWS Console.

Here's what happens when you push:

```
You push code → GitLab validates → Shows you a plan → You click Deploy → AWS spins up everything
```

**Everything is created automatically:**
- A private network (VPC) with a public subnet
- A secure EC2 server (t2.micro — Free Tier eligible)
- Docker installed with 5 containers running (Nginx, Python, Prometheus, Grafana, Node Exporter)
- A static public IP so your server's address never changes

---

## 🏗️ Architecture

```
┌───────────────────────────────────────────────────────────┐
│                        AWS Cloud                          │
│                                                           │
│   ┌─────────────────── VPC (10.0.0.0/16) ──────────────┐  │ 
│   │                                                    │  │
│   │   ┌──────── Public Subnet (10.0.1.0/24) ────────┐  │  │
│   │   │                                             │  │  │
│   │   │   ┌─────────────────────────────────────┐   │  │  │
│   │   │   │         EC2  t2.micro               │   │  │  │
│   │   │   │         Amazon Linux 2023           │   │  │  │
│   │   │   │         10 GB encrypted gp3         │   │  │  │
│   │   │   │                                     │   │  │  │
│   │   │   │     Docker Containers               │   │  │  │
│   │   │   │  ├── nginx          :80             │   │  │  │
│   │   │   │  ├── python-app     :8080           │   │  │  │
│   │   │   │  ├── prometheus     :9090           │   │  │  │
│   │   │   │  ├── grafana        :3000           │   │  │  │
│   │   │   │  └── node-exporter  :9100           │   │  │  │
│   │   │   └─────────────────────────────────────┘   │  │  │
│   │   │                Elastic IP (static)          │  │  │
│   │   └─────────────────────────────────────────────┘  │  │
│   │                       Internet Gateway             │  │
│   └────────────────────────────────────────────────────┘  │
│                          ↕                                │
└─────────────────────────↕─────────────────────────────────┘
                           ↕
                     🌍 Internet
                    (You / Browser)
```

---

## 📦 What's Deployed

| Container | Purpose | Port |
|-----------|---------|------|
| **Nginx** | Web server — serves HTTP traffic | `80` |
| **Python** | App placeholder (Python 3.12 slim) | `8080` |
| **Prometheus** | Metrics collection & storage | `9090` |
| **Grafana** | Dashboards & visualization | `3000` |
| **Node Exporter** | Host CPU / memory / disk metrics | `9100` |

> All containers are on a shared Docker network and auto-start on server reboot via a systemd service.

---

## 📁 Project Structure

```
aws-docker-stack/
│
├── 📄 main.tf                 # All AWS resources (VPC, EC2, SG, IAM, EIP)
├── 📄 variables.tf            # Input variables with defaults
├── 📄 outputs.tf              # Prints URLs & SSH command after deploy
├── 📄 backend.tf              # Remote state config (S3 + DynamoDB)
├── 📄 userdata.sh             # Runs on EC2 first boot — installs Docker & starts containers
├── 📄 .gitlab-ci.yml          # GitLab pipeline definition
└── 📄 .gitignore              # Excludes secrets & local Terraform files
```

---

## ✅ Prerequisites

Before you begin, make sure you have these installed:

| Tool | Version | Check |
|------|---------|-------|
| [Terraform](https://developer.hashicorp.com/terraform/downloads) | ≥ 1.5 | `terraform -version` |
| [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html) | v2 | `aws --version` |
| [Git](https://git-scm.com/) | any | `git --version` |

You'll also need:
- ✔ An **AWS account** (free tier works)
- ✔ A **GitLab account** (free tier works)

---

## 🏁 Quick Start

### Step 1 — Clone the repo

```bash
git clone https://gitlab.com/YOUR_USERNAME/aws-docker-stack.git
cd aws-docker-stack
```

### Step 2 — Create S3 backend for Terraform state (one-time setup)

```bash
# Create S3 bucket (replace "your-name" with something unique)
aws s3api create-bucket \
  --bucket gitlab-tf-state-your-name \
  --region ap-south-1 \
  --create-bucket-configuration LocationConstraint=ap-south-1

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket gitlab-tf-state-your-name \
  --versioning-configuration Status=Enabled

# Create DynamoDB lock table
aws dynamodb create-table \
  --table-name gitlab-tf-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region ap-south-1
```

### Step 3 — Add secrets to GitLab

Go to **GitLab → Settings → CI/CD → Variables** and add:

| Variable | Description | Masked? |
|----------|-------------|---------|
| `AWS_ACCESS_KEY_ID` | Your IAM access key | ✅ Yes |
| `AWS_SECRET_ACCESS_KEY` | Your IAM secret key | ✅ Yes |
| `AWS_DEFAULT_REGION` | `ap-south-1` | No |
| `TF_VAR_public_key_material` | Contents of `~/.ssh/id_rsa.pub` | ✅ Yes |
| `TF_VAR_allowed_ssh_cidr` | Your IP + `/32` | No |
| `TF_STATE_BUCKET` | Your S3 bucket name | No |

> 💡 Find your public IP at [checkip.amazonaws.com](https://checkip.amazonaws.com)

### Step 4 — Push and deploy

```bash
git add .
git commit -m "feat: initial infrastructure"
git push origin main
```

Then in GitLab → **CI/CD → Pipelines** → click **▶ Play** on the `apply` job.

---

## ⚙️ Configuration

All settings live in `variables.tf`. The defaults work out of the box, but here's what you can change:

| Variable | Default | Description |
|----------|---------|-------------|
| `aws_region` | `ap-south-1` | AWS region (Mumbai) |
| `instance_type` | `t2.micro` | EC2 size |
| `vpc_cidr` | `10.0.0.0/16` | VPC IP range |
| `public_subnet_cidr` | `10.0.1.0/24` | Subnet IP range |
| `project` | `docker-stack` | Name prefix for all resources |

> ℹ️ You don't need a `terraform.tfvars` file — secrets are passed via GitLab CI/CD Variables automatically.

---

## 🔁 CI/CD Pipeline

Every push triggers this pipeline automatically:

```
┌──────────────┐    ┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│  ✅ validate  │───▶│  🔍  plan    │───▶│  🚀  apply   │───▶│ 💣  destroy  │
│              │    │              │    │              │    │              │
│ Checks HCL   │    │ Shows what   │    │ MANUAL ONLY  │    │ MANUAL ONLY  │
│ syntax &     │    │ will change  │    │ Deploys to   │    │ Tears down   │
│ formatting   │    │ (no changes  │    │ AWS on main  │    │ everything   │
│              │    │ applied yet) │    │ branch only  │    │              │
└──────────────┘    └──────────────┘    └──────────────┘    └──────────────┘
   Auto runs           Auto runs          Click ▶ Play        Click ▶ Play
   every push          every push         to trigger          to trigger
```

> 🔐 **Apply and Destroy are always manual** — so you're always in control of what goes to production.

---

## 🌐 Accessing Services

After a successful deploy, the pipeline output prints all your URLs:

```
Outputs:

public_ip      = "13.xx.xx.xx"
ssh_command    = "ssh -i ~/.ssh/id_rsa ec2-user@13.xx.xx.xx"
nginx_url      = "http://13.xx.xx.xx"
prometheus_url = "http://13.xx.xx.xx:9090"
grafana_url    = "http://13.xx.xx.xx:3000"
```

### Grafana — First Login

1. Open `http://<public_ip>:3000`
2. Username: `admin` · Password: `ChangeMe123!`
3. Go to **Dashboards → Import → Enter ID `1860`** for the Node Exporter Full dashboard

> Prometheus is already pre-wired as a datasource — no configuration needed.

### SSH into the server

```bash
ssh -i ~/.ssh/id_rsa ec2-user@<your_public_ip>

# Check all containers are running
docker ps

# View startup logs
cat /var/log/userdata.log
```

---

## 🔒 Security

| Feature | Status |
|---------|--------|
| IMDSv2 enforced (no metadata exposure) | ✅ Enabled |
| Root volume encrypted (AES-256) | ✅ Enabled |
| IAM role with least-privilege (SSM + CloudWatch) | ✅ Attached |
| SSH restricted to your IP only | ✅ Configured |
| No secrets stored in code | ✅ GitLab CI/CD Variables |

> ⚠️ For production: change the default Grafana password and restrict monitoring ports (`9090`, `3000`) to your IP in `TF_VAR_allowed_monitoring_cidr`.

---

## 🧹 Cleanup

To destroy **all AWS resources** and stop any charges:

**Option A — via GitLab (recommended):**

Go to **CI/CD → Pipelines → latest → click ▶ on the `destroy` job**

**Option B — from your local machine:**

```bash
terraform init
terraform destroy
```

After destroy, verify in the AWS Console:
- [ ] EC2 instance terminated
- [ ] Elastic IP released
- [ ] VPC deleted

> The S3 state bucket and DynamoDB table are kept — they're needed for future deployments.

---

## 🛠️ Tech Stack

<div align="center">

| Layer | Technology |
|-------|-----------|
| Cloud | AWS (EC2, VPC, S3, DynamoDB, IAM) |
| IaC | Terraform 1.7+ |
| CI/CD | GitLab Pipelines |
| OS | Amazon Linux 2023 |
| Containers | Docker + Docker Compose v2 |
| Web Server | Nginx (latest) |
| App Runtime | Python 3.12 slim |
| Monitoring | Prometheus + Grafana + Node Exporter |

</div>

---

## 🙋 FAQ

**Q: Will this cost me money?**
> t2.micro is free for 12 months under AWS Free Tier. The Elastic IP is ~$0.005/hr when the instance is stopped. Always destroy when not in use.

**Q: Can I change the region?**
> Yes — update `aws_region` in `variables.tf` or set `AWS_DEFAULT_REGION` in GitLab Variables. Make sure your S3 bucket is in the same region.

**Q: The containers haven't started yet after deploy?**
> The EC2 instance needs 3–5 minutes after Terraform finishes for the `userdata.sh` script to run. SSH in and check `cat /var/log/userdata.log`.

**Q: How do I add more Docker containers?**
> Edit `userdata.sh` — add your image to the `docker pull` section and add a new service block in the `docker-compose.yml` section of the same file.

---

<div align="center">

Made with ❤️ using Terraform + GitLab CI/CD + AWS

</div>
