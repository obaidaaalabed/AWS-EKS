# EKS Learning Project

A hands-on learning project for Amazon Elastic Kubernetes Service (EKS), covering cluster creation, workload deployment, IAM/RBAC integration, and auto-scaling.

---

## Project Structure

```
eks-learning-project/
├── cluster/
│   └── cluster.yaml          # eksctl cluster definition
├── manifests/
│   ├── nginx/
│   │   ├── deployment.yaml   # Nginx Deployment (2 replicas)
│   │   └── service.yaml      # LoadBalancer Service → AWS ELB
│   └── hpa/
│       └── hpa.yaml          # Horizontal Pod Autoscaler
├── scripts/
│   ├── setup-cluster.sh      # Create cluster
│   ├── deploy-nginx.sh       # Deploy nginx and wait for ELB
│   ├── add-iam-user.sh       # Map IAM user → Kubernetes RBAC
│   └── cleanup.sh            # Delete everything (avoid charges)
└── .gitignore
```

---

## Configuration

> **Change these values before running any command.**
> All commands in this README use these names — update them once here and apply everywhere.

| Variable | Default value | What it is |
|---|---|---|
| `CLUSTER_NAME` | `eks-learning` | Name of your EKS cluster |
| `REGION` | `us-east-1` | AWS region |
| `NODE_TYPE` | `t3.medium` | EC2 instance type for worker nodes |
| `NODE_COUNT` | `2` | Initial number of worker nodes |
| `NODEGROUP_NAME` | `workers` | Name of the managed node group |

To apply your custom names, edit:
- `cluster/cluster.yaml` — update `metadata.name`, `region`, `instanceType`, etc.
- `scripts/*.sh` — update the variables at the top of each script.

---

## Prerequisites

Install the following tools before starting:

```bash
# 1. AWS CLI
aws configure    # set Access Key, Secret Key, Region

# 2. eksctl
brew install eksctl      # macOS
# Linux:
curl --silent --location "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_$(uname -s)_amd64.tar.gz" | tar xz -C /tmp
sudo mv /tmp/eksctl /usr/local/bin

# 3. kubectl
brew install kubectl     # macOS
# Linux: https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/

# 4. (optional) kubectx — easier context switching
brew install kubectx

# Verify everything
aws sts get-caller-identity
eksctl version
kubectl version --client
```

---

## Phase 1 — Create the Cluster

### Option A: Using the YAML file (recommended)

```bash
# Edit cluster/cluster.yaml first if you want custom names
eksctl create cluster -f cluster/cluster.yaml
```

### Option B: Direct command

```bash
# Replace values as needed before running
eksctl create cluster \
  --name eks-learning \        # change to your preferred cluster name
  --region us-east-1 \         # change to your preferred region
  --nodegroup-name workers \   # change to your preferred nodegroup name
  --node-type t3.medium \      # change instance type as needed
  --nodes 2 \                  # initial node count
  --nodes-min 1 \
  --nodes-max 3 \
  --managed
```

After creation (~15 min), verify:

```bash
kubectl get nodes
kubectl get pods -A
kubectl cluster-info
```

> **What you learn:** EKS manages the Control Plane (API server, etcd, scheduler). You only manage Worker Nodes.

---

## Phase 2 — Understanding kubeconfig and Contexts

Your `~/.kube/config` holds all cluster credentials and contexts. `eksctl` updates it automatically after cluster creation.

```bash
kubectl config get-contexts        # list all contexts
kubectl config current-context     # which cluster is active right now
```

### Switching between clusters

```bash
# Option A: kubectl native
kubectl config use-context eks-learning   # switch to your cluster (use your cluster name)
kubectl config use-context -              # switch back to previous

# Option B: kubectx (easier)
kubectx                            # list all contexts
kubectx eks-learning               # switch (use your cluster name)
kubectx -                          # switch back (like cd -)
```

### Add your cluster to kubeconfig manually

```bash
# Option A: Using eksctl
eksctl utils write-kubeconfig \
  --cluster eks-learning \         # replace with your cluster name
  --region us-east-1               # replace with your region

# Option B: Using AWS CLI
aws eks update-kubeconfig \
  --name eks-learning \            # replace with your cluster name
  --region us-east-1 \             # replace with your region
  --alias eks-learning             # optional: friendly name for the context
```

> **Important:** Always confirm which context is active before running any `kubectl` command, especially if you have a work cluster configured alongside.

---

## Phase 3 — Deploy Nginx

### Option A: Using manifest files

```bash
kubectl apply -f manifests/nginx/deployment.yaml
kubectl apply -f manifests/nginx/service.yaml
```

### Option B: Direct commands (no files needed)

```bash
# Create the deployment
kubectl create deployment nginx-demo \   # change name as you like
  --image=nginx:1.25 \
  --replicas=2

# Expose it as a LoadBalancer
kubectl expose deployment nginx-demo \
  --port=80 \
  --type=LoadBalancer \
  --name=nginx-service             # change name as you like
```

Watch what happens:

```bash
kubectl get pods -w                      # watch pods start
kubectl get svc nginx-service -w         # wait for EXTERNAL-IP (1-2 min)
kubectl describe svc nginx-service       # see ELB details
```

> **What you learn:** When you create a `Service` of type `LoadBalancer`, EKS automatically provisions an AWS Elastic Load Balancer — no manual AWS configuration needed.

### Test Self-Healing

```bash
# Delete a pod — Kubernetes recreates it immediately
kubectl get pods
kubectl delete pod <pod-name>
kubectl get pods -w
```

---

## Phase 4 — IAM Identity Mapping

EKS uses two separate permission systems that must be linked:

```
AWS IAM  →  aws-auth ConfigMap  →  Kubernetes RBAC
```

### Option A: Using eksctl

```bash
eksctl create iamidentitymapping \
  --cluster eks-learning \             # replace with your cluster name
  --region us-east-1 \                 # replace with your region
  --arn arn:aws:iam::ACCOUNT_ID:user/devuser \   # replace ACCOUNT_ID and username
  --group system:masters \             # replace with desired Kubernetes group
  --username devuser                   # replace with desired username in audit logs
```

### Option B: Using the helper script

```bash
chmod +x scripts/add-iam-user.sh
./scripts/add-iam-user.sh <account-id> <username> <k8s-group>

# Example:
./scripts/add-iam-user.sh 123456789012 devuser system:masters
```

Verify the result:

```bash
# Option A: kubectl
kubectl describe configmap aws-auth -n kube-system

# Option B: eksctl
eksctl get iamidentitymapping --cluster eks-learning --region us-east-1
```

**Common Kubernetes groups:**

| Group | Access level |
|---|---|
| `system:masters` | Full admin |
| `system:viewers` | Read-only |
| Custom group | Defined by your ClusterRole / RoleBinding |

> **Production note:** Use IAM **Roles** instead of IAM users — safer, works with EC2, GitHub Actions, and other services without static credentials.

---

## Phase 5 — Horizontal Pod Autoscaler (HPA)

### Option A: Using the manifest file

```bash
# Edit manifests/hpa/hpa.yaml first if you used a different deployment name
kubectl apply -f manifests/hpa/hpa.yaml
```

### Option B: Direct command

```bash
kubectl autoscale deployment nginx-demo \ # replace with your deployment name
  --cpu-percent=50 \                      # scale up when CPU > 50%
  --min=2 \                               # minimum replicas
  --max=5                                 # maximum replicas
```

Check the HPA status:

```bash
kubectl get hpa
kubectl describe hpa nginx-hpa    # replace with your HPA name
```

> **What you learn:** HPA watches CPU/memory usage and scales pods automatically. A core SRE tool for handling traffic spikes without manual intervention.

---

## Cleanup — Important!

EKS clusters cost money even when idle. Delete everything when done.

### Option A: Using the cleanup script

```bash
chmod +x scripts/cleanup.sh
./scripts/cleanup.sh
```

### Option B: Direct command

```bash
# Delete workloads first
kubectl delete -f manifests/nginx/
kubectl delete -f manifests/hpa/

# Then delete the cluster (~10 min)
eksctl delete cluster \
  --name eks-learning \      # replace with your cluster name
  --region us-east-1         # replace with your region
```

---

## Key Concepts Summary

| Concept | What it does |
|---|---|
| `eksctl` | Creates and manages the EKS cluster itself |
| `kubectl` | Manages workloads inside the cluster |
| kubeconfig | File (`~/.kube/config`) holding all cluster credentials and contexts |
| `aws-auth` ConfigMap | Maps AWS IAM identities to Kubernetes RBAC groups |
| LoadBalancer Service | Triggers automatic AWS ELB provisioning |
| HPA | Auto-scales pods based on CPU/memory metrics |

---

## Learning Path

```
Phase 1: Create Cluster
    ↓
Phase 2: Understand kubeconfig / Contexts
    ↓
Phase 3: Deploy a workload + test self-healing
    ↓
Phase 4: IAM identity mapping (who can access the cluster?)
    ↓
Phase 5: HPA (auto-scaling)
    ↓
Next: Monitoring with CloudWatch / Prometheus + Grafana
```
