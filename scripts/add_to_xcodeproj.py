#!/usr/bin/env python3
"""Yeni Swift dosyalarını GelecekBilimdeApp.xcodeproj'a ekler (Xcode olmadan).

Kullanım: scripts/add_to_xcodeproj.py GelecekBilimdeApp/Scene/Podcast/PodcastView.swift ...
Dosyanın klasörü projede grup olarak yoksa grup oluşturulur (üst gruba bağlanır).
Zaten ekli dosyalar atlanır.
"""
import hashlib
import os
import re
import sys

PROJ = os.path.join(os.path.dirname(__file__), '..', 'GelecekBilimdeApp.xcodeproj', 'project.pbxproj')


def uid(seed: str) -> str:
    return hashlib.md5(seed.encode()).hexdigest()[:24].upper()


def main(paths):
    s = open(PROJ).read()
    # Ana grup: path = GelecekBilimdeApp
    for path in paths:
        rel = os.path.relpath(path, 'GelecekBilimdeApp') if path.startswith('GelecekBilimdeApp') else path
        parts = rel.split('/')
        name = parts[-1]
        if re.search(r'/\* %s \*/ = \{isa = PBXFileReference' % re.escape(name), s):
            print('zaten var:', name)
            continue
        # grup zinciri
        parent_id = re.search(r'(\w{24}) /\* GelecekBilimdeApp \*/ = \{\s*isa = PBXGroup;', s).group(1)
        for folder in parts[:-1]:
            m = None
            block = re.search(r'%s /\* [^*]+ \*/ = \{\s*isa = PBXGroup;\s*children = \((.*?)\);' % parent_id, s, re.S)
            for cid, cname in re.findall(r'(\w{24}) /\* ([^*]+) \*/', block.group(1)):
                if cname == folder and re.search(r'%s /\* %s \*/ = \{\s*isa = PBXGroup;' % (cid, re.escape(folder)), s):
                    m = cid
                    break
            if m is None:
                m = uid('group:' + '/'.join(parts[:parts.index(folder) + 1]))
                group = ('\t\t%s /* %s */ = {\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n\t\t\t);\n'
                         '\t\t\tpath = %s;\n\t\t\tsourceTree = "<group>";\n\t\t};\n') % (m, folder, folder)
                s = s.replace('/* End PBXGroup section */', group + '/* End PBXGroup section */', 1)
                s = re.sub(r'(%s /\* [^*]+ \*/ = \{\s*isa = PBXGroup;\s*children = \()' % parent_id,
                           lambda mm: mm.group(1) + '\n\t\t\t\t%s /* %s */,' % (m, folder), s, count=1)
            parent_id = m
        ref = uid('ref:' + rel)
        build = uid('build:' + rel)
        s = s.replace('/* End PBXFileReference section */',
                      '\t\t%s /* %s */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = %s; sourceTree = "<group>"; };\n'
                      '/* End PBXFileReference section */' % (ref, name, name), 1)
        s = s.replace('/* End PBXBuildFile section */',
                      '\t\t%s /* %s in Sources */ = {isa = PBXBuildFile; fileRef = %s /* %s */; };\n'
                      '/* End PBXBuildFile section */' % (build, name, ref, name), 1)
        s = re.sub(r'(%s /\* [^*]+ \*/ = \{\s*isa = PBXGroup;\s*children = \()' % parent_id,
                   lambda mm: mm.group(1) + '\n\t\t\t\t%s /* %s */,' % (ref, name), s, count=1)
        # Uygulama hedefinin Sources aşaması (ilk PBXSourcesBuildPhase)
        s = re.sub(r'(isa = PBXSourcesBuildPhase;\s*buildActionMask = \d+;\s*files = \()',
                   lambda mm: mm.group(1) + '\n\t\t\t\t%s /* %s in Sources */,' % (build, name), s, count=1)
        print('eklendi:', rel)
    open(PROJ, 'w').write(s)


if __name__ == '__main__':
    main(sys.argv[1:])
