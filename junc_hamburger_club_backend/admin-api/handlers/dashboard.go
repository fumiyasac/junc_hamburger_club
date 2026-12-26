package handlers

import (
	"database/sql"
	"net/http"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
	apierr "github.com/junc/admin-api/errors"
	"github.com/junc/admin-api/models"
)

// jstForTimeseries はタイムシリーズ集計で日付を揃えるための固定ロケーション。
// DB の `time_zone='+09:00'` 設定と対称にする。
var jstForTimeseries = time.FixedZone("JST", 9*60*60)

type DashboardHandler struct {
	DB *sql.DB
}

func (h *DashboardHandler) GetStats(c *gin.Context) {
	stats := models.DashboardStats{}

	row := h.DB.QueryRow(`
		SELECT
			COUNT(*) AS total,
			SUM(CASE WHEN DATE(created_at) = CURDATE() THEN 1 ELSE 0 END) AS today,
			COALESCE(SUM(total_amount), 0),
			COALESCE(SUM(CASE WHEN DATE(created_at) = CURDATE() THEN total_amount ELSE 0 END), 0),
			SUM(CASE WHEN status IN ('received','preparing','ready') THEN 1 ELSE 0 END)
		FROM orders`)
	if err := row.Scan(&stats.TotalOrders, &stats.TodayOrders, &stats.TotalRevenue, &stats.TodayRevenue, &stats.ActiveOrders); err != nil {
		apierr.Internal(c, err.Error())
		return
	}

	_ = h.DB.QueryRow("SELECT COUNT(*) FROM users WHERE is_active = 1").Scan(&stats.TotalUsers)
	_ = h.DB.QueryRow("SELECT COUNT(*) FROM burgers WHERE is_available = 1").Scan(&stats.TotalBurgers)

	rows, err := h.DB.Query(`
		SELECT b.name, SUM(oi.quantity) AS total_qty
		FROM order_items oi
		JOIN burgers b ON oi.burger_id = b.id
		GROUP BY b.id, b.name
		ORDER BY total_qty DESC
		LIMIT 5`)
	if err == nil {
		defer rows.Close()
		for rows.Next() {
			var item struct {
				Name  string `json:"name"`
				Count int    `json:"count"`
			}
			if err := rows.Scan(&item.Name, &item.Count); err == nil {
				stats.PopularBurgers = append(stats.PopularBurgers, item)
			}
		}
	}

	c.JSON(http.StatusOK, gin.H{"success": true, "data": stats})
}

// GetSalesTimeseries は過去 N 日分 (既定 7、最小 1、最大 30) の
// 日次売上・注文件数を返す。該当日に注文が無い日は OrderCount=0, Revenue=0
// の行を埋めるため、クライアント側で date 連続性を考慮しなくて済む。
//
// GET /api/v1/admin/dashboard/sales-timeseries?days=7
// レスポンス: { success, data: { days, points: [{date, orderCount, revenue}] } }
func (h *DashboardHandler) GetSalesTimeseries(c *gin.Context) {
	days := 7
	if q := c.Query("days"); q != "" {
		if n, err := strconv.Atoi(q); err == nil {
			days = n
		}
	}
	// クランプ (最小 1 / 最大 30)。無効な値を 400 にせず既定寄せで寛容に扱う。
	if days < 1 {
		days = 1
	}
	if days > 30 {
		days = 30
	}

	// DB セッションが time_zone='+09:00' なので DATE(created_at) は JST 日付。
	rows, err := h.DB.Query(`
		SELECT DATE(created_at) AS d,
		       COUNT(*)          AS cnt,
		       COALESCE(SUM(total_amount), 0) AS revenue
		  FROM orders
		 WHERE created_at >= CURDATE() - INTERVAL ? DAY
		 GROUP BY d
		 ORDER BY d ASC`, days-1)
	if err != nil {
		apierr.Internal(c, err.Error())
		return
	}
	defer rows.Close()

	// 日付キー → (count, revenue) のマップを作ってから、
	// 今日から days-1 日前まで走査してゼロ埋め。
	type bucket struct {
		cnt int
		rev float64
	}
	byDate := map[string]bucket{}
	for rows.Next() {
		var d time.Time
		var cnt int
		var rev float64
		if err := rows.Scan(&d, &cnt, &rev); err != nil {
			continue
		}
		byDate[d.In(jstForTimeseries).Format("2006-01-02")] = bucket{cnt, rev}
	}

	today := time.Now().In(jstForTimeseries)
	points := make([]models.SalesTimeseriesPoint, 0, days)
	for i := days - 1; i >= 0; i-- {
		d := today.AddDate(0, 0, -i).Format("2006-01-02")
		b := byDate[d] // 0 値で初期化される (ゼロ埋め)
		points = append(points, models.SalesTimeseriesPoint{
			Date:       d,
			OrderCount: b.cnt,
			Revenue:    b.rev,
		})
	}

	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"data":    models.SalesTimeseriesResponse{Days: days, Points: points},
	})
}
