package models

import "time"

// ID フィールドは JSON 出力時に string へシリアライズする (user-api との契約統一のため)。
// Go 内部では int のまま扱い、`json:"...,string"` タグで出力時のみ文字列化する。

type User struct {
	ID              int        `json:"id,string"`
	Name            string     `json:"name"`
	Email           string     `json:"email"`
	ProfileImageURL *string    `json:"profileImageUrl"`
	IsActive        bool       `json:"isActive"`
	CreatedAt       time.Time  `json:"createdAt"`
	UpdatedAt       time.Time  `json:"updatedAt"`
}

type BurgerCategory struct {
	ID           int       `json:"id,string"`
	Name         string    `json:"name"`
	Emoji        string    `json:"emoji"`
	Description  *string   `json:"description"`
	DisplayOrder int       `json:"displayOrder"`
	IsActive     bool      `json:"isActive"`
	CreatedAt    time.Time `json:"createdAt"`
}

type Burger struct {
	ID            int    `json:"id,string"`
	CategoryID    int    `json:"categoryId,string"`
	// 管理画面一覧 / 詳細で category 列を表示するため user-api と同じく
	// JOIN 結果を同梱する。categories から削除された場合 (外部キー NULL) は
	// 空文字で返す (webfront 側は '' をそのまま空セル表示)。
	CategoryName  string `json:"categoryName"`
	CategoryEmoji string `json:"categoryEmoji"`
	Name        string   `json:"name"`
	Description string   `json:"description"`
	Price       float64  `json:"price"`
	ImageURL    *string  `json:"imageUrl"`
	Rating      float64  `json:"rating"`
	ReviewCount int      `json:"reviewCount"`
	IsPopular   bool     `json:"isPopular"`
	IsAvailable bool     `json:"isAvailable"`
	Calories    *int     `json:"calories"`
	Ingredients []string `json:"ingredients"`
	Tags        []string `json:"tags"`
}

type Order struct {
	ID               int         `json:"id,string"`
	UserID           int         `json:"userId,string"`
	UserName         string      `json:"userName"`
	UserEmail        string      `json:"userEmail"`
	OrderNumber      string      `json:"orderNumber"`
	Status           string      `json:"status"`
	TotalAmount      float64     `json:"totalAmount"`
	TaxAmount        float64     `json:"taxAmount"`
	Notes            *string     `json:"notes"`
	EstimatedReadyAt *time.Time  `json:"estimatedReadyAt"`
	PickupAt         *time.Time  `json:"pickupAt"`
	CreatedAt        time.Time   `json:"createdAt"`
	UpdatedAt        time.Time   `json:"updatedAt"`
	Items            []OrderItem `json:"items"`
}

type PickupSettings struct {
	ID               int    `json:"id,string"`
	StoreID          int    `json:"storeId,string"`
	SlotIntervalMin  int    `json:"slotIntervalMin"`
	SlotCapacity     int    `json:"slotCapacity"`
	LeadTimeMin      int    `json:"leadTimeMin"`
	LookaheadDays    int    `json:"lookaheadDays"`
	OpenTime         string `json:"openTime"`  // "HH:MM:SS"
	CloseTime        string `json:"closeTime"`
	ClosedWeekdays   string `json:"closedWeekdays"` // CSV "0,6"
}

type AdminPickupSlotSummary struct {
	StartAt       time.Time `json:"startAt"`
	ReservedCount int       `json:"reservedCount"`
	Capacity      int       `json:"capacity"`
}

type OrderItem struct {
	ID             int                       `json:"id,string"`
	BurgerID       int                       `json:"burgerId,string"`
	BurgerName     string                    `json:"burgerName"`
	BurgerImageURL *string                   `json:"burgerImageUrl"`
	Quantity       int                       `json:"quantity"`
	UnitPrice      float64                   `json:"unitPrice"`
	Subtotal       float64                   `json:"subtotal"`
	Options        []OrderItemOptionSnapshot `json:"options"`
}

type OptionGroup struct {
	ID           int      `json:"id,string"`
	Name         string   `json:"name"`
	IsRequired   bool     `json:"isRequired"`
	MinSelect    int      `json:"minSelect"`
	MaxSelect    int      `json:"maxSelect"`
	DisplayOrder int      `json:"displayOrder"`
	Options      []Option `json:"options"`
}

type Option struct {
	ID           int     `json:"id,string"`
	GroupID      int     `json:"groupId,string"`
	Name         string  `json:"name"`
	PriceDelta   float64 `json:"priceDelta"`
	IsAvailable  bool    `json:"isAvailable"`
	DisplayOrder int     `json:"displayOrder"`
}

type OrderItemOptionSnapshot struct {
	ID         int     `json:"id,string"`
	OptionID   *int    `json:"optionId,string"` // 削除されると null
	GroupName  string  `json:"groupName"`
	OptionName string  `json:"optionName"`
	PriceDelta float64 `json:"priceDelta"`
}

type DashboardStats struct {
	TotalOrders    int     `json:"totalOrders"`
	TodayOrders    int     `json:"todayOrders"`
	TotalRevenue   float64 `json:"totalRevenue"`
	TodayRevenue   float64 `json:"todayRevenue"`
	ActiveOrders   int     `json:"activeOrders"`
	TotalUsers     int     `json:"totalUsers"`
	TotalBurgers   int     `json:"totalBurgers"`
	PopularBurgers []struct {
		Name  string `json:"name"`
		Count int    `json:"count"`
	} `json:"popularBurgers"`
}

// SalesTimeseriesPoint は 1 日分の売上・注文件数。
// date は JST の YYYY-MM-DD 文字列。該当日に注文が無ければ両方 0。
type SalesTimeseriesPoint struct {
	Date        string  `json:"date"`
	OrderCount  int     `json:"orderCount"`
	Revenue     float64 `json:"revenue"`
}

// SalesTimeseriesResponse は /dashboard/sales-timeseries のレスポンス。
type SalesTimeseriesResponse struct {
	Days   int                    `json:"days"`
	Points []SalesTimeseriesPoint `json:"points"`
}

type AdminLoginRequest struct {
	Email    string `json:"email" binding:"required,email"`
	Password string `json:"password" binding:"required"`
}

type UpdateOrderStatusRequest struct {
	Status string `json:"status" binding:"required"`
}
