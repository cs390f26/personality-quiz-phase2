# Local development setup

How to run this project on your laptop: Python environment, tests, MySQL, and the web app.


## Prerequisites

- **Python 3.12 or newer**
- **MySQL Server and the `mysql` command-line client**

Confirm with `python3 --version` and `mysql --version`.


## 1. Create a virtual environment

From the project root:

```bash
python3 -m venv .venv
source .venv/bin/activate
```


## 2. Install libraries

```bash
pip install -r requirements.txt
pip install -e .
```

Confirm the package is importable:

```bash
python -c "import personality_quiz; print('Package import successful')"
```


## 3. Run tests

With the virtual environment active:

```bash
python -m pytest tests
```

This command executes all test functions and files in the `tests` directory and generates a coverage percentage report in the terminal. The goal is 90% coverage.


## 4. Configure `.env`

Copy the example file:

```bash
cp config/example.env .env
```

```bash
nano .env
```

Set `DB_PASSWORD` to a password you choose for local development. Use the same password for the MySQL account created in the next step. The remaining database settings are documented in `config/example.env`.


## 5. Install and start MySQL

Install MySQL Server and its command-line client if they are not already installed. On macOS with Homebrew:

```bash
brew install mysql
brew services start mysql
```

Create the database and application account using a **MySQL administrator**. When prompted for a password, enter your MySQL administration password instead of the application password. For a fresh local installation with no root password, press Enter at the prompt. Use the administrator account configured for your installation if it is not `root`:

```bash
mysql -u root -p < scripts/setup_db.sql
```

The script creates the `personality_quiz` database. Create the application account using the same password as `DB_PASSWORD` in `.env`:

```bash
mysql -u root -p
```

At the MySQL prompt, run the following, replacing `your_local_password` with that password:

```sql
CREATE USER IF NOT EXISTS 'quiz_app'@'127.0.0.1' IDENTIFIED BY 'your_local_password';
ALTER USER 'quiz_app'@'127.0.0.1' IDENTIFIED BY 'your_local_password';
GRANT ALL PRIVILEGES ON personality_quiz.* TO 'quiz_app'@'127.0.0.1';
```

Confirm 
```bash
PYTHONPATH=src python -c "from personality_quiz.db import ping; ping(); print('MySQL connection successful')"
```


## 6. Create the quiz tables and load sample data

With the virtual environment active, MySQL running, and `.env` configured:

```bash
PYTHONPATH=src python scripts/create_tables.py
PYTHONPATH=src python scripts/seed.py
```

The seed script loads sample quiz content and results from `data/sample-data.sql`. To reset your local data, confirm `.env` points to your laptop and run these from the repository root.

```bash
python -m scripts.delete_tables
python -m scripts.create_tables
python -m scripts.seed
```


## 7. Run the API and pages

Start Flask from the repository root with MySQL running and the tables created.

```bash
PYTHONPATH=src python -m personality_quiz.app
```

The API listens on port 5000. Check [the health endpoint](http://127.0.0.1:5000/health).

In a second terminal, activate the virtual environment and serve the pages from the repository root.

```bash
python -m http.server 8000 --bind 127.0.0.1 --directory ui
```

Open [the quiz](http://127.0.0.1:8000/). The shared `ui/config.js` selects the Flask API on port 5000 when you open the pages from `127.0.0.1` or `localhost`.

Complete a quiz, open the saved answers on its result page, and check that the attempt appears in statistics and history. Use the [S3 guide](deploy-s3.md) to publish the same pages.
