/*
 * gcspy.c —— LD_PRELOAD 探针：在不改一行内核代码的前提下，读仓颉运行时的 GC 计数。
 *
 * 为什么走 preload：计划 §Step 1 的 G4/G5 要求「UDP 腿 + GC 次数」，而 Step 1 的纪律是
 * 「只做门禁，不改一行内核代码」⇒ 不能往 harbor 里塞埋点。运行时符号本来就在被测进程里
 * （libcangjie-runtime.so 导出 CJ_MCC_GetGCCount / CJ_MCC_GetGCFreedSize / CJ_MCC_GetGCTimeUs），
 * 外部进程读不到，只能挂在同进程里。
 *
 * 三条实测出来的硬约束（都是踩过才知道的）：
 *  ① **必须 GCSPY_REQUIRE=1 才激活**：LD_PRELOAD 被腿里所有子进程继承（python/curl/shell），
 *     兜底 dlopen 会把整个仓颉运行时拉进每一个进程 —— 那既污染 HWM，又让 GC 次数变成
 *     探针自己造出来的东西（拿探针制造结果）。
 *  ② **constructor 里 dlsym(RTLD_DEFAULT) 拿不到符号**：preload 的 constructor 比运行时的先跑，
 *     同一句 dlsym 在普通进程里是 FOUND 的。所以必须显式 dlopen 兜底。
 *  ③ **不能只靠 exit 打点**：gperf 的 stopall 用 `kill -9`，destructor 和信号处理都不会跑
 *     ⇒ 必须周期落盘。GCSPY_OUT 指定的文件里每 GCSPY_MS 毫秒追加一行读数，
 *     腿结束取最后一行即「本腿生命周期内的累计 GC」。
 *
 * 只做读：绝不调用 CJ_MCC_InvokeGC / SetGCThreshold（那会改变被测行为）。
 * 计数语义（全局累计 or 每分配域累计）本版 SDK 文档没写清 ⇒ 三个原始值一律入档，
 * 探针里不做除法、不做百分比、不做"是否发生 GC"的判定。
 *
 * 编译：gcc -O2 -shared -fPIC -o gcspy.so gcspy.c -ldl -lpthread
 * 用法：LD_PRELOAD=$PWD/gcspy.so GCSPY_REQUIRE=1 GCSPY_LABEL=dl-r1-base-c \
 *        GCSPY_OUT=out/work/dl-r1-base-c.gc \
 *        harbor -d ... -f ... >leg.log 2>&1 &
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

typedef unsigned long long (*gc_getter_t)(void);
static gc_getter_t p_count, p_freed, p_time;
/* 试过 CJ_MCC_GetAllocatedHeapSize / GetRealHeapSize 做「自带正向对照」，实测不行：
   在本版 SDK 上它们返回 0 与 (ull)-2 哨兵 ⇒ 签名不是 `ull (void)`（多半要出参或句柄）。
   与其把垃圾值打进日志，不如留 count 一个数 + 明确的「自证存疑」行（见 gperf.sh collect）。 */
static gc_getter_t p_count, p_freed, p_time;
static const char *label = "run";
static const char *outfile;
static int active;

static void one(FILE *f, const char *why) {
    if (f == NULL) return;
    /* %llu 原值 + 时间戳：时间戳让「腿跑了多久、采样落没落全」可查 */
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    fprintf(f, "GCSPY %s %s t=%.3f count=%llu freed_bytes=%llu gc_time_us=%llu\n",
            label, why, ts.tv_sec + ts.tv_nsec / 1e9,
            p_count ? p_count() : 0ULL,
            p_freed ? p_freed() : 0ULL,
            p_time ? p_time() : 0ULL);
    fflush(f);
    if (f != stderr) fclose(f);
}

static void *poller(void *arg) {
    long ms = (long)(arg == NULL ? 1000L : *(long *)arg);
    for (;;) {
        if (outfile && *outfile) {
            FILE *f = fopen(outfile, "a");
            if (f) one(f, "tick");
        } else {
            one(stderr, "tick");
        }
        struct timespec s = {ms / 1000, (ms % 1000) * 1000000L};
        nanosleep(&s, NULL);
    }
    return NULL;
}

__attribute__((constructor)) static void init(void) {
    if (!getenv("GCSPY_REQUIRE")) return;      /* 约束 ① */
    const char *l = getenv("GCSPY_LABEL");
    if (l && *l) label = l;
    outfile = getenv("GCSPY_OUT");
    p_count = (gc_getter_t)dlsym(RTLD_DEFAULT, "CJ_MCC_GetGCCount");
    p_freed = (gc_getter_t)dlsym(RTLD_DEFAULT, "CJ_MCC_GetGCFreedSize");
    p_time = (gc_getter_t)dlsym(RTLD_DEFAULT, "CJ_MCC_GetGCTimeUs");
    if (p_count == NULL || p_freed == NULL) {   /* 约束 ② */
        const char *rp = getenv("GCSPY_RUNTIME");
        const char *use = (rp && *rp) ? rp : "libcangjie-runtime.so";
        void *h = dlopen(use, RTLD_NOW | RTLD_NOLOAD);
        if (h == NULL) h = dlopen(use, RTLD_NOW | RTLD_GLOBAL);
        if (h != NULL) {
            p_count = (gc_getter_t)dlsym(h, "CJ_MCC_GetGCCount");
            p_freed = (gc_getter_t)dlsym(h, "CJ_MCC_GetGCFreedSize");
            p_time = (gc_getter_t)dlsym(h, "CJ_MCC_GetGCTimeUs");
        }
    }
    if (p_count == NULL) {
        /* 拿不到就如实说，且**不静默写 0**：0 会被下游读成"这条腿一次 GC 都没发生" */
        fprintf(stderr, "GCSPY %s FATAL 运行时 GC 符号取不到：%s\n", label,
                dlerror() ? dlerror() : "no symbol");
        fflush(stderr);
        return;
    }
    active = 1;
    static long ms = 1000;
    const char *e = getenv("GCSPY_MS");
    if (e && *e) {
        long v = strtol(e, NULL, 10);
        if (v >= 50 && v <= 60000) ms = v;
    }
    pthread_t th;
    /* 约束 ③：kill -9 收尾 ⇒ 只能靠周期落盘。这条 OS 线程对 base/cand 两侧同价，
       且 1 次/秒的读计数器不进入热路径；若某条腿要精确到 0 噪声，就别开 GCSPY_REQUIRE。 */
    if (pthread_create(&th, NULL, poller, &ms) == 0) pthread_detach(th);
}

__attribute__((destructor)) static void fini(void) {
    if (!active) return;
    if (outfile && *outfile) {
        FILE *f = fopen(outfile, "a");
        if (f) one(f, "exit");
    } else {
        one(stderr, "exit");
    }
}
