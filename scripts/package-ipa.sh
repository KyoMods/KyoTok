#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
export THEOS=${THEOS:-$(realpath .theos)}
if [[ -d "$THEOS/toolchain/kyo-swift58/linux/iphone/bin" ]]; then
    export PATH="$THEOS/toolchain/kyo-swift58/linux/iphone/bin:$PATH"
elif [[ -d "$THEOS/toolchain/linux/iphone/bin" ]]; then
    export PATH="$THEOS/toolchain/linux/iphone/bin:$PATH"
fi
sourceIPA="${1:-${SOURCE_IPA:-$root/TikTok_48.3.0.ipa}}"
bundle_id="${BUNDLE_ID:-app.kyotok.ios}"
if [[ ! -f "$sourceIPA" ]]; then
    printf 'Source IPA not found: %s\n' "$sourceIPA" >&2
    exit 1
fi
out="$root/build/theos"
scripts/build-theos.sh
ldid -r "$out/KyoTok.dylib"
tmp=$(mktemp -d "$out/pack.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
app=Payload/TikTok.app
main=$app/TikTok
lib=$app/Frameworks/KyoTok.dylib
unzip -q "$sourceIPA" "$main" "$app/Info.plist"
mkdir -p "$app/Frameworks"
cp "$out/KyoTok.dylib" "$lib"
ldid -r "$main"
app_version=$(python3 - "$main" "$app/Info.plist" "$root/assets/icons" "$app" "$sourceIPA" "$bundle_id" <<'PY'
import sys,struct,zlib,plistlib,pathlib,subprocess,tempfile,zipfile,io,re
exe,info,icons_dir,app_dir,source_ipa=map(pathlib.Path,sys.argv[1:6])
bundle_id=sys.argv[6]
orig_bundle_id='com.zhiliaoapp.musically'
assert re.fullmatch(r'[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+', bundle_id), f'Invalid BUNDLE_ID: {bundle_id}'
p=plistlib.loads(info.read_bytes())
assert p['CFBundleIdentifier']==orig_bundle_id
ver=str(p['CFBundleShortVersionString'])
assert ver in ('48.2.0', '48.3.0'), f'Unsupported TikTok version: {ver}'
cur_min = tuple(int(x) for x in str(p.get('MinimumOSVersion', '0')).split('.'))
if cur_min < (16, 0):
    p['MinimumOSVersion'] = '16.0'
p['CFBundleDisplayName'] = 'KyoTok'
p['CFBundleName'] = 'KyoTok'
if bundle_id != orig_bundle_id:
    p['CFBundleIdentifier'] = bundle_id
    plugin_prefix = f'{app_dir.as_posix()}/PlugIns/'
    orig_ext_prefix = f'{orig_bundle_id}.'
    with zipfile.ZipFile(source_ipa, 'r') as pz:
        for name in sorted(pz.namelist()):
            if name.startswith(plugin_prefix) and name.endswith('.appex/Info.plist') and name.count('/') == 4:
                ep = plistlib.loads(pz.read(name))
                old_id = ep['CFBundleIdentifier']
                assert old_id.startswith(orig_ext_prefix), f'Unexpected extension bundle ID in {name}: {old_id}'
                ep['CFBundleIdentifier'] = f'{bundle_id}.{old_id[len(orig_ext_prefix):]}'
                out_path = pathlib.Path(name)
                out_path.parent.mkdir(parents=True, exist_ok=True)
                out_path.write_bytes(plistlib.dumps(ep, fmt=plistlib.FMT_BINARY))

# Render KyoTok SVG icons as opaque RGB PNGs, make Classic the primary icon,
# and preserve the stock TikTok icon as an alternate icon.
svg_files = sorted(icons_dir.glob('*.svg')) if icons_dir.is_dir() else []
if svg_files:
    from PIL import Image
    iphone_icons = p.setdefault('CFBundleIcons', {})
    iphone_alt = iphone_icons.setdefault('CFBundleAlternateIcons', {})
    ipad_icons = p.setdefault('CFBundleIcons~ipad', {})
    ipad_alt = ipad_icons.setdefault('CFBundleAlternateIcons', {})

    def save_opaque_png(img, out_path):
        rgba = img.convert('RGBA')
        bg = Image.new('RGBA', rgba.size, (0, 0, 0, 255))
        flat = Image.alpha_composite(bg, rgba).convert('RGB')
        flat.save(out_path, format='PNG', optimize=True)

    def decode_png_opaque(data):
        if data[:8] != b'\x89PNG\r\n\x1a\n':
            return Image.open(io.BytesIO(data)).convert('RGB')
        pos = 8
        ihdr = None
        idat = bytearray()
        is_cgbi = False
        while pos < len(data):
            length, ctype = struct.unpack('>I4s', data[pos:pos+8])
            chunk = data[pos+8:pos+8+length]
            pos += 12 + length
            if ctype == b'CgBI':
                is_cgbi = True
            elif ctype == b'IHDR':
                ihdr = chunk
            elif ctype == b'IDAT':
                idat.extend(chunk)
            elif ctype == b'IEND':
                break
        if not is_cgbi:
            img = Image.open(io.BytesIO(data)).convert('RGBA')
            bg = Image.new('RGBA', img.size, (0, 0, 0, 255))
            return Image.alpha_composite(bg, img).convert('RGB')
        w, h, bit_depth, color_type, _, _, interlace = struct.unpack('>IIBBBBB', ihdr)
        assert bit_depth == 8 and color_type == 6 and interlace == 0
        raw = zlib.decompress(bytes(idat), -15)
        bpp = 4
        stride = w * bpp
        prev = bytearray(stride)
        rows = []
        off = 0
        for _ in range(h):
            ftype = raw[off]
            off += 1
            row = bytearray(raw[off:off+stride])
            off += stride
            if ftype == 1:
                for i in range(bpp, stride):
                    row[i] = (row[i] + row[i - bpp]) & 0xff
            elif ftype == 2:
                for i in range(stride):
                    row[i] = (row[i] + prev[i]) & 0xff
            elif ftype == 3:
                for i in range(stride):
                    left = row[i - bpp] if i >= bpp else 0
                    row[i] = (row[i] + ((left + prev[i]) >> 1)) & 0xff
            elif ftype == 4:
                for i in range(stride):
                    a = row[i - bpp] if i >= bpp else 0
                    b = prev[i]
                    c = prev[i - bpp] if i >= bpp else 0
                    pr_val = a + b - c
                    pa, pb, pc = abs(pr_val - a), abs(pr_val - b), abs(pr_val - c)
                    pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                    row[i] = (row[i] + pr) & 0xff
            elif ftype != 0:
                raise ValueError(f'Unsupported PNG filter: {ftype}')
            prev = row
            # Apple CgBI stores premultiplied BGRA; over black, RGB is simply swapped B/R.
            rgb = bytearray(w * 3)
            for x in range(w):
                rgb[x*3] = row[x*4 + 2]
                rgb[x*3 + 1] = row[x*4 + 1]
                rgb[x*3 + 2] = row[x*4]
            rows.append(bytes(rgb))
        return Image.frombytes('RGB', (w, h), b''.join(rows))

    with zipfile.ZipFile(source_ipa, 'r') as sz:
        stock_2x_name = 'Payload/TikTok.app/TikTok_AppIcon2660x60@2x.png'
        stock_ipad_name = 'Payload/TikTok.app/TikTok_AppIcon2676x76@2x~ipad.png'
        if stock_2x_name in sz.namelist() and stock_ipad_name in sz.namelist():
            stock_2x = decode_png_opaque(sz.read(stock_2x_name))
            stock_ipad = decode_png_opaque(sz.read(stock_ipad_name))
            stock_3x = stock_ipad.resize((180, 180), Image.Resampling.LANCZOS)
            stock_2x.save(app_dir / 'KyoTokIcon_TikTok60x60@2x.png', format='PNG', optimize=True)
            stock_3x.save(app_dir / 'KyoTokIcon_TikTok60x60@3x.png', format='PNG', optimize=True)
            stock_ipad.save(app_dir / 'KyoTokIcon_TikTok76x76@2x~ipad.png', format='PNG', optimize=True)
            iphone_alt['KyoTokIcon_TikTok'] = {
                'CFBundleIconFiles': ['KyoTokIcon_TikTok60x60'],
                'UIPrerenderedIcon': True,
            }
            ipad_alt['KyoTokIcon_TikTok'] = {
                'CFBundleIconFiles': ['KyoTokIcon_TikTok60x60', 'KyoTokIcon_TikTok76x76'],
                'UIPrerenderedIcon': True,
            }

    with tempfile.TemporaryDirectory() as rtmp:
        rtmp_path = pathlib.Path(rtmp)
        for svg in svg_files:
            name = svg.stem
            key = f'KyoTokIcon_{name}'
            sizes = (
                (f'{key}60x60@2x.png', 120),
                (f'{key}60x60@3x.png', 180),
                (f'{key}76x76@2x~ipad.png', 152),
            )
            for out_name, px in sizes:
                raw_png = rtmp_path / out_name
                subprocess.run(['rsvg-convert', '-w', str(px), '-h', str(px), str(svg), '-o', str(raw_png)], check=True)
                save_opaque_png(Image.open(raw_png), app_dir / out_name)
            # Omit CFBundleIconName so iOS loads the loose PNG files directly rather than Assets.car.
            if name == 'Classic':
                iphone_icons['CFBundlePrimaryIcon'] = {
                    'CFBundleIconFiles': [f'{key}60x60'],
                    'UIPrerenderedIcon': True,
                }
                ipad_icons['CFBundlePrimaryIcon'] = {
                    'CFBundleIconFiles': [f'{key}60x60', f'{key}76x76'],
                    'UIPrerenderedIcon': True,
                }
                iphone_alt.pop(key, None)
                ipad_alt.pop(key, None)
            else:
                iphone_alt[key] = {
                    'CFBundleIconFiles': [f'{key}60x60'],
                    'UIPrerenderedIcon': True,
                }
                ipad_alt[key] = {
                    'CFBundleIconFiles': [f'{key}60x60', f'{key}76x76'],
                    'UIPrerenderedIcon': True,
                }

info.write_bytes(plistlib.dumps(p,fmt=plistlib.FMT_BINARY))
b=bytearray(exe.read_bytes())
magic,cpu,_,kind,n,size=struct.unpack_from('<6I',b)
assert (magic,cpu,kind)==(0xfeedfacf,0x100000c,2)
path=b'@executable_path/Frameworks/KyoTok.dylib\0'
length=(24+len(path)+7)&~7
end=32+size
pos=32
limit=len(b)
for _ in range(n):
    cmd,count=struct.unpack_from('<II',b,pos)
    assert count>=8 and cmd!=0x1d
    if cmd==0x2c: assert struct.unpack_from('<I',b,pos+16)[0]==0
    if cmd==0x19:
        for i in range(struct.unpack_from('<I',b,pos+64)[0]):
            off=struct.unpack_from('<I',b,pos+72+i*80+48)[0]
            if off: limit=min(limit,off)
    pos+=count
assert pos==end and end+length<=limit and not any(b[end:end+length]) and path not in b
struct.pack_into('<II',b,16,n+1,size+length)
struct.pack_into('<6I',b,end,0xc,length,24,2,0,0)
b[end+24:end+24+len(path)]=path
exe.write_bytes(b)
print(ver)
PY
)
icon_files=()
while IFS= read -r -d '' f; do
    icon_files+=("$f")
done < <(find "$app" -maxdepth 1 -name 'KyoTokIcon_*.png' -print0 | sort -z)
plugin_infos=()
if [[ -d "$app/PlugIns" ]]; then
    while IFS= read -r -d '' f; do
        plugin_infos+=("$f")
    done < <(find "$app/PlugIns" -mindepth 2 -maxdepth 2 -name 'Info.plist' -print0 | sort -z)
fi
# Strip the old signing metadata from all nested framework and extension executables.
# The resulting archive can be signed as a unit with the installer's own profile.
python3 - "$sourceIPA" "$app" > nested-executables.list <<'PYCODE'
import plistlib, sys, zipfile
source, app = sys.argv[1:]
with zipfile.ZipFile(source) as ipa:
    names = set(ipa.namelist())
    binaries = set()
    for name in names:
        if not name.startswith(f'{app}/'):
            continue
        if name.endswith(('.appex/Info.plist', '.framework/Info.plist')):
            executable = plistlib.loads(ipa.read(name))['CFBundleExecutable']
            assert executable and '/' not in executable and executable not in ('.', '..')
            path = name.rsplit('/', 1)[0] + '/' + executable
            assert path in names, f'Bundle executable missing: {path}'
            binaries.add(path)
        elif name.endswith('.dylib'):
            binaries.add(name)
    for path in sorted(binaries):
        sys.stdout.buffer.write(path.encode('utf-8') + b'\0')
PYCODE
nested_executables=()
while IFS= read -r -d '' executable; do
    unzip -q "$sourceIPA" "$executable"
    ldid -r "$executable"
    nested_executables+=("$executable")
done < nested-executables.list

replacements=("$main" "$lib" "$app/Info.plist" "${plugin_infos[@]}" "${icon_files[@]}" "${nested_executables[@]}")
if command -v zip >/dev/null 2>&1; then
    if zip -q "$sourceIPA" --out unsigned.ipa -d "$app/*_CodeSignature/*" "$app/*embedded.mobileprovision"; then
        :
    else
        result=$?
        if [[ "$result" -ne 12 ]]; then exit "$result"; fi
        cp -- "$sourceIPA" unsigned.ipa
    fi
    zip -q unsigned.ipa "${replacements[@]}"
else
    python3 - "$sourceIPA" unsigned.ipa "$app" "${replacements[@]}" <<'PYCODE'
import os, shutil, sys, zipfile
src_path, dst_path, app_prefix, *replacements = sys.argv[1:]
replace_set = set(replacements)
with zipfile.ZipFile(src_path, 'r') as zin, zipfile.ZipFile(dst_path, 'w') as zout:
    for info in zin.infolist():
        name = info.filename
        if name in replace_set or (name.startswith(f'{app_prefix}/') and
                                   ('/_CodeSignature/' in name or name.endswith('/embedded.mobileprovision'))):
            continue
        with zin.open(info) as src, zout.open(info, 'w') as dst:
            shutil.copyfileobj(src, dst)
    for rel in replacements:
        zout.write(rel, rel, compress_type=zipfile.ZIP_DEFLATED)
PYCODE
fi
if [[ "${#icon_files[@]}" -gt 0 ]]; then
    for icon_rel in "${icon_files[@]}"; do
        test "$(zipinfo -1 unsigned.ipa | grep -Fxc "$icon_rel")" -eq 1
    done
fi
python3 - unsigned.ipa "$app" "$bundle_id" "$main" "$lib" "${nested_executables[@]}" <<'PY'
import sys, zipfile, plistlib, struct
ipa_path, app_rel, expected_id, *executables = sys.argv[1:]
with zipfile.ZipFile(ipa_path, 'r') as z:
    main_p = plistlib.loads(z.read(f'{app_rel}/Info.plist'))
    assert main_p['CFBundleIdentifier'] == expected_id, f'Unexpected main bundle ID: {main_p["CFBundleIdentifier"]}'
    assert main_p['CFBundleDisplayName'] == main_p['CFBundleName'] == 'KyoTok'
    assert main_p['CFBundleExecutable'] == 'TikTok'
    prefix = f'{app_rel}/PlugIns/'
    for name in sorted(z.namelist()):
        if name.startswith(f'{app_rel}/'):
            assert '/_CodeSignature/' not in name and not name.endswith('/embedded.mobileprovision'), name
        if name.startswith(prefix) and name.endswith('.appex/Info.plist') and name.count('/') == 4:
            ep = plistlib.loads(z.read(name))
            eid = ep['CFBundleIdentifier']
            assert eid.startswith(f'{expected_id}.'), f'Unexpected extension bundle ID in {name}: {eid}'
    for name in executables:
        with z.open(name) as f:
            magic, cpu, _, _, count, size, _, _ = struct.unpack('<8I', f.read(32))
            assert (magic, cpu) == (0xfeedfacf, 0x100000c), f'Unexpected Mach-O type: {name}'
            assert count <= size // 8 and size <= z.getinfo(name).file_size - 32, name
            commands = f.read(size)
        offset = 0
        for _ in range(count):
            cmd, length = struct.unpack_from('<2I', commands, offset)
            assert cmd != 0x1d, f'Unexpected LC_CODE_SIGNATURE: {name}'
            assert length >= 8 and offset + length <= size, f'Malformed load command: {name}'
            offset += length
        assert offset == size, f'Malformed load command table: {name}'
PY
unzip -tq unsigned.ipa
unzip -p unsigned.ipa "$main" | cmp - "$main"
unzip -p unsigned.ipa "$lib" | cmp - "$out/KyoTok.dylib"
if zipinfo -l unsigned.ipa | awk '$1 ~ /^l/ {found=1} END {exit !found}'; then
    echo 'Unexpected symlink in IPA' >&2
    exit 1
fi
test "$(zipinfo -1 unsigned.ipa | grep -Fc "$lib")" -eq 1
otool -D "$lib" | grep -Fx '@executable_path/Frameworks/KyoTok.dylib'
otool -L "$lib" | awk 'NR > 2 && $1 !~ /^\/(usr\/lib|System\/Library)\// {bad=1; print > "/dev/stderr"} END {exit bad}'
otool -L "$main" > "$out/app-load.txt"
grep -F '@executable_path/Frameworks/KyoTok.dylib ' "$out/app-load.txt"
cd "$out"
{
    lipo -info KyoTok.dylib
    otool -L KyoTok.dylib
    otool -l KyoTok.dylib | grep -E 'minos |sdk |__mod_init_func'
} > verification.txt
out_ipa="KyoTok-${app_version}-inject-only-unsigned.ipa"
mv "$tmp/unsigned.ipa" "$out_ipa"
sha256sum "$out_ipa"
