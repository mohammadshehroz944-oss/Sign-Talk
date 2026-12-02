"""Build a source-only GitHub bundle. Does not initialize Git or publish files."""
from hashlib import sha256
import json
from pathlib import Path
import re
from zipfile import ZipFile, ZIP_DEFLATED, ZipInfo

from verify_assets import ROOT, verify

DIRECTORIES = ('mobile', 'CNN', 'FNN', 'tools', 'reports', 'docs', '.github')
ROOT_FILES = ('README.md', '.gitignore', '.gitattributes')
EXCLUDED_DIRS = {'.git', '.dart_tool', 'build', '.gradle', '.cxx', '.kotlin',
                 '.idea', '.vscode', '__pycache__', '.venv', 'venv'}
EXCLUDED_FILES = {'local.properties', 'key.properties', '.flutter-plugins-dependencies',
                  'GeneratedPluginRegistrant.java', '.DS_Store', 'Thumbs.db'}
EXCLUDED_SUFFIXES = {'.apk', '.aab', '.jks', '.keystore', '.pyc', '.pyo', '.hprof', '.iml'}


def source_files():
    for name in ROOT_FILES:
        yield ROOT / name
    for directory in DIRECTORIES:
        for path in sorted((ROOT / directory).rglob('*')):
            relative = path.relative_to(ROOT)
            if any(part in EXCLUDED_DIRS for part in relative.parts):
                continue
            if path.is_symlink():
                raise ValueError(f'Symlink in source package: {relative}')
            if not path.is_file():
                continue
            if (path.name in EXCLUDED_FILES or path.suffix in EXCLUDED_SUFFIXES or
                    path.name == '.env' or path.name.startswith('.env.')):
                continue
            yield path


def public_bytes(path):
    data = path.read_bytes()
    # Remove workstation-specific home paths from public evidence only.
    # Source code, notebooks, model files, and original scripts remain unchanged.
    if path.relative_to(ROOT).parts[0] == 'reports' and path.suffix in {'.md', '.json', '.log'}:
        content = data.decode('utf-8')
        content = content.replace(str(ROOT) + '/', '<project>/')
        content = re.sub(r'/home/[^/\s]+/', '<user-home>/', content)
        data = content.encode('utf-8')
    return data


def main():
    verification = verify()
    destination = ROOT / 'dist'
    destination.mkdir(exist_ok=True)
    archive = destination / 'sign-talk-github.zip'
    temporary = destination / 'sign-talk-github.new.zip'
    manifest = []
    with ZipFile(temporary, 'w', ZIP_DEFLATED, compresslevel=6) as output:
        for path in sorted(source_files()):
            relative = path.relative_to(ROOT).as_posix()
            data = public_bytes(path)
            if len(data) >= 100 * 1024 * 1024:
                raise ValueError(f'File exceeds regular GitHub limit: {relative}')
            info = ZipInfo('sign-talk/' + relative, (2026, 12, 2, 0, 0, 0))
            info.compress_type = ZIP_DEFLATED
            mode = 0o100755 if relative == 'mobile/android/gradlew' else 0o100644
            info.external_attr = mode << 16
            output.writestr(info, data)
            manifest.append({'path': relative, 'bytes': len(data), 'sha256': sha256(data).hexdigest()})
    with ZipFile(temporary) as output:
        bad = output.testzip()
        if bad:
            raise ValueError(f'Archive integrity error: {bad}')
        for item in manifest:
            if sha256(output.read('sign-talk/' + item['path'])).hexdigest() != item['sha256']:
                raise ValueError(f'Archive content mismatch: {item["path"]}')
    temporary.replace(archive)
    (destination / 'github-manifest.json').write_text(json.dumps({
        'asset_verification': verification, 'file_count': len(manifest),
        'archive_sha256': sha256(archive.read_bytes()).hexdigest(),
        'public_evidence_paths': 'Local home paths replaced with <user-home> or <project> in report text only.',
        'files': manifest,
    }, indent=2) + '\n')
    print(json.dumps({'archive': str(archive), 'files': len(manifest),
                      'bytes': archive.stat().st_size,
                      'sha256': sha256(archive.read_bytes()).hexdigest()}, indent=2))


if __name__ == '__main__':
    main()
