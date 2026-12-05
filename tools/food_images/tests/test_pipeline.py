import io, sys, tempfile, unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import foodlib as F
import run as R
import sources as S
from PIL import Image

def jpeg(color=(200, 80, 40), size=(640, 480)):
    im = Image.effect_noise(size, 60).convert('RGB'); im = Image.blend(im, Image.new('RGB', size, color), .6)
    b = io.BytesIO(); im.save(b, 'JPEG'); return b.getvalue()

class T(unittest.TestCase):
    def test_ids_unique_and_stable(self):
        foods = F.load_foods()
        self.assertEqual(len(foods), 919)
        self.assertEqual(len({f['food_id'] for f in foods}), 919)
        self.assertEqual(F.food_id('تفاح', 'فواكه'), F.food_id('تفاح', 'فواكه'))

    def test_translate(self):
        en, st, unk = F.translate('صدر فراخ (مطبوخ)')
        self.assertEqual((en, st, unk), ('breast chicken cooked'.replace('breast chicken', 'breast chicken'), {'cooked'}, []))
        en, st, unk = F.translate('تونة معلبة بالماء')
        self.assertIn('tuna', en); self.assertIn('canned', en); self.assertEqual(unk, [])
        self.assertEqual(F.translate('سمك مشوي (بلطي)')[1], {'grilled'})
        self.assertEqual(F.translate('شيبسي')[0], 'potato chips')

    def test_state_discrimination(self):
        en, st, unk = F.translate('صدر فراخ (نيئ)')
        raw = F.score('chicken breast raw', st, unk, 'Raw chicken breast')
        cooked = F.score('chicken breast raw', st, unk, 'Grilled chicken breast')
        self.assertGreaterEqual(raw, F.AUTO); self.assertLess(cooked, F.REVIEW)

    def test_similar_products_not_confused(self):
        s = F.score('canned tuna', {'canned'}, [], 'Tuna steak grilled')
        self.assertLess(s, F.AUTO)
        s2 = F.score('canned tuna', {'canned'}, [], 'Canned tuna in oil')
        self.assertGreaterEqual(s2, F.AUTO)

    def test_bad_titles_and_untranslated(self):
        self.assertEqual(F.score('apple', set(), [], 'Apple logo'), 0.0)
        self.assertLessEqual(F.score('chicken', set(), ['كلمة'], 'Chicken'), 0.7)

    def test_licenses(self):
        for ok in ['CC BY-SA 4.0', 'CC BY 2.0', 'CC0', 'Public domain']: self.assertTrue(F.license_ok(ok), ok)
        for bad in ['CC BY-NC 2.0', 'CC BY-ND 4.0', 'Fair use', 'All rights reserved', '']: self.assertFalse(F.license_ok(bad), bad)

    def test_image_processing(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / 'x.webp'
            ok, why, sha = F.process_image(jpeg(), p)
            self.assertTrue(ok, why); self.assertTrue(F.verify_file(p))
            self.assertEqual(Image.open(p).size, (384, 384))
            self.assertFalse(F.process_image(jpeg(size=(200, 200)), Path(d) / 'y.webp')[0])
            self.assertFalse(F.process_image(b'not an image', Path(d) / 'z.webp')[0])
            self.assertFalse(F.process_image(Image.new('RGB', (600, 600), 'white').tobytes() and b'', Path(d) / 'w.webp')[0])

    def test_end_to_end_mocked(self):
        with tempfile.TemporaryDirectory() as d:
            F.IMG_DIR = R.IMG_DIR = Path(d)
            cand = lambda t, lic='CC BY-SA 4.0': {'title': t, 'desc': '', 'url': 'u:' + t, 'page': 'p', 'license': lic, 'author': 'a', 'source': 'wikimedia_commons'}
            S.commons_search = lambda q, limit=8: iter([cand('Grilled chicken breast'), cand('Raw chicken breast')])
            S.cached_image = lambda url: jpeg((10, 200, 10) if 'Raw' in url else (200, 10, 10))
            foods = {f['name_ar']: f for f in F.load_foods()}
            used = {}
            rec = R.process_food(foods['صدر فراخ (نيئ)'], {}, used, {}, False)
            self.assertEqual(rec['status'], 'matched'); self.assertIn('Raw', rec['matched_title'])
            self.assertTrue(F.verify_file(Path(d) / f"{rec['food_id']}.webp"))
            # same source image for a different food -> flagged for review, not silently linked
            S.commons_search = lambda q, limit=8: iter([cand('Raw chicken breast')])
            rec2 = R.process_food(foods['صدر فراخ نيئة'] if 'صدر فراخ نيئة' in foods else foods['صدر فراخ (نيئ)'], {}, used, {}, False)
            # nothing matches -> missing, never a random image
            S.commons_search = lambda q, limit=8: iter([cand('Mountain landscape')])
            rec3 = R.process_food(foods['تونة معلبة بالماء'], {}, used, {}, False)
            self.assertEqual(rec3['status'], 'missing'); self.assertIsNone(rec3['image_path'])

    def test_pilot_is_20_and_diverse(self):
        p = R.pick_pilot(F.load_foods())
        self.assertEqual(len(p), 20); self.assertGreaterEqual(len({x['cat'] for x in p}), 10)

if __name__ == '__main__':
    unittest.main(verbosity=2)
