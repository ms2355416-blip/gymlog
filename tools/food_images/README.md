# Food images pipeline
Requires: Python 3.9+ and `pip install pillow`. Run from this folder.

1. `python3 tests/test_pipeline.py`        offline self-tests
2. `python3 run.py --pilot --dry-run`      see candidates + confidence for 20 items (no download)
3. `python3 run.py --pilot`                run the 20-item pilot, writes ../../assets/foods/*
4. open `assets/foods/review.html`, then `python3 run.py --approve ID1,ID2` / `--reject ID`
5. `python3 run.py --all`                  the rest (resumable; Ctrl-C safe)
Fixes without code: add entries to `overrides.json` ({food_id or name_ar: {name_en, query, image_url, license, author}}), extend LEX in foodlib.py.
Only status matched/approved images are listed in assets/foods/index.json and shown in the app; the rest show the category icon.
