# Deploy on EC2 with MariaDB

Use a public copy of the `personality-quiz-phase2` repository whose `main`
branch has the current deployment files. To deploy your fork, set the
`GITHUB_USERNAME` default near the top of `deploy/userdata.sh` to your GitHub
username before pasting the script into EC2.

1. Launch an Amazon Linux 2023 x86_64 instance (for example, `t3.micro`) in a
   public subnet with a public IPv4 address. Select your SSH key pair.
2. Allow inbound TCP port 80 and allow SSH on port 22 from your IP address.
3. Paste [`deploy/userdata.sh`](../deploy/userdata.sh) into **Advanced details →
   User data** and launch the instance.

The script starts MariaDB on the instance, generates a password for the
`quiz_app` account, and saves it in the app's owner-only `.env` file. The app
connects to `127.0.0.1:3306` using the `personality_quiz` database. The script
creates the quiz tables and loads sample data into the new database before
starting the API.

Check `http://PUBLIC_IP/health` and verify that `http://PUBLIC_IP/questions`
returns the seeded questions. Use
`http://PUBLIC_IP` as the API address when [publishing the static pages](deploy-s3.md).
If startup fails, connect by SSH and read the boot and service logs.

```bash
sudo tail -n 80 /var/log/cloud-init-output.log
sudo journalctl -u personality_quiz -u mariadb --no-pager -n 80
```
