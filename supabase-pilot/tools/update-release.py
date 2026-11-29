"""Sign and publish only the isolated Supabase desktop update channel."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import sys

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding
from cryptography.hazmat.primitives.serialization import pkcs12

ROOT = Path(__file__).resolve().parents[1]
REPOSITORY = 'windroye590-create/litakova-updates'
CHANNEL = 'litakova-supabase'
TAG = 'supabase-updates'
PUBLIC_KEY = ROOT.parent / 'release-tools/update-public.pem'
MAX_SIZE = 64 * 1024 * 1024
FIELDS = ['schema', 'channel'] + ['windows.' + name for name in ('code', 'name', 'file', 'size', 'sha256')]


def require(condition, message):
    if not condition:
        raise ValueError(message)


def metadata(code, version, filename, size, digest):
    require(type(code) is int and 0 < code <= 10000000, 'Invalid version code')
    require(isinstance(version, str) and re.fullmatch(r'0\.0\.[0-9]+', version) and len(version) <= 31, 'Invalid Supabase version')
    require(filename == 'Litakova-Komisiia-Supabase-' + version + '.exe', 'Unexpected update filename')
    require(type(size) is int and 0 < size <= MAX_SIZE, 'Invalid executable size')
    require(isinstance(digest, str) and re.fullmatch(r'[0-9a-f]{64}', digest), 'Invalid executable hash')
    return dict(code=code, name=version, file=filename, size=size, sha256=digest)


def make_catalog(key, windows):
    fields = {'schema': '1', 'channel': CHANNEL, **{'windows.' + k: str(v) for k, v in windows.items()}}
    payload = ''.join(k + '=' + fields[k] + '\n' for k in FIELDS).encode('ascii')
    signature = key.sign(payload, padding.PKCS1v15(), hashes.SHA256())
    return b'LKUPDATE1\n' + base64.b64encode(signature) + b'\n' + payload


def verify_catalog(wire, public_key=None):
    require(523 < len(wire) <= 16384, 'Invalid signed catalog size')
    parts = wire.split(b'\n', 2)
    require(len(parts) == 3 and parts[0] == b'LKUPDATE1' and len(parts[1]) == 512, 'Invalid signed catalog header')
    signature = base64.b64decode(parts[1], validate=True)
    key = public_key or serialization.load_pem_public_key(PUBLIC_KEY.read_bytes())
    require(key.key_size == 3072 and len(signature) == 384, 'Unexpected signing key')
    key.verify(signature, parts[2], padding.PKCS1v15(), hashes.SHA256())
    require(parts[2].endswith(b'\n'), 'Truncated catalog')
    pairs = [line.split('=', 1) for line in parts[2].decode('ascii').splitlines()]
    require(all(len(p) == 2 for p in pairs) and [p[0] for p in pairs] == FIELDS, 'Unexpected catalog fields')
    fields = dict(pairs)
    require(fields['schema'] == '1' and fields['channel'] == CHANNEL, 'Wrong update channel')
    require(re.fullmatch(r'[0-9]{1,8}', fields['windows.code']) and re.fullmatch(r'[0-9]{1,8}', fields['windows.size']), 'Invalid catalog numbers')
    return metadata(int(fields['windows.code']), fields['windows.name'], fields['windows.file'],
                    int(fields['windows.size']), fields['windows.sha256'])


def verify_bundle(directory):
    directory = Path(directory)
    wire = (directory / 'updates.txt').read_bytes()
    windows = verify_catalog(wire)
    require({p.name for p in directory.iterdir()} == {'updates.txt', windows['file']}, 'Unexpected public bundle contents')
    executable = directory / windows['file']
    require(executable.is_file() and not executable.is_symlink(), 'Expected a regular executable')
    raw = executable.read_bytes()
    require(raw[:2] == b'MZ' and len(raw) == windows['size'] and hashlib.sha256(raw).hexdigest() == windows['sha256'], 'Executable does not match its signed catalog')
    return windows, wire, raw


def sign(directory):
    sys.path.insert(0, str(ROOT.parent / 'release-tools'))
    from release_pipeline import load_key
    data, password = load_key()
    key, certificate, _ = pkcs12.load_key_and_certificates(data, password)
    require(certificate.public_key().public_bytes(serialization.Encoding.PEM, serialization.PublicFormat.SubjectPublicKeyInfo) == PUBLIC_KEY.read_bytes(), 'Installed public key differs from certificate')
    mode = json.loads((ROOT / 'build/client/client-mode.json').read_text())
    require(mode.get('autoUpdates') and mode['mode'] == 'catalog', 'Only the Supabase catalog client can be released')
    raw = (ROOT / 'build/client/build' / mode['executable']).read_bytes()
    windows = metadata(mode['versionCode'], mode['version'], 'Litakova-Komisiia-Supabase-' + mode['version'] + '.exe', len(raw), hashlib.sha256(raw).hexdigest())
    directory = Path(directory)
    directory.mkdir(parents=True, exist_ok=True)
    require(not any(directory.iterdir()), 'Sign into an empty output directory')
    (directory / windows['file']).write_bytes(raw)
    (directory / 'updates.txt').write_bytes(make_catalog(key, windows))
    verify_bundle(directory)
    print('Signed Supabase release', windows['name'], windows['sha256'])


def publish(directory, client=None):
    require(os.environ.get('GITHUB_REPOSITORY') == REPOSITORY and os.environ.get('GITHUB_REF') == 'refs/heads/pilot/supabase', 'Publication requires the Supabase branch in the original repository')
    commit = os.environ.get('GITHUB_SHA', '')
    require(re.fullmatch(r'[0-9a-f]{40}', commit), 'Missing source commit')
    windows, wire, raw = verify_bundle(directory)
    if client is None:
        sys.path.insert(0, str(ROOT.parent / 'release-tools'))
        from github_release import GitHub
        client = GitHub(REPOSITORY, os.environ.get('GITHUB_TOKEN'))
    stable = client.latest()
    require(stable and stable['tag_name'] != TAG, 'Expected the existing stable channel')
    release = client.find(TAG)
    if release is None:
        release = client.request('POST', '/releases', {'tag_name': TAG, 'target_commitish': commit,
            'name': 'Літакова Комісія · Supabase', 'draft': True, 'prerelease': False, 'make_latest': 'false'})
    release_id = release['id']
    assets = client.request('GET', '/releases/' + str(release_id) + '/assets?per_page=100')
    require(len(assets) < 100, 'Archive old version assets before the channel reaches 100 files')
    catalogs = [a for a in assets if a['name'] == 'updates.txt']
    require(len(catalogs) <= 1, 'Ambiguous published catalog')
    if catalogs:
        previous = verify_catalog(client.download(catalogs[0]))
        require(windows['code'] >= previous['code'], 'Refusing a version rollback')
        if windows['code'] == previous['code']:
            require(previous == windows and client.download(catalogs[0]) == wire, 'Increment version before publishing different code')
    matching = [a for a in assets if a['name'] == windows['file']]
    require(len(matching) <= 1, 'Ambiguous executable asset')
    if matching:
        require(client.download(matching[0]) == raw, 'Never overwrite an existing versioned executable')
    else:
        uploaded = client.upload(release_id, windows['file'], raw)
        require(client.download(uploaded) == raw, 'Uploaded executable failed readback')
    # The executable is immutable and fully verified before switching the small
    # signed manifest. A brief missing manifest is safe: clients keep their cache.
    if not catalogs or client.download(catalogs[0]) != wire:
        for asset in catalogs:
            client.delete_asset(asset)
        uploaded = client.upload(release_id, 'updates.txt', wire)
        require(client.download(uploaded) == wire, 'Uploaded catalog failed readback')
    client.request('PATCH', '/releases/' + str(release_id), {'draft': False, 'prerelease': False, 'make_latest': 'false',
        'name': 'Літакова Комісія · Supabase ' + windows['name'],
        'body': 'Окремий канал Supabase. Автоматичне завантаження; встановлення під час наступного запуску.\n\nВерсія: ' + windows['name'] + '\nДжерело: ' + commit + '\nSHA-256: ' + windows['sha256']})
    final = client.find(TAG)
    require(final and not final['draft'], 'Channel publication not confirmed')
    require(client.latest()['id'] == stable['id'], 'The stable release pointer changed unexpectedly')
    print('Published verified Supabase channel', windows['name'])
    receipt = {'version': windows['name'], 'code': windows['code'], 'sha256': windows['sha256'], 'sourceCommit': commit,
        'channelUrl': 'https://github.com/' + REPOSITORY + '/releases/tag/' + TAG,
        'downloadUrl': 'https://github.com/' + REPOSITORY + '/releases/download/' + TAG + '/' + windows['file'],
        'stableReleaseIdPreserved': stable['id']}
    (ROOT / 'evidence/update-publication.json').write_text(json.dumps(receipt, indent=2) + '\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('operation', choices=['sign', 'verify', 'publish'])
    parser.add_argument('--bundle', required=True)
    args = parser.parse_args()
    if args.operation == 'verify':
        windows, _, _ = verify_bundle(args.bundle)
        print('Verified signed Supabase bundle', windows['name'])
    elif args.operation == 'sign':
        sign(args.bundle)
    else:
        publish(args.bundle)
