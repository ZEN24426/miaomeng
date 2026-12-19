// 批 184 前置探针（票 10 的 Q3/E6 盲区）：实测 Cangjie std.collection.HashMap 的迭代序，
// 为 185A 面新增判据 `marshal.order_multi` 选键集。
//
// 要答的问题只有一个：**把一组键按插入序灌进 HashMap 之后，迭代出来的顺序是什么**。
// 只有当它「≠ 插入序 且 ≠ 字典序」时，`order_multi` 才同时具备两条牙：
//   - D 臂（把 AnyMap 腿改走 sortKeys 字典序）会红它；
//   - F 臂（把 AnyMap 腿改成灌 HashMap 走桶序）也会红它。
// 若桶序恰好等于插入序，这条新判据就是纸牙（票 10 自己标了 `推断:`，坑 611 明令不许拿推断固化期望）。
//
// 口径：本探针**不依赖 mihomo**，只测 std 容器的行为；键集刻意分三类——
// 票 10 原文的 6 个离散单字符、面内既有的 2 键形状（z,a，用来复现"2 键为何不足"）、
// 以及真实 smux 块的键名（`marshalAnyMap` 在生产里实际会遇到的形态）。
//
// 【第 2 轮追加】第 1 轮的六组读数**全部** bucket==inserted ⇒ 光比"插入序 vs 桶序"分不开
// 两种机制：①HashMap 真按插入序迭代；②键集侥幸落桶有序。故加 **R 腿（反序插入对照）**：
//   - rev==reverse(fwd) ⇒ 迭代序跟着**插入**走（机制①，F 臂根本改不动输出序）；
//   - rev==fwd          ⇒ 迭代序只由**内容**决定（真桶序，需继续找散列键集）；
//   - 都不等            ⇒ 混合（扩容/碰撞影响），须逐个键集判。
// 另加 H 腿（大表 + 散列键名），排除"小表侥幸"。
package bucketprobe187
import std.collection.{HashMap, ArrayList}

func bucketOrder(keys: ArrayList<String>): ArrayList<String> {
    let m = HashMap<String, Int64>()
    for (i in 0..keys.size) {
        m.add(keys[i], Int64(i))
    }
    let out = ArrayList<String>()
    for ((k, _) in m) {
        out.add(k)
    }
    return out
}

func join(xs: ArrayList<String>): String {
    var s = ""
    for (x in xs) {
        s = s + x + ","
    }
    return s
}

func joinRev(xs: ArrayList<String>): String {
    var s = ""
    var i = xs.size - 1
    while (i >= 0) {
        s = s + xs[i] + ","
        i = i - 1
    }
    return s
}

func listOf(ks: Array<String>): ArrayList<String> {
    let keys = ArrayList<String>()
    for (k in ks) {
        keys.add(k)
    }
    return keys
}

func sortedCopy(keys: ArrayList<String>): ArrayList<String> {
    let c = keys.clone()
    c.sort()
    return c
}

func probe(label: String, ks: Array<String>): Unit {
    let keys = listOf(ks)
    let ins = join(keys)
    let dic = join(sortedCopy(keys))
    let buc = join(bucketOrder(keys))
    let neIns = buc != ins
    let neDic = buc != dic
    // 判定：三向不同的键集才是 order_multi 的合法载荷
    println("K ${label} n=${keys.size} inserted=${ins} lex=${dic} bucket=${buc} "
        + "bucket!=inserted=${neIns} bucket!=lex=${neDic} usable=${neIns && neDic}")
}

// R 腿：同一键集，正向插入与反向插入各迭代一次，用两个等式判机制
func rprobe(label: String, ks: Array<String>): Unit {
    let keys = listOf(ks)
    let revKeys = ArrayList<String>()
    var i = keys.size - 1
    while (i >= 0) {
        revKeys.add(keys[i])
        i = i - 1
    }
    let fwd = bucketOrder(keys)
    let rev = bucketOrder(revKeys)
    let followsInsertion = join(rev) == joinRev(fwd)
    let contentOnly = join(rev) == join(fwd)
    let verdict = if (followsInsertion && !contentOnly) { "insertion-order" }
        else if (contentOnly && !followsInsertion) { "content-bucket" }
        else if (followsInsertion && contentOnly) { "size<=1-trivial" }
        else { "mixed" }
    println("R ${label} n=${keys.size} fwd=${join(fwd)} revIns=${join(rev)} "
        + "revIns==reverse(fwd)=${followsInsertion} revIns==fwd=${contentOnly} verdict=${verdict}")
}

func hashKeys(n: Int64, salt: Int64): Array<String> {
    let out = ArrayList<String>()
    for (i in 0..n) {
        // 乘大素数取模再拼前后缀：键名彼此不相似，哈希散布应当比 n1..n12 更散
        let v = (i * 2654435761 + salt) % 1000003
        out.add("k${v}x${i}")
    }
    return out.toArray()
}

func wideProbe(label: String, n: Int64, salt: Int64): Unit {
    probe(label, hashKeys(n, salt))
    rprobe(label, hashKeys(n, salt))
}

main() {
    // 1) 票 10 原文给的 6 键（跨 ASCII 的离散单字符）
    probe("t10_six", ["m", "c", "x", "a", "q", "k"])
    rprobe("t10_six", ["m", "c", "x", "a", "q", "k"])
    // 2) 面内既有形状：2 键 z,a —— 用它复现"2 键挡不住桶序侥幸"
    probe("face_two", ["z", "a"])
    rprobe("face_two", ["z", "a"])
    // 3) 真实 smux 块键名（marshalAnyMap 在生产里的形态，7 键）
    probe("smux_keys", ["enabled", "protocol", "max-inbound-buffer", "max-outbound-buffer",
                        "keep-alive", "keep-alive-interval", "sub-pool"])
    rprobe("smux_keys", ["enabled", "protocol", "max-inbound-buffer", "max-outbound-buffer",
                         "keep-alive", "keep-alive-interval", "sub-pool"])
    // 4) 逐步加宽：看桶序从几键起稳定偏离插入序（8 / 10 / 12 键）
    probe("eight", ["b", "p", "d", "r", "f", "t", "h", "v"])
    rprobe("eight", ["b", "p", "d", "r", "f", "t", "h", "v"])
    probe("ten", ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"])
    rprobe("ten", ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"])
    probe("twelve", ["n1", "n2", "n3", "n4", "n5", "n6", "n7", "n8", "n9", "n10", "n11", "n12"])
    rprobe("twelve", ["n1", "n2", "n3", "n4", "n5", "n6", "n7", "n8", "n9", "n10", "n11", "n12"])
    // 5) H 腿：散列键名 + 跨过扩容边界（16 / 33 / 97 键），排除小表侥幸
    wideProbe("h16", 16, 7)
    wideProbe("h33", 33, 131)
    wideProbe("h97", 97, 9176)
    println("BUCKETPROBE: done")
}
