"""Prepare a standalone CustomAuth XML fragment; never edits an installed SDK."""
import argparse
import os
from pathlib import Path
from urllib.parse import urlsplit
import xml.etree.ElementTree as ET
from .photon_auth import TOKEN

def fragment(callback_url,callback_key):
    parsed=urlsplit(callback_url)
    if (parsed.username or parsed.password or parsed.query or parsed.fragment
        or parsed.path!='/photon/auth'
        or not (parsed.scheme=='https' and parsed.hostname
                or parsed.scheme=='http' and parsed.hostname=='127.0.0.1')):
        raise ValueError('Use HTTPS or literal loopback HTTP, ending in /photon/auth')
    if not TOKEN.fullmatch(callback_key):raise ValueError('Invalid callback key')
    root=ET.Element('CustomAuth',Enabled='true',AllowAnonymous='false')
    providers=ET.SubElement(root,'AuthProviders')
    provider=ET.SubElement(providers,'AuthProvider',Name='Custom',AuthenticationType='0',
                           AuthUrl=callback_url,RejectIfUnavailable='true')
    ET.SubElement(provider,'CustomAttributes',bridgeKey=callback_key)
    ET.indent(root)
    return ET.tostring(root,encoding='unicode')+'\n'

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--callback-url',default='http://127.0.0.1:8767/photon/auth')
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    text=fragment(args.callback_url,os.environ.pop('SAOMD_PHOTON_CALLBACK_KEY',''))
    with args.output.open('x',encoding='utf-8') as target:target.write(text)

if __name__=='__main__':main()
