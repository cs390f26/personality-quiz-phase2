# Personality Quiz

The Personality Quiz uses static pages from `ui/` and a Flask JSON API backed by MySQL.

The quiz lets a participant answer questions, see their personality result (including ties), and view saved attempts and aggregate statistics.

## Documentation

| Guide | Contents |
| --- | --- |
| [Development setup](docs/development.md) | Python environment, MySQL setup, test commands, sample data, and running the app |
| [Deploy the API](docs/deploy-cloudformation.md) | EC2 and MySQL RDS with CloudFormation |
| [Publish the pages](docs/deploy-s3.md) | Independent S3 website bucket |

## Quick start

Prerequisites: Python 3.12 or newer and a running MySQL server.

* Create a virtual environment and install dependencies.
* Configure `.env` from `config/example.env`, start MySQL, and create and seed the quiz tables.
* Run `python -m personality_quiz.app`.
* In another terminal, run `python -m http.server 8000 --bind 127.0.0.1 --directory ui`. Open [the quiz](http://127.0.0.1:8000/).

See [development setup](docs/development.md) for the full commands.
