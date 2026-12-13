"""Exercise production SQL against an in-memory SQLite v1 fixture."""
import re
import sqlite3
import unittest
from pathlib import Path

STORE = (Path(__file__).parent.parent / 'main/ets/data/ReportStore.ets').read_text()


def sql(name):
    return re.search(r"const " + name + r" = '([^']+)'", STORE)[1]


class Reports(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(':memory:')
        self.db.executescript("""
            PRAGMA user_version=1;
            CREATE TABLE reports(id INTEGER PRIMARY KEY AUTOINCREMENT, created INTEGER NOT NULL,
                kind TEXT NOT NULL, summary TEXT NOT NULL, note TEXT, source INTEGER);
            INSERT INTO reports VALUES(1,1,'ble','old','private',NULL),(2,2,'ble','new',NULL,1);
        """)

    def test_migrate_and_remove_source(self):
        with self.db:
            self.db.execute('BEGIN')
            self.db.execute(sql('ADD_METRICS'))
            self.db.execute('PRAGMA user_version=2')
        self.assertEqual(self.db.execute('SELECT summary,note,metrics FROM reports WHERE id=1').fetchone(),
                         ('old', 'private', None))
        with self.db:
            self.db.execute(sql('DETACH_SOURCE'), (1,))
            self.db.execute(sql('DELETE_ONE'), (1,))
        self.assertEqual(self.db.execute('SELECT id,source FROM reports').fetchall(), [(2, None)])

    def test_failed_upgrade(self):
        with self.assertRaises(sqlite3.OperationalError), self.db:
            self.db.execute('BEGIN')
            self.db.execute(sql('ADD_METRICS'))
            self.db.execute('PRAGMA user_version=2')
            self.db.execute(sql('ADD_METRICS'))
        self.assertEqual(self.db.execute('PRAGMA user_version').fetchone(), (1,))
        self.assertEqual(len(self.db.execute('PRAGMA table_info(reports)').fetchall()), 6)

    def test_failed_delete(self):
        self.db.execute("CREATE TRIGGER stop BEFORE DELETE ON reports BEGIN SELECT RAISE(ABORT,'stop'); END")
        with self.assertRaises(sqlite3.IntegrityError), self.db:
            self.db.execute(sql('DETACH_SOURCE'), (1,))
            self.db.execute(sql('DELETE_ONE'), (1,))
        self.assertEqual(self.db.execute('SELECT source FROM reports WHERE id=2').fetchone(), (1,))


if __name__ == '__main__':
    unittest.main()
