import os
import re
import sys

# 坑 529 结转处置：把所有"自带 runuser 却没有身份闸"的腿补齐。
# 插入位置固定在首个 `run(){...}` 定义之后 —— 闸要用 run() 自检通道，写在前头就引用了未定义的函数。
BLOCK = '''# 坑 529 处置：本腿自带 runuser ⇒ 必须 root 启动，非 root 时 run() 只吐
# `runuser: may not be used by non-root users`（无 error 字样），会被下游判据读成假裁决。
if [ "$(id -u)" != 0 ]; then
  echo "FATAL 本脚本内部自带 runuser，必须以 root 启动（坑 529）uid=$(id -u)"; exit 1
fi
run "true" >/dev/null 2>&1 || { echo "FATAL runuser -u zen 通道不通（坑 529）"; exit 1; }
'''

MARK = '坑 529 处置：本腿自带 runuser'
targets = sys.argv[1:]
for p in targets:
    s = open(p, encoding='utf-8').read()
    if MARK in s:
        print('SKIP 已有闸 %s' % p)
        continue
    m = re.search(r'^run\(\).*$\n', s, re.M)
    if not m:
        print('NORUN 找不到 run() 定义，需人工放闸：%s' % p)
        continue
    st = os.stat(p)
    s = s[:m.end()] + BLOCK + s[m.end():]
    open(p, 'w', encoding='utf-8').write(s)
    os.chown(p, st.st_uid, st.st_gid)
    print('PATCH %s（闸插在 run() 之后第 %d 行）' % (p, s[:m.end() + len(BLOCK)].count('\n')))
