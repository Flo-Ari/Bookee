import hashlib
import tempfile
import unittest
from pathlib import Path
from PIL import Image
from brand_icon import MASTER, apply_android, apply_web

class BrandIconTest(unittest.TestCase):
    def test_platform_assets_are_generated_from_unchanged_master(self):
        before=hashlib.sha256(MASTER.read_bytes()).digest()
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            apply_android(root/'res')
            apply_web(root/'web')
            for path,size in (
                ('res/mipmap-mdpi/ic_launcher.png',48),
                ('res/mipmap-xxxhdpi/ic_launcher_round.png',192),
                ('res/drawable-nodpi/bookee_icon_foreground.png',432),
                ('web/icons/Icon-512.png',512),
                ('web/icons/Icon-maskable-192.png',192)):
                with Image.open(root/path) as image:
                    self.assertEqual(image.size,(size,size))
                    self.assertEqual(image.mode,'RGB')
                    self.assertGreater(len(image.getcolors(maxcolors=size*size)),16)
            self.assertIn('bookee_icon_foreground',(root/'res/mipmap-anydpi-v26/ic_launcher.xml').read_text())
        self.assertEqual(before,hashlib.sha256(MASTER.read_bytes()).digest())
