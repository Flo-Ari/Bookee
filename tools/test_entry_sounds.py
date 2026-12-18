import unittest
from pathlib import Path
import struct
import wave

class EntrySoundsTest(unittest.TestCase):
    def test_dry_short_distinct_pcm_assets(self):
        root=Path(__file__).resolve().parents[1]/"assets/sounds"
        durations=[]
        content=set()
        for name in ("open","category","amount","note","complete"):
            with wave.open(str(root/f"{name}.wav"),"rb") as f:
                self.assertEqual((f.getnchannels(),f.getsampwidth(),f.getframerate()),(1,2,24000))
                durations.append(f.getnframes()/f.getframerate())
                raw=f.readframes(f.getnframes())
                content.add(raw)
                samples=struct.unpack(f"<{len(raw)//2}h",raw)
                self.assertGreater(max(map(abs,samples)),10000)
                self.assertLess(max(map(abs,samples)),30000)
                self.assertEqual(samples[0],0)
        self.assertTrue(all(.02 <= x < .1 for x in durations[:-1]))
        self.assertTrue(max(durations[:-1]) < durations[-1] < .2)
        self.assertEqual(len(content),5)

if __name__=="__main__":
    unittest.main()
