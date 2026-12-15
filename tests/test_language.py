"""Keep native and offline visual resources aligned in both languages."""
from pathlib import Path
import json
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
GUIDE = ROOT / 'shared/guide'
HAN = re.compile(r'[\u3400-\u9fff]')


class LanguageTests(unittest.TestCase):
    def test_all_chinese_ui_strings_have_english_copy(self):
        translations = json.loads((GUIDE/'English.json').read_text())
        self.assertFalse([k for k, v in translations.items() if not v or HAN.search(v)])
        missing = []
        for directory, suffix in [('mac/App','*.swift'), ('android/app/src/main/java','*.java'),
                                  ('ios/DiveRelay','*.swift')]:
            for source in (ROOT/directory).rglob(suffix):
                for phrase in re.findall(r'"((?:[^"\\\n]|\\.)*)"',source.read_text()):
                    phrase = phrase.replace('\\n','\n')
                    if not HAN.search(phrase) or phrase in ('简体中文','语言 · 中文'):
                        continue
                    if phrase not in translations:
                        missing.append((source.name,phrase))
        self.assertEqual(missing, [])
        self.assertEqual(translations['一次有效  ·  %d:%02d'].count('%'),2)

    def test_guide_order_actions_and_art(self):
        chinese = json.loads((GUIDE/'steps.json').read_text())
        english = json.loads((GUIDE/'steps.en.json').read_text())
        self.assertEqual(len(chinese), len(english))
        self.assertFalse(HAN.search(json.dumps(english,ensure_ascii=False)))
        for zh,en in zip(chinese,english):
            self.assertEqual(zh.keys(),en.keys())
            self.assertEqual(zh['actions'],en['actions'])
            self.assertTrue(zh['help'])
            self.assertEqual([a['open'] for a in zh['help']],[b['open'] for b in en['help']])
            for a,b in zip(zh['help'],en['help']):
                self.assertTrue(HAN.search(a['body']) and HAN.search(a['title']))
                self.assertTrue(b['title'] and b['body'])
            self.assertEqual(zh['image'],en['image'])
            self.assertEqual(zh.get('examples'),en.get('examples'))
            for name in zh.get('examples',[]):
                self.assertNotEqual((GUIDE/(name+'.png')).read_bytes(), (GUIDE/'en'/(name+'.png')).read_bytes())
            self.assertTrue(HAN.search(zh['title']))
            images = [folder/(en['image']+'.png') for folder in [GUIDE,GUIDE/'en']]
            self.assertNotEqual(images[0].read_bytes(),images[1].read_bytes())

    def test_permission_strings_and_installer(self):
        for platform in ['mac/App','ios/DiveRelay']:
            def strings(lang):
                return (ROOT/platform/(lang+'.lproj')/'InfoPlist.strings').read_text()
            self.assertFalse(HAN.search(strings('en')))
            self.assertTrue(HAN.search(strings('zh-Hans')))
            self.assertEqual(*[set(re.findall(r'"(NS\w+UsageDescription)"',strings(lang)))
                               for lang in ('en','zh-Hans')])
        for file in ['finish.html','welcome.html','Localizable.strings']:
            self.assertFalse(HAN.search((ROOT/'mac/Installer/en.lproj'/file).read_text()))
            self.assertTrue(HAN.search((ROOT/'mac/Installer/zh-Hans.lproj'/file).read_text()))
