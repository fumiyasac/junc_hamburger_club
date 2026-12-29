package router

import (
	"database/sql"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/junc/admin-api/config"
	"github.com/junc/admin-api/handlers"
	"github.com/junc/admin-api/middleware"
)

func Setup(db *sql.DB, cfg *config.Config) *gin.Engine {
	gin.SetMode(cfg.GinMode)

	r := gin.New()
	r.Use(gin.Logger(), gin.Recovery())
	r.Use(middleware.CORS())

	r.GET("/health", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"status": "ok", "service": "junc-admin-api"})
	})

	// Swagger UI (user-api の /api-docs と対称)。
	// - GET /swagger/        … UI HTML (CDN 版)
	// - GET /swagger/doc.yaml … openapi spec (docs/swagger.yaml)
	// 認証なし (本番運用時は必要に応じて reverse proxy / BasicAuth で保護する)。
	r.GET("/swagger/", handlers.ServeSwaggerUI)
	r.GET("/swagger/doc.yaml", handlers.ServeSwaggerYAML)

	authH := &handlers.AuthHandler{DB: db, AdminJWTSecret: cfg.AdminJWTSecret}
	burgerH := &handlers.BurgerHandler{DB: db}
	orderH := &handlers.OrderHandler{DB: db}
	userH := &handlers.UserHandler{DB: db}
	dashH := &handlers.DashboardHandler{DB: db}
	pickupH := &handlers.PickupHandler{DB: db}
	optionsH := &handlers.OptionsHandler{DB: db}
	appConfigH := &handlers.AppConfigHandler{DB: db}
	categoryH := &handlers.CategoryHandler{DB: db}

	api := r.Group("/api/v1/admin")

	// 管理者 login にブルートフォース対策。
	// user-api 側の loginRateLimit (60s/5) と揃える。admin アカウントは
	// ユーザー数が少ないので IP ベースで十分 (CGNAT は実運用で使わない想定)。
	// 閾値は cfg.AdminLoginRateLimitMax (env ADMIN_LOGIN_RATE_LIMIT_MAX, 既定 5)
	// で上書き可能。CI / E2E では大きな値に緩める。
	api.POST("/login", middleware.RateLimit(60*time.Second, cfg.AdminLoginRateLimitMax, "admin-login"), authH.Login)

	protected := api.Group("")
	protected.Use(middleware.AdminAuth(cfg.AdminJWTSecret))
	{
		protected.GET("/dashboard", dashH.GetStats)
		protected.GET("/dashboard/sales-timeseries", dashH.GetSalesTimeseries)

		protected.GET("/burgers", burgerH.ListBurgers)
		protected.GET("/burgers/:id", burgerH.GetBurger)
		protected.POST("/burgers", burgerH.CreateBurger)
		protected.PUT("/burgers/:id", burgerH.UpdateBurger)
		protected.PUT("/burgers/:id/availability", burgerH.ToggleAvailability)
		protected.DELETE("/burgers/:id", burgerH.DeleteBurger)

		protected.GET("/orders", orderH.ListOrders)
		protected.GET("/orders/:id", orderH.GetOrder)
		protected.PUT("/orders/:id/status", orderH.UpdateOrderStatus)

		protected.GET("/users", userH.ListUsers)
		protected.GET("/users/:id", userH.GetUser)
		protected.PUT("/users/:id/toggle", userH.ToggleUserActive)

		protected.GET("/pickup-settings", pickupH.GetSettings)
		protected.PUT("/pickup-settings", pickupH.UpdateSettings)
		protected.GET("/pickup-slots", pickupH.GetSlots)

		// オプション管理
		protected.GET("/option-groups", optionsH.ListGroups)
		protected.POST("/option-groups", optionsH.CreateGroup)
		protected.PUT("/option-groups/:id", optionsH.UpdateGroup)
		protected.POST("/options", optionsH.CreateOption)
		protected.PUT("/options/:id", optionsH.UpdateOption)
		protected.PUT("/options/:id/availability", optionsH.ToggleAvailability)
		protected.GET("/burgers/:id/option-groups", optionsH.ListBurgerGroups)
		protected.PUT("/burgers/:id/option-groups", optionsH.SetBurgerGroups)

		// アプリ設定
		protected.GET("/app-config", appConfigH.Get)
		protected.PUT("/app-config", appConfigH.Update)

		// カテゴリ管理 (burger_categories の CRUD)
		protected.GET("/categories", categoryH.ListCategories)
		protected.POST("/categories", categoryH.CreateCategory)
		protected.PUT("/categories/:id", categoryH.UpdateCategory)
		protected.PUT("/categories/:id/toggle", categoryH.ToggleActive)
		protected.DELETE("/categories/:id", categoryH.DeleteCategory)
	}

	return r
}
