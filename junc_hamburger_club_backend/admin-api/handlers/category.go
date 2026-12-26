package handlers

import (
	"database/sql"
	"net/http"
	"strconv"
	"strings"

	"github.com/gin-gonic/gin"
	apierr "github.com/junc/admin-api/errors"
)

// BurgerCategory の CRUD ハンドラ。
// 既存 webfront は `/admin/burgers` でカテゴリ ID のドロップダウンを出すが、
// DB レベルでしかカテゴリを増やせない状態だった。本ハンドラでは
// (1) 一覧 (2) 作成 (3) 更新 (4) 削除 (5) 表示/非表示トグル の 5 操作を提供。
type CategoryHandler struct {
	DB *sql.DB
}

// JSON 出力は user-api の /burgers/categories と同 shape に揃える。
// id は文字列 (契約統一)。
type categoryRow struct {
	ID           string  `json:"id"`
	Name         string  `json:"name"`
	Emoji        string  `json:"emoji"`
	Description  *string `json:"description"`
	DisplayOrder int     `json:"displayOrder"`
	IsActive     bool    `json:"isActive"`
}

type createCategoryRequest struct {
	Name         string  `json:"name" binding:"required,max=100"`
	Emoji        string  `json:"emoji" binding:"required,max=10"`
	Description  *string `json:"description"`
	DisplayOrder int     `json:"displayOrder"`
	IsActive     *bool   `json:"isActive"` // null なら true (初回作成はデフォルト active)
}

type updateCategoryRequest struct {
	Name         string  `json:"name" binding:"required,max=100"`
	Emoji        string  `json:"emoji" binding:"required,max=10"`
	Description  *string `json:"description"`
	DisplayOrder int     `json:"displayOrder"`
	IsActive     bool    `json:"isActive"`
}

func (h *CategoryHandler) ListCategories(c *gin.Context) {
	rows, err := h.DB.Query(`
		SELECT id, name, emoji, description, display_order, is_active
		FROM burger_categories
		ORDER BY display_order ASC, id ASC`)
	if err != nil {
		apierr.Internal(c, err.Error())
		return
	}
	defer rows.Close()

	var list []categoryRow
	for rows.Next() {
		var id int
		var name, emoji string
		var desc sql.NullString
		var displayOrder int
		var isActive bool
		if err := rows.Scan(&id, &name, &emoji, &desc, &displayOrder, &isActive); err != nil {
			continue
		}
		var descPtr *string
		if desc.Valid {
			s := desc.String
			descPtr = &s
		}
		list = append(list, categoryRow{
			ID:           idToString(id),
			Name:         name,
			Emoji:        emoji,
			Description:  descPtr,
			DisplayOrder: displayOrder,
			IsActive:     isActive,
		})
	}
	c.JSON(http.StatusOK, gin.H{"success": true, "data": list})
}

func (h *CategoryHandler) CreateCategory(c *gin.Context) {
	var req createCategoryRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		apierr.Validation(c, "入力内容を確認してください", map[string]any{"detail": err.Error()})
		return
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}
	res, err := h.DB.Exec(`
		INSERT INTO burger_categories (name, emoji, description, display_order, is_active)
		VALUES (?, ?, ?, ?, ?)`,
		req.Name, req.Emoji, req.Description, req.DisplayOrder, isActive)
	if err != nil {
		apierr.Internal(c, err.Error())
		return
	}
	id, _ := res.LastInsertId()
	c.JSON(http.StatusCreated, gin.H{"success": true, "data": gin.H{"id": idToString(int(id))}})
}

func (h *CategoryHandler) UpdateCategory(c *gin.Context) {
	id := c.Param("id")
	var req updateCategoryRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		apierr.Validation(c, "入力内容を確認してください", map[string]any{"detail": err.Error()})
		return
	}
	res, err := h.DB.Exec(`
		UPDATE burger_categories
		   SET name = ?, emoji = ?, description = ?, display_order = ?, is_active = ?
		 WHERE id = ?`,
		req.Name, req.Emoji, req.Description, req.DisplayOrder, req.IsActive, id)
	if err != nil {
		apierr.Internal(c, err.Error())
		return
	}
	affected, _ := res.RowsAffected()
	if affected == 0 {
		apierr.CategoryNotFound(c, id)
		return
	}
	c.JSON(http.StatusOK, gin.H{"success": true, "message": "category updated"})
}

// ToggleActive は is_active だけを反転する軽量 endpoint。
// 「使わないカテゴリを一時的に非表示」運用のため、/burgers の availability トグルと対称。
func (h *CategoryHandler) ToggleActive(c *gin.Context) {
	id := c.Param("id")
	res, err := h.DB.Exec(
		"UPDATE burger_categories SET is_active = NOT is_active WHERE id = ?", id)
	if err != nil {
		apierr.Internal(c, err.Error())
		return
	}
	affected, _ := res.RowsAffected()
	if affected == 0 {
		apierr.CategoryNotFound(c, id)
		return
	}
	c.JSON(http.StatusOK, gin.H{"success": true, "message": "category toggled"})
}

func (h *CategoryHandler) DeleteCategory(c *gin.Context) {
	id := c.Param("id")
	result, err := h.DB.Exec("DELETE FROM burger_categories WHERE id = ?", id)
	if err != nil {
		// MySQL FK 制約違反 (1451): burgers.category_id から参照されている
		if strings.Contains(err.Error(), "1451") {
			apierr.CategoryReferencedByBurgers(c)
			return
		}
		apierr.Internal(c, err.Error())
		return
	}
	affected, _ := result.RowsAffected()
	if affected == 0 {
		apierr.CategoryNotFound(c, id)
		return
	}
	c.JSON(http.StatusOK, gin.H{"success": true, "message": "category deleted"})
}

// 整数 ID を文字列化する小さなヘルパー (API 契約上 id は string で返す)
func idToString(id int) string {
	return strconv.Itoa(id)
}
