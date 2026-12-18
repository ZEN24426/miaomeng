import json, collections
d=json.load(open('facts.full.json'))
E=[(a,b) for a,b,_ in d['pkg_edge_list']]
mod=dict(d['pkg_module'])
mods=sorted(set(mod.values())); I={m:i for i,m in enumerate(mods)}
n=len(mods)
w=[[0]*n for _ in range(n)]
pairs=collections.defaultdict(list)
for a,b in E:
    ma,mb=mod[a],mod[b]
    if ma!=mb:
        w[I[ma]][I[mb]]+=1
        pairs[(ma,mb)].append((a,b))
tot=sum(sum(r) for r in w)
# DP：S=已排在前面的模块集合，加模块 m 的"前向收益" = 从 m 指向 S 的边（m 在后，边向后）
NEG=-1
best=[-1]*(1<<n); best[0]=0; par={}
for S in range(1<<n):
    if best[S]<0: continue
    for m in range(n):
        if S>>m&1: continue
        gain=sum(w[m][k] for k in range(n) if S>>k&1)
        T=S|1<<m
        if best[S]+gain>best[T]: best[T]=best[S]+gain; par[T]=(S,m)
keep=best[(1<<n)-1]
print("模块间包边总数 = %d；可保留（顺向）= %d；⇒ 必须切断/换向的最少边数 = %d（%.1f%%）"
      % (tot,keep,tot-keep,100.0*(tot-keep)/tot))
# 还原顺序
S=(1<<n)-1; order=[]
while S:
    P,m=par[S]; order.append(mods[m]); S=P
order.reverse(); pos={m:i for i,m in enumerate(order)}
print("最优层序：", ' < '.join(order))
cut=[]
for (a,b),ps in pairs.items():
    # 层序里靠前的=底层；a 比 b 更靠前却指向 b ⇒ 这是逆向边，必须切。
    # （原写法 pos[a]>pos[b] 恰好把"顺向可保留"当成了切边清单：标题数对、明细反，
    #   和归档件 mas_cut.json 的 10 组/20 条对不上才暴露。）
    if pos[a]<pos[b]: cut.append((len(ps),a,b))
cut.sort(reverse=True)
print("\n按此层序需要切断的模块对（边数降序）：")
for c,a,b in cut: print("   %-16s → %-16s  %d 条" % (a,b,c))
print("合计 %d 条" % sum(c for c,_,_ in cut))
# 自校对：明细合计必须等于标题的最小割数。方向写反过一次（列成顺向清单，合计 624 vs 标题 13），
# 那时脚本照样"跑通并打印"——只有这条断言能拦住它。
assert sum(c for c, _, _ in cut) == tot - keep, ("明细合计 != 标题割数，方向过滤漂了",
                                                sum(c for c, _, _ in cut), tot - keep)
top=collections.Counter()
for c,a,b in cut:
    for p in pairs[(a,b)]: top[p[0]]+=1
print("\n被牵连最多的源包（这些就是要拆分/上移的对象）：")
for p,c in top.most_common(12): print("   %-40s %d" % (p.replace('mihomo.',''),c))
tgt=collections.Counter()
for c,a,b in cut:
    for p in pairs[(a,b)]: tgt[p[1]]+=1
print("被牵连最多的被引包：")
for p,c in tgt.most_common(12): print("   %-40s %d" % (p.replace('mihomo.',''),c))
# 落机读件：#113 工单逐条处置的输入。此前 mas_cut.json 由一次性 heredoc 现做，
# 换人按工单复跑只能拿到 stdout、拿不到这份件 ⇒ 采集/判定/凭据必须同源于脚本。
json.dump({"order": order,
           "cut": [{"from": a, "to": b, "n": len(pairs[(a, b)]),
                    "pairs": [list(x) for x in pairs[(a, b)]]}
                   for c, a, b in cut]},
          open('mas_cut.json', 'w'), ensure_ascii=False, indent=1)
print("\nMAS 已写 mas_cut.json（order + %d 组切边）" % len(cut))
