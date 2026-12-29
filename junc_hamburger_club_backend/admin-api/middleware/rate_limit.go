package middleware

import (
	"net/http"
	"sync"
	"time"

	"github.com/gin-gonic/gin"
)

// 固定ウィンドウのインメモリ IP ベース rate limiter。
// 複数インスタンス運用時は Redis 等に差し替える前提 (user-api 側と同じ方針)。
//
// 使い方:
//   api.POST("/login", middleware.RateLimit(60*time.Second, 5, "admin-login"), authH.Login)
//
// 429 + {"success": false, "error": {"code": "RATE_LIMIT_EXCEEDED", ...}} を返す。

type bucket struct {
	count       int
	windowStart time.Time
}

// RateLimit は固定ウィンドウで `max` 回を超えた requester を 429 で止める。
// key は "<prefix>:<client_ip>"。CGNAT 配下で巻き込み事故が無視できない場合は
// prefix に email 等を含める keyFn 版を別途用意する想定。
func RateLimit(window time.Duration, max int, prefix string) gin.HandlerFunc {
	var mu sync.Mutex
	buckets := make(map[string]*bucket)

	// メモリリーク防止: 期限切れバケットを 5 分ごとに掃除
	go func() {
		ticker := time.NewTicker(5 * time.Minute)
		defer ticker.Stop()
		for range ticker.C {
			mu.Lock()
			now := time.Now()
			for k, b := range buckets {
				if now.Sub(b.windowStart) >= window*2 {
					delete(buckets, k)
				}
			}
			mu.Unlock()
		}
	}()

	return func(c *gin.Context) {
		key := prefix + ":" + c.ClientIP()
		now := time.Now()

		mu.Lock()
		b, ok := buckets[key]
		if !ok || now.Sub(b.windowStart) >= window {
			buckets[key] = &bucket{count: 1, windowStart: now}
			mu.Unlock()
			c.Next()
			return
		}
		b.count++
		over := b.count > max
		retryAfter := int((b.windowStart.Add(window).Sub(now)).Seconds())
		mu.Unlock()

		if over {
			if retryAfter < 1 {
				retryAfter = 1
			}
			c.JSON(http.StatusTooManyRequests, gin.H{
				"success": false,
				"error": gin.H{
					"code":    "RATE_LIMIT_EXCEEDED",
					"message": "リクエストが多すぎます。しばらくしてから再試行してください",
					"details": gin.H{"retryAfterSeconds": retryAfter},
				},
			})
			c.Abort()
			return
		}
		c.Next()
	}
}
