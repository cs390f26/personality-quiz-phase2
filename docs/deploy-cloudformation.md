# Deploy with CloudFormation and RDS

The stack uses an existing VPC and launches one public EC2 web server and one
single-AZ MySQL RDS instance. RDS has a private endpoint. Its security group
allows MySQL connections from the web server's security group.

## Before deploying

- Configure the AWS CLI with active Learner Lab credentials. The examples use
  `us-east-1`.
- Push the Phase 2 deployment and app files to `main` in a public
  `personality-quiz-phase2` repository. EC2 downloads the script and clones the
  app from the GitHub owner you specify.
- Use the default VPC or another existing VPC with DNS resolution and two
  subnets in different Availability Zones. The first subnet needs a route to
  an internet gateway so EC2 can serve HTTP and reach GitHub, package repositories,
  and AWS APIs. RDS uses the two subnets in its subnet group.
  [RDS VPC requirements](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_VPC.WorkingWithRDSInstanceinaVPC.html)
- The defaults are `vockey` for SSH and `LabInstanceProfile` for EC2. The
  instance profile's role needs `secretsmanager:GetSecretValue` on the stack's
  secret. Override `KeyName` or `InstanceProfileName` if your lab uses other names.

The first command finds the default VPC ID. Use that ID in place of
`vpc-EXAMPLE` in the second command.

```bash
aws ec2 describe-vpcs --region us-east-1 \
  --filters Name=is-default,Values=true --query 'Vpcs[].VpcId' --output text

aws ec2 describe-subnets --region us-east-1 \
  --filters Name=vpc-id,Values=vpc-EXAMPLE \
  --query 'Subnets[].[SubnetId,AvailabilityZone,DefaultForAz]' --output table
```

## Deploy and open the site

From the repository root, replace the GitHub owner and network values. Use your
public IPv4 address with `/32` for `SSHLocation`. If you have the earlier stack
that created its own VPC, use a new stack name for this deployment. Keep the
earlier stack until you have saved any quiz results you need.

```bash
aws cloudformation deploy \
  --region us-east-1 \
  --stack-name personality-quiz-rds \
  --template-file deploy/cloudformation.yaml \
  --parameter-overrides \
    GitHubUsername=YOUR_GITHUB_USERNAME \
    VpcId=vpc-EXAMPLE \
    PublicSubnetId=subnet-PUBLIC \
    SecondSubnetId=subnet-SECOND_AZ \
    SSHLocation=YOUR_PUBLIC_IP/32
```

RDS takes several minutes to provision. CloudFormation then waits for EC2 to
create the quiz tables, load sample data, start Gunicorn, and return HTTP 200
from `/health`. The stack outputs include the website URL.

```bash
aws cloudformation describe-stacks --region us-east-1 \
  --stack-name personality-quiz-rds \
  --query 'Stacks[0].Outputs' --output table
```

Open `ApplicationURL` in your browser using HTTP. Verify the database
connection and seeded questions with these endpoints.

```bash
curl -f http://PUBLIC_IP/health
curl -f http://PUBLIC_IP/questions
```

## Database settings

CloudFormation generates the password for `quiz_app` in Secrets Manager and
uses that secret to configure RDS. EC2 writes `DB_HOST`, `DB_PORT`, `DB_NAME`,
`DB_SECRET_ARN`, and `AWS_DEFAULT_REGION` to the app's `.env`. The Python app
and database setup scripts obtain the username and password using the EC2
instance profile. Each running process caches the credentials in memory.

## Troubleshoot or delete the stack

Check **CloudFormation → Events** for the first failed resource. If you need
to inspect EC2 after a bootstrap failure, deploy with `--disable-rollback` to
keep failed resources available. SSH to the instance's public IP to read
the boot and app logs.

```bash
sudo tail -n 80 /var/log/cloud-init-output.log
sudo journalctl -u personality_quiz --no-pager -n 80
```

**Deleting this lab stack deletes the RDS database and its quiz results.**
Automated backups are disabled. Save any data you need before cleanup.

```bash
aws cloudformation delete-stack --region us-east-1 --stack-name personality-quiz-rds
aws cloudformation wait stack-delete-complete --region us-east-1 --stack-name personality-quiz-rds
```
