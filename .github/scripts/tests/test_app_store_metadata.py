import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[3]
LOCALE = ROOT / "app_store_assets" / "metadata" / "en-US"


class AppStoreMetadataTests(unittest.TestCase):
    def read(self, name):
        return (LOCALE / name).read_text(encoding="utf-8").strip()

    def test_required_files_are_present_and_nonempty(self):
        names = {
            "subtitle.txt",
            "name.txt",
            "description.txt",
            "keywords.txt",
            "promotional_text.txt",
            "release_notes.txt",
            "copyright.txt",
            "review_notes.txt",
            "support_url.txt",
            "marketing_url.txt",
            "privacy_url.txt",
        }
        for name in names:
            with self.subTest(name=name):
                self.assertTrue(self.read(name))

    def test_app_store_character_limits(self):
        limits = {
            "name.txt": 30,
            "subtitle.txt": 30,
            "description.txt": 4_000,
            "keywords.txt": 100,
            "promotional_text.txt": 170,
            "release_notes.txt": 4_000,
        }
        for name, limit in limits.items():
            with self.subTest(name=name):
                self.assertLessEqual(len(self.read(name)), limit)

    def test_keywords_are_comma_separated_without_spaces(self):
        keywords = self.read("keywords.txt")
        self.assertNotIn(", ", keywords)
        self.assertEqual(len(keywords.encode("utf-8")), len(keywords))

    def test_urls_use_https(self):
        for name in ("support_url.txt", "marketing_url.txt", "privacy_url.txt"):
            with self.subTest(name=name):
                self.assertTrue(self.read(name).startswith("https://"))


    def test_no_competitor_or_platform_names(self):
        text = " ".join(
            self.read(n).lower()
            for n in ("name.txt", "subtitle.txt", "keywords.txt", "description.txt")
        )
        for word in ("heads up", "android", "google play", "iphone 1", "free"):
            with self.subTest(word=word):
                self.assertNotIn(word, text)


if __name__ == "__main__":
    unittest.main()
