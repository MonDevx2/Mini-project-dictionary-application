#!/usr/bin/env python3
"""Packs the LEXiTRON database so the app can open and search it quickly.

The indexes the searches need are part of the file, so a phone does not have to
build them the first time the app starts, and so are the lists of words that a
misspelled one is compared with. Empty values and headings that only repeat the
headword are left out, and the pages are as large as Android reads them. No word
or meaning is changed: the script compares every row before it replaces the
file.

    python3 tool/pack_dictionary.py [source.sqlite]

Bump `_dbVersion` in lib/data/dictionary_db.dart afterwards, so that phones
which already have a copy take the new one.
"""
import os
import sqlite3
import sys
from pathlib import Path

DB = Path(__file__).resolve().parent.parent / 'assets/db/lexitron.sqlite'
# Table: the column that is searched, the heading, then the rest.
TABLES = {
    'eng2th': ('esearch', 'eentry',
               ('tentry', 'ecat', 'ethai', 'esyn', 'eant')),
    'th2eng': ('tsearch', 'tentry',
               ('eentry', 'tcat', 'tsyn', 'tsample', 'tant', 'tdef',
                'tenglish', 'tnum', 'notes')),
}
INDEXES = ('CREATE INDEX idx_eng_search ON eng2th(esearch COLLATE NOCASE)',
           'CREATE INDEX idx_th_search ON th2eng(tsearch)')
# A row of the spelling lists holds this many words, one on each line. Android
# hands over at most 2 MB of rows at a time.
PART = 4000


def rows(db, table):
    """Every row, the same way for the original and for the packed file."""
    word, heading, rest = TABLES[table]
    return db.execute(
        f"SELECT id, {word}, nullif(nullif({heading}, ''), {word}), "
        + ', '.join(f"nullif({c}, '')" for c in rest)
        + f' FROM {table} ORDER BY id')


def main(source):
    old = sqlite3.connect(f'file:{source}?mode=ro', uri=True)
    part = DB.with_suffix('.part')
    part.unlink(missing_ok=True)
    new = sqlite3.connect(part)
    new.execute('PRAGMA page_size = 4096')
    new.execute('PRAGMA journal_mode = OFF')
    for table, (word, heading, rest) in TABLES.items():
        columns = [word, heading, *rest]
        new.execute(f'CREATE TABLE {table} (id INTEGER PRIMARY KEY, '
                    + ', '.join(f'{c} TEXT' for c in columns) + ')')
        marks = ', '.join('?' * (len(columns) + 1))
        new.executemany(f'INSERT INTO {table} VALUES ({marks})',
                        rows(old, table))
    for index in INDEXES:
        new.execute(index)
    new.execute('CREATE TABLE spelling (english INTEGER, words TEXT)')
    for table, (word, _, _) in TABLES.items():
        words = [w for w, in new.execute(
            f"SELECT DISTINCT {word} FROM {table} WHERE length({word}) "
            f"BETWEEN 2 AND 24 AND {word} NOT LIKE '% %' ORDER BY {word}")]
        new.executemany('INSERT INTO spelling VALUES (?, ?)', [
            (table == 'eng2th', '\n'.join(words[i:i + PART]))
            for i in range(0, len(words), PART)])
    new.commit()
    new.execute('VACUUM')
    for table in TABLES:
        assert list(rows(old, table)) == list(rows(new, table)), table
    assert new.execute('PRAGMA integrity_check').fetchone() == ('ok',)
    before = os.path.getsize(source)
    new.close()
    old.close()
    os.replace(part, DB)
    print(f'{before / 1e6:.1f} MB -> {DB.stat().st_size / 1e6:.1f} MB')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else DB)
