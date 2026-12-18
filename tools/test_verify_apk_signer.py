import unittest
from verify_apk_signer import fingerprint

class VerifySigner(unittest.TestCase):
    def test_formats(self):
        sha='a'*64
        self.assertEqual(fingerprint(f'Number of signers: 1\nV2 Signer: certificate SHA-256 digest: {sha}\n'),sha)
        self.assertEqual(fingerprint(f'Number of signers: 1\nSigner #1 certificate SHA-256 digest: {sha}\n'),sha)
        self.assertEqual(fingerprint(f'Number of signers: 1\nV2 Signer: certificate SHA-256 digest: {sha}\nV3 Signer: certificate SHA-256 digest: {sha}\n'),sha)
    def test_rejects_invalid_reports(self):
        for report in ('Number of signers: 2\n', 'Number of signers: 1\n', 'Number of signers: 1\nV2 Signer: certificate SHA-256 digest: '+'a'*64+'\nV3 Signer: certificate SHA-256 digest: '+'b'*64):
            with self.assertRaises(ValueError):
                fingerprint(report)

if __name__=='__main__':
    unittest.main()
