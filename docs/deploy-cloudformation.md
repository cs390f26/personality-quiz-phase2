# Deploy with CloudFormation (CLI)

This document explains how to launch the voting app with **AWS CloudFormation** and the **AWS CLI**.

Create your CloudFormation stack

Replace YOUR_IP with the IP address you retrieved above.

```bash
aws cloudformation create-stack \
  --stack-name personality-quiz \
  --template-body file://deploy/cloudformation.yaml \
  --parameters \
    ParameterKey=GitHubUsername,ParameterValue=cs390f26 \
    ParameterKey=SSHLocation,ParameterValue=YOUR_IP/32
```

Retrieve your application's public IP

```bash
aws cloudformation describe-stacks \
  --stack-name personality-quiz \
  --query 'Stacks[0].Outputs' \
  --output table
```