# Deploy with CloudFormation

This deployment creates an EC2 API server and a private MySQL RDS database in an existing VPC. The [website bucket](deploy-s3.md) is deployed separately.

## 1. Prepare AWS and GitHub

1. Ensure that your AWS credentials are configured: With your AWS Learner Lab running, select `AWS Details` and copy the credentials that appear after clicking `Show` beneath `AWS CLI`.
2. Push the project to a public GitHub repository on the `main` branch.
3. In the AWS management console, check that you are in the `us-east-1` region.

The EC2 instance profile must allow access to the RDS secret in Secrets Manager. The template uses these default names.

- SSH key: `vockey`
- EC2 instance profile: `LabInstanceProfile`

## 2. Find your network values

Run this command to find the default VPC:

```bash
AWS_PAGER="" aws ec2 describe-vpcs --region us-east-1 \
  --filters Name=is-default,Values=true \
  --query 'Vpcs[].VpcId' --output text
```

Replace `vpc_EXAMPLE` below with the VPC name you got from the above command, then run this command to list the subnets of that VPC:

```bash
AWS_PAGER="" aws ec2 describe-subnets --region us-east-1 \
  --filters Name=vpc-id,Values=vpc-EXAMPLE \
  --query 'Subnets[].[SubnetId,AvailabilityZone,MapPublicIpOnLaunch]' --output table
```

Of those subnets, choose the subnet IDs (first column) of two:
- One public subnet for the EC2 instance.
- A second subnet in a different Availability Zone (any of the other ones) for RDS.

Next, find your public IP:

```bash
curl -fsS https://checkip.amazonaws.com
```

## 3. Deploy the stack

Run the command from the repository root with your Github username and AWS values gathered from the previous step. You are to replace the values `YOUR_GITHUB_USERNAME`, `vpc-EXAMPLE`, `subnet-PUBLIC`, `subnet-SECOND_AZ`, and `YOUR_PUBLIC_IP` with these values.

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

At this point the stack will have `CREATE_IN_PROGRESS` as its status, which you can monitor on AWS. Be aware that RDS takes several minutes to create.

## 4. Check the deployed API

EC2 creates missing tables and loads sample data into a new RDS database before starting the API. A database lock coordinates setup if instances start together. Later launches use the existing quiz data.

Once the stack finishes creating, get the public URL and IP.

```bash
aws cloudformation describe-stacks --region us-east-1 \
  --stack-name personality-quiz-rds \
  --query 'Stacks[0].Outputs' --output table
```

Use the `PublicIP` output in the commands below. Expect `{"status":"ok"}` from `/health` and the seeded questions from `/questions` on a fresh stack.

```bash
curl -fsS http://PUBLIC_IP/health
curl -fsS http://PUBLIC_IP/questions
```

## 5. Publish the Static Pages

Set `DEPLOY_URL` in `ui/config.js` to the stack’s `ApplicationURL`. From the project root, run the `aws s3 sync` command in the [S3 deployment guide](deploy-s3.md). Then open the S3 website, submit a sample quiz, and reopen the result to confirm it was saved.


## Troubleshooting

Open **CloudFormation → Stacks → personality-quiz-rds → Events** and inspect the first failed resource.

If EC2 deployment fails, connect with SSH and check:

```bash
sudo tail -n 80 /var/log/cloud-init-output.log
sudo journalctl -u personality_quiz --no-pager -n 80
```

To keep failed resources for inspection, add `--disable-rollback` to the deployment command.

## Delete the stack

Deleting the stack permanently removes RDS and the quiz data. Save any required data first.

```bash
aws cloudformation delete-stack --region us-east-1 --stack-name personality-quiz-rds
aws cloudformation wait stack-delete-complete --region us-east-1 --stack-name personality-quiz-rds
```
