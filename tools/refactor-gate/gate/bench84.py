import os
import resource
import subprocess
import sys

# 用法：bench84.py <hit|miss|cached> <bin>
# 每个臂单独起一次进程：RUSAGE_CHILDREN 的 ru_maxrss 是"历次子进程峰值"的累计量，
# 同一个 python 里连着跑三臂会把后两臂的 maxrss 读成前一臂的峰值 ⇒ 必须一臂一进程。
arm = sys.argv[1]
binary = sys.argv[2]
os.environ["CJ_BENCH84"] = "1"
before = resource.getrusage(resource.RUSAGE_CHILDREN)
out = subprocess.run([binary, arm], capture_output=True, text=True)
after = resource.getrusage(resource.RUSAGE_CHILDREN)
sink = ""
nsop = ""
for line in out.stdout.splitlines():
    if line.startswith("SINK="):
        sink = line.split("=", 1)[1]
    if line.startswith("single"):
        nsop = line.split("nsop=")[1]
print(
    "arm=%s rc=%d nsop=%s sink=%s maxrss_kb=%d minflt=%d majflt=%d"
    % (
        arm,
        out.returncode,
        nsop,
        sink,
        after.ru_maxrss,
        after.ru_minflt - before.ru_minflt,
        after.ru_majflt - before.ru_majflt,
    )
)
