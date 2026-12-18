# AWS infrastructure

A VPC, a small EKS cluster, four ECR repositories and a private PostgreSQL database, built from
[aws-terraform-modules](https://github.com/bkrrajmali/aws-terraform-modules) v1.1.0 (the database
module uses the commit after v1.2.0 that adds public access).

```bash
terraform init
terraform plan -out=tfplan
terraform apply tfplan      # AWS charges start here
../../cluster-down.sh       # run this when you finish for the day
```

Needs Terraform 1.11 or newer and an AWS login. Destroying it deletes the database and its data.

To keep it cheap there is no NAT gateway: the node sits in a public subnet with no inbound access
from the internet. A production setup would use private nodes behind a NAT gateway.

## Connecting to the database from your desktop

The database is private: only the EKS cluster can reach it. To use DBeaver or
psql from your own machine, give it a public address limited to your IP.
Put this in `terraform.tfvars` (git ignores `*.tfvars`):

```hcl
db_public_access = true
db_allowed_cidrs = ["203.0.113.10/32"]   # your IP from https://checkip.amazonaws.com
```

Switching between private and public moves the database to other subnets,
which recreates it: its data is lost. The password stays the same because it
lives in Secrets Manager.

```bash
terraform plan -out=tfplan -replace=module.rds.aws_db_instance.db
terraform apply tfplan
```

Then connect with:

| Setting | Value |
|---|---|
| Host | `terraform output -raw db_host` |
| Port | `5432` |
| Database | `terraform output -raw db_name` |
| User / password | `aws secretsmanager get-secret-value --secret-id $(terraform output -raw db_secret_name) --query SecretString --output text` |
| SSL | required |

If your IP changes, update `db_allowed_cidrs` and apply again: only the
firewall rule changes. Set `db_public_access = false` (and apply with the same
`-replace`) to make it private again.
