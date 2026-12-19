package main

import (
	"crypto/hmac"
	"crypto/sha1"
	"fmt"
	"time"
)

const GB = 1 << 30

func chain(data []byte, total int64) float64 {
	h := hmac.New(sha1.New, []byte("pass"))
	done := int64(0)
	sink := 0
	t0 := time.Now()
	for done < total {
		h.Write(data)
		mac := h.Sum(nil)
		h.Write(mac[:4])
		sink += len(mac)
		done += int64(len(data))
	}
	el := time.Since(t0).Seconds()
	if sink < 0 {
		fmt.Println(sink)
	}
	return float64(done) / el / 1048576.0
}

func plain(data []byte, total int64) float64 {
	d := sha1.New()
	done := int64(0)
	t0 := time.Now()
	for done < total {
		d.Write(data)
		done += int64(len(data))
	}
	if len(d.Sum(nil)) == 0 {
		fmt.Println("x")
	}
	el := time.Since(t0).Seconds()
	return float64(done) / el / 1048576.0
}

func main() {
	fmt.Println("Go 侧同口径单价（上游 oracle 用的就是 crypto/hmac+crypto/sha1）")
	for _, l := range []int{4096, 8192, 16384} {
		data := make([]byte, l)
		for i := range data {
			data[i] = byte(i*31 + 7)
		}
		fmt.Printf("L=%d  链式HMAC-SHA1=%.0f MB/s  裸SHA1=%.0f MB/s\n", l, chain(data, GB), plain(data, GB))
	}
}
