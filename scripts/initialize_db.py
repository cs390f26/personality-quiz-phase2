"""Initialize the configured quiz database at deployment time."""

import sys
from contextlib import closing

from mysql.connector import Error

from personality_quiz.db import get_connection
from scripts.create_tables import REQUIRED_TABLES, create_tables
from scripts.seed import seed_sample_data


def main() -> None:
    """Create missing tables and seed an empty quiz under a database lock."""
    try:
        # The lock is scoped to this schema and released when the connection closes.
        with closing(get_connection()) as connection, connection.cursor() as cursor:
            cursor.execute(
                "SELECT GET_LOCK(SHA2(CONCAT('quiz_setup:', DATABASE()), 256), 60)"
            )
            if cursor.fetchone()[0] != 1:
                raise RuntimeError("Could not acquire the quiz database setup lock.")

            cursor.execute("SHOW TABLES")
            existing_tables = {name for (name,) in cursor.fetchall()}
            if not set(REQUIRED_TABLES).issubset(existing_tables):
                create_tables(connection)
                connection.commit()

            cursor.execute("SELECT 1 FROM questions LIMIT 1")
            if cursor.fetchone() is None:
                seed_sample_data(connection)
                print("Quiz database initialized with sample data.")
            else:
                print("Quiz questions already loaded.")
    except (Error, OSError, RuntimeError, ValueError) as error:
        print(f"Failed to initialize the quiz database: {error}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
