# Deploy with CloudFormation (CLI)

This document explains how to launch the voting app with **AWS CloudFormation** and the **AWS CLI**.

## Prerequisites

AWS Academy Learner Lab actively running, with the AWS credentials (from AWS details) stored in `~/.aws/credentials`.

## Create your CloudFormation stack

The `cloudformation.yaml` file defines a stack that creates:

* A security group allowing SSH and HTTP traffic
* The EC2 instance

Run this to get your public IP for accessing with SSH:

```bash
curl -s https://checkip.amazonaws.com
```

From the root of your clone, run this to create the stack, replacing `YOUR_IP` with the IP address retrieved above.

```bash
aws cloudformation create-stack \
  --stack-name personality-quiz \
  --template-body file://deploy/cloudformation.yaml \
  --parameters \
    ParameterKey=GitHubUsername,ParameterValue=cs390f26 \
    ParameterKey=SSHLocation,ParameterValue=YOUR_IP/32
```

Wait for the stack to finish creating:

```bash
aws cloudformation wait stack-create-complete \
  --stack-name personality-quiz
```

Once the stack has been created, describe the stack. Copy the application URL, then open it.

```bash
aws cloudformation describe-stacks \
  --stack-name personality-quiz \
  --query 'Stacks[0].Outputs' \
  --output table
```


