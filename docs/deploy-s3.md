# Deploy the pages

The pages are files in `ui/`. S3 serves them from the website bucket, separately from the Flask API.

In `ui/config.js`, set `DEPLOY_URL` to the quiz API's `ApplicationURL` from CloudFormation. Use the full `http://` URL.

Run this from the project root.

```bash
aws s3 sync ui/ s3://personality-quiz-phase2-web-713355b0/ --region us-east-1 --delete
```

Open the [bucket website endpoint](http://personality-quiz-phase2-web-713355b0.s3-website-us-east-1.amazonaws.com/).

Run the same command after you change a page.
