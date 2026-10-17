import unittest
import xml.etree.ElementTree as ET
from backend.private_town.photon_config import fragment

class ConfigTests(unittest.TestCase):
    def test_rejects_anonymous_and_unavailable_provider(self):
        root=ET.fromstring(fragment('http://127.0.0.1:8767/photon/auth','k'*43))
        self.assertEqual(root.attrib,{'Enabled':'true','AllowAnonymous':'false'})
        provider=root.find('AuthProviders/AuthProvider')
        self.assertEqual(provider.get('RejectIfUnavailable'),'true')
        self.assertEqual(provider.get('AuthenticationType'),'0')
        self.assertEqual(provider.find('CustomAttributes').get('bridgeKey'),'k'*43)
    def test_rejects_plaintext_remote_and_parameter_injection(self):
        for url in ('http://192.168.1.2/photon/auth','https://user:pass@host/photon/auth',
                    'https://host/photon/auth?bridgeKey=other','https://host/wrong'):
            with self.assertRaises(ValueError):fragment(url,'k'*43)

if __name__=='__main__':unittest.main()
