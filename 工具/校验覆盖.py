#!/usr/bin/env python3
"""打包前自检：找出你的旧版里有、但新包里被上游版覆盖掉的文件。
用法：python3 校验覆盖.py <你的旧版目录> <新包目录> <上游目录>
输出 OVERWRITTEN 表示你的版本被上游版顶掉了，需要人工决定。
"""
import os, sys, hashlib

def md5(p):
    h = hashlib.md5()
    with open(p, 'rb') as f:
        for b in iter(lambda: f.read(1 << 20), b''):
            h.update(b)
    return h.hexdigest()

old, new, up = sys.argv[1:4]
skip = {'build', '.git', 'backgrounds', 'soundeffect'}
bad = []
for root, dirs, files in os.walk(old):
    dirs[:] = [d for d in dirs if d not in skip]
    for f in files:
        if f.startswith('.') or f.endswith('.zip'):
            continue
        p = os.path.join(root, f)
        rel = os.path.relpath(p, old)
        n = os.path.join(new, rel)
        if not os.path.exists(n):
            print('MISSING   ', rel)
            continue
        if md5(p) == md5(n):
            continue
        u = os.path.join(up, rel)
        if os.path.exists(u) and md5(u) == md5(n):
            bad.append(rel)
print()
if bad:
    print('【被上游版覆盖了你的文件】%d 个：' % len(bad))
    for x in bad:
        print('  OVERWRITTEN', x)
else:
    print('OK：没有发现你的文件被上游版顶掉')
