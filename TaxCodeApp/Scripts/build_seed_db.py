#!/usr/bin/env python3
#
#  build_seed_db.py
#  TaxCode
#
#  Created by Javaad Ali.
#  Copyright © 2026 Javaad Ali. All rights reserved.
#

"""Build a clean, pre-indexed Tax Code & Regulations SQLite seed compressed with raw deflate."""

from pathlib import Path
import shutil
import sqlite3
import tempfile
import zlib

SRC_DB = Path.home() / "Library/Application Support/TaxCodeReader/taxlaw.sqlite"
OUT_PATH = Path(__file__).resolve().parents[1] / "Resources/taxlaw-seed.sqlite.zlib"


def main() -> None:
    if not SRC_DB.exists():
        raise FileNotFoundError(f"Missing source database: {SRC_DB}")

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    tmp_db = Path(tempfile.gettempdir()) / "taxlaw-seed-clean.sqlite"
    if tmp_db.exists():
        tmp_db.unlink()

    shutil.copy2(SRC_DB, tmp_db)

    con = sqlite3.connect(tmp_db)
    cur = con.cursor()
    for table in ("history_entries", "bookmarks", "bookmark_folders", "user_notes"):
        cur.execute(f"DELETE FROM {table};")
    con.commit()

    total = cur.execute("SELECT COUNT(*) FROM sections;").fetchone()[0]
    irc = cur.execute("SELECT COUNT(*) FROM sections WHERE corpus='IRC';").fetchone()[0]
    cfr = cur.execute("SELECT COUNT(*) FROM sections WHERE corpus='CFR';").fetchone()[0]
    sources = cur.execute("SELECT COUNT(*) FROM sources;").fetchone()[0]
    con.execute("VACUUM;")
    con.close()

    assert total == 8299, f"Expected 8299 sections, got {total}"
    assert irc == 2162, f"Expected 2162 IRC sections, got {irc}"
    assert cfr == 6137, f"Expected 6137 CFR sections, got {cfr}"

    # Raw deflate stream (wbits=-15) matches Apple Compression COMPRESSION_ZLIB / .zlib
    compressor = zlib.compressobj(level=6, method=zlib.DEFLATED, wbits=-15)
    tmp_out = OUT_PATH.with_suffix(".zlib.tmp")
    with open(tmp_db, "rb") as src_f, open(tmp_out, "wb") as dst_f:
        while True:
            chunk = src_f.read(1024 * 1024)
            if not chunk:
                break
            dst_f.write(compressor.compress(chunk))
        dst_f.write(compressor.flush())

    raw_bytes = tmp_db.stat().st_size
    tmp_db.unlink()
    tmp_out.replace(OUT_PATH)
    comp_bytes = OUT_PATH.stat().st_size

    print(
        f"Built {OUT_PATH} ({comp_bytes / 1e6:.2f} MB compressed from {raw_bytes / 1e6:.2f} MB; "
        f"{sources} sources, {total} sections: {irc} IRC + {cfr} CFR)"
    )


if __name__ == "__main__":
    main()
