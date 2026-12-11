# Deploy with CloudFormation

The CloudFormation template creates one EC2 instance, a private MySQL RDS
database, and a Secrets Manager secret for the database credentials. The EC2
instance downloads and runs `deploy/userdata.sh`; that script reads the secret,
writes a protected `.env` file, then creates the quiz tables and seeds sample
data. The template also creates the VPC, public application subnet, private
database subnets, and the routes between them.

## Prerequisites

* An active AWS Academy Learner Lab with permission to create the resources in
  `deploy/cloudformation.yaml`.
* The `LabInstanceProfile` (or selected instance profile) must allow
  `secretsmanager:GetSecretValue` for the database secret.
* Permission to create VPC and networking resources in the active AWS Academy
  Learner Lab. CloudFormation creates its own VPC, so no existing VPC or subnet
  IDs are needed. It places the EC2 instance in a public subnet and RDS in
  private subnets across two Availability Zones.
* The `vockey` key pair, or another EC2 key pair specified when creating the
  stack.

RDS is not publicly accessible. Its security group permits MySQL only from the
EC2 instance's security group. The generated `quiz_app` credential is also the
RDS master account for this course deployment, allowing startup to initialize
the schema. For production, create a separate least-privilege app account and
keep master credentials unavailable to the app.

Get your public IPv4 address for restricted SSH access:

```bash
curl -s https://checkip.amazonaws.com
```

## Create the stack

From the repository root, replace the example values and run:

```bash
aws cloudformation create-stack \
  --stack-name personality-quiz \
  --template-body file://deploy/cloudformation.yaml \
  --parameters \
    ParameterKey=GitHubUsername,ParameterValue=cs390f26 \
    ParameterKey=SSHLocation,ParameterValue=YOUR_IP/32
```

Wait for the stack:

```bash
aws cloudformation wait stack-create-complete \
  --stack-name personality-quiz
```

Get the application URL and database endpoint:

```bash
aws cloudformation describe-stacks \
  --stack-name personality-quiz \
  --query 'Stacks[0].Outputs' \
  --output table
```

The EC2 bootstrap retrieves the password from Secrets Manager using its
instance profile. CloudFormation does not put the password into user data or
template parameters. The database deletion policy creates a final snapshot
when the stack is deleted; that snapshot may continue to incur charges.

## Delete the Stack

```bash
aws cloudformation delete-stack \
  --region us-east-1 \
  --stack-name personality-quiz
```

```bash
aws cloudformation wait stack-delete-complete \
  --region us-east-1 \
  --stack-name personality-quiz
```