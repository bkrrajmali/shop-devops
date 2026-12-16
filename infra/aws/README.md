# AWS infrastructure

A VPC, a small EKS cluster, four ECR repositories and a private PostgreSQL database, built from
[aws-terraform-modules](https://github.com/bkrrajmali/aws-terraform-modules) v1.1.0.

```bash
terraform init
terraform plan -out=tfplan
terraform apply tfplan      # AWS charges start here
../../cluster-down.sh       # run this when you finish for the day
```

Needs Terraform 1.11 or newer and an AWS login. Destroying it deletes the database and its data.

To keep it cheap there is no NAT gateway: the node sits in a public subnet with no inbound access
from the internet. A production setup would use private nodes behind a NAT gateway.
