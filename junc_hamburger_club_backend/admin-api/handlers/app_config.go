package handlers

import (
	"database/sql"
	"fmt"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/junc/admin-api/appconfig"
	apierr "github.com/junc/admin-api/errors"
)

// JST の +09:00 で ISO8601 を返すためのロケーション
var jst = time.FixedZone("Asia/Tokyo", 9*60*60)

// 単一行 app_config の DB スナップショット
type appConfigRow struct {
	maintenanceMode    bool
	maintenanceMessage sql.NullString
	iosMinVersion      string
	iosLatestVersion   string
	androidMinVersion  string
	androidLatestVer   string
	updatedAt          time.Time
}

type AppConfigHandler struct {
	DB *sql.DB
}

// PUT request body。部分更新用の pointer + 楽観ロックの updatedAt (ISO8601)
type appConfigRequest struct {
	MaintenanceMode      *bool   `json:"maintenanceMode"`
	MaintenanceMessage   *string `json:"maintenanceMessage"`
	IOSMinVersion        *string `json:"iosMinVersion"`
	IOSLatestVersion     *string `json:"iosLatestVersion"`
	AndroidMinVersion    *string `json:"androidMinVersion"`
	AndroidLatestVersion *string `json:"androidLatestVersion"`
	UpdatedAt            *string `json:"updatedAt"` // optional: 楽観ロック用 (ISO8601)
}

const maintenanceMessageMaxLen = 500

// GET /admin/app-config
func (h *AppConfigHandler) Get(c *gin.Context) {
	row, err := loadAppConfig(h.DB)
	if err != nil {
		respondLoadError(c, err)
		return
	}
	c.JSON(http.StatusOK, gin.H{"success": true, "data": appConfigJSON(row)})
}

// PUT /admin/app-config
//
// 1. 部分更新: 送られたキーだけ上書き (null 禁止、省略で変更なし)
// 2. 保存後の最終的な値 (= 現在値 + 送られた値のマージ) に対してバリデーション
//    - version は IsValidVersion
//    - min <= latest (ios / android それぞれ)
//    - maintenanceMode=true なら maintenanceMessage が空でない
//    - maintenanceMessage は 500 文字以内
// 3. 楽観ロック: body に updatedAt (ISO8601) が入っていれば、現在の DB 値と strict 一致を要求
//    不一致なら 409 APP_CONFIG_CONFLICT を返す (詳細 details.current / details.received)
// 4. 成功時は更新後の全体を GET と同じ shape で返す
func (h *AppConfigHandler) Update(c *gin.Context) {
	var req appConfigRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		apierr.Validation(c, err.Error(), nil)
		return
	}

	current, err := loadAppConfig(h.DB)
	if err != nil {
		respondLoadError(c, err)
		return
	}

	// 楽観ロック: Request で updatedAt が渡されていれば現在値と time.Time ベースで比較。
	// 文字列 strict 比較だと +09:00 と Z (同じ瞬間) で誤って不一致になるため、
	// 一度 time.Time に parse したうえで Equal で比較する。
	// スキーマが TIMESTAMP (秒精度) なので、サーバー側は秒精度に切り詰めてから Equal。
	// (将来 DATETIME(3) 等に変える場合はこの切り詰めも含めて再検討する)
	if req.UpdatedAt != nil {
		receivedISO := *req.UpdatedAt
		received, err := time.Parse(time.RFC3339, receivedISO)
		if err != nil {
			apierr.Validation(c, "updatedAt は ISO8601 (RFC3339) 形式で指定してください", map[string]any{
				"issues": []issue{{Field: "updatedAt", Code: "VERSION_FORMAT", Message: "updatedAt の形式が不正です"}},
			})
			return
		}
		currentTrunc := current.updatedAt.Truncate(time.Second)
		receivedTrunc := received.Truncate(time.Second)
		if !currentTrunc.Equal(receivedTrunc) {
			apierr.RespondCode(c, "APP_CONFIG_CONFLICT",
				"他の管理者が先に更新しています。画面を再読み込みしてください",
				http.StatusConflict,
				map[string]any{
					"current":  current.updatedAt.In(jst).Format(time.RFC3339),
					"received": receivedISO,
				})
			return
		}
	}

	// 送信値を現在値にマージして final state を作る (バリデーションはこれに対して行う)
	final := *current
	if req.MaintenanceMode != nil {
		final.maintenanceMode = *req.MaintenanceMode
	}
	if req.MaintenanceMessage != nil {
		final.maintenanceMessage = sql.NullString{String: *req.MaintenanceMessage, Valid: true}
		if *req.MaintenanceMessage == "" {
			// 空文字は NULL 相当として扱う (maintenance を OFF のときに message をクリア)
			final.maintenanceMessage = sql.NullString{Valid: false}
		}
	}
	if req.IOSMinVersion != nil {
		final.iosMinVersion = *req.IOSMinVersion
	}
	if req.IOSLatestVersion != nil {
		final.iosLatestVersion = *req.IOSLatestVersion
	}
	if req.AndroidMinVersion != nil {
		final.androidMinVersion = *req.AndroidMinVersion
	}
	if req.AndroidLatestVersion != nil {
		final.androidLatestVer = *req.AndroidLatestVersion
	}

	issues := validateFinal(&final)
	if len(issues) > 0 {
		apierr.Validation(c, "アプリ設定の入力値が不正です", map[string]any{"issues": issues})
		return
	}

	// DB 書き込み: 単一行なので全列まとめて UPDATE。updated_at は ON UPDATE で自動更新される。
	var maintMsg any
	if final.maintenanceMessage.Valid {
		maintMsg = final.maintenanceMessage.String
	} else {
		maintMsg = nil
	}
	if _, err := h.DB.Exec(
		`UPDATE app_config
		 SET maintenance_mode = ?, maintenance_message = ?,
		     ios_min_version = ?, ios_latest_version = ?,
		     android_min_version = ?, android_latest_version = ?
		 WHERE id = 1`,
		final.maintenanceMode, maintMsg,
		final.iosMinVersion, final.iosLatestVersion,
		final.androidMinVersion, final.androidLatestVer,
	); err != nil {
		apierr.Internal(c, err.Error())
		return
	}

	// 更新後の全体を再取得して返す (updatedAt を新しい値で返すため)
	after, err := loadAppConfig(h.DB)
	if err != nil {
		respondLoadError(c, err)
		return
	}
	c.JSON(http.StatusOK, gin.H{"success": true, "data": appConfigJSON(after)})
}

// ─── 内部ヘルパ ────────────────────────────────────────────────────

func loadAppConfig(db *sql.DB) (*appConfigRow, error) {
	var r appConfigRow
	err := db.QueryRow(`SELECT maintenance_mode, maintenance_message,
		ios_min_version, ios_latest_version,
		android_min_version, android_latest_version,
		updated_at
		FROM app_config WHERE id = 1`).Scan(
		&r.maintenanceMode, &r.maintenanceMessage,
		&r.iosMinVersion, &r.iosLatestVersion,
		&r.androidMinVersion, &r.androidLatestVer,
		&r.updatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &r, nil
}

func respondLoadError(c *gin.Context, err error) {
	if err == sql.ErrNoRows {
		apierr.RespondCode(c, "APP_CONFIG_NOT_FOUND", "アプリ設定が初期化されていません", http.StatusInternalServerError, nil)
		return
	}
	apierr.Internal(c, err.Error())
}

func appConfigJSON(r *appConfigRow) gin.H {
	var msg *string
	if r.maintenanceMessage.Valid {
		m := r.maintenanceMessage.String
		msg = &m
	}
	return gin.H{
		"maintenance": gin.H{"enabled": r.maintenanceMode, "message": msg},
		"ios":         gin.H{"minVersion": r.iosMinVersion, "latestVersion": r.iosLatestVersion},
		"android":     gin.H{"minVersion": r.androidMinVersion, "latestVersion": r.androidLatestVer},
		"updatedAt":   r.updatedAt.In(jst).Format(time.RFC3339),
	}
}

type issue struct {
	Field   string `json:"field"`
	Code    string `json:"code"`
	Message string `json:"message"`
}

func validateFinal(r *appConfigRow) []issue {
	var issues []issue

	addFormat := func(field, value string) {
		issues = append(issues, issue{
			Field:   field,
			Code:    "VERSION_FORMAT",
			Message: fmt.Sprintf("%s は x.y.z 形式の数値 3 要素で指定してください (現値: %q)", field, value),
		})
	}

	// 1. version 形式チェック
	if !appconfig.IsValidVersion(r.iosMinVersion) {
		addFormat("iosMinVersion", r.iosMinVersion)
	}
	if !appconfig.IsValidVersion(r.iosLatestVersion) {
		addFormat("iosLatestVersion", r.iosLatestVersion)
	}
	if !appconfig.IsValidVersion(r.androidMinVersion) {
		addFormat("androidMinVersion", r.androidMinVersion)
	}
	if !appconfig.IsValidVersion(r.androidLatestVer) {
		addFormat("androidLatestVersion", r.androidLatestVer)
	}

	// 2. min <= latest (各 OS)。片側が形式違反ならスキップ
	if appconfig.IsValidVersion(r.iosMinVersion) && appconfig.IsValidVersion(r.iosLatestVersion) {
		if cmp, _ := appconfig.CompareVersions(r.iosMinVersion, r.iosLatestVersion); cmp > 0 {
			issues = append(issues, issue{
				Field:   "iosMinVersion",
				Code:    "VERSION_ORDER",
				Message: fmt.Sprintf("iOS: 最低バージョン (%s) は最新バージョン (%s) 以下にしてください", r.iosMinVersion, r.iosLatestVersion),
			})
		}
	}
	if appconfig.IsValidVersion(r.androidMinVersion) && appconfig.IsValidVersion(r.androidLatestVer) {
		if cmp, _ := appconfig.CompareVersions(r.androidMinVersion, r.androidLatestVer); cmp > 0 {
			issues = append(issues, issue{
				Field:   "androidMinVersion",
				Code:    "VERSION_ORDER",
				Message: fmt.Sprintf("Android: 最低バージョン (%s) は最新バージョン (%s) 以下にしてください", r.androidMinVersion, r.androidLatestVer),
			})
		}
	}

	// 3. maintenance 関連
	msg := ""
	if r.maintenanceMessage.Valid {
		msg = r.maintenanceMessage.String
	}
	if r.maintenanceMode && msg == "" {
		issues = append(issues, issue{
			Field:   "maintenanceMessage",
			Code:    "MAINTENANCE_MESSAGE_REQUIRED",
			Message: "メンテナンスモードを有効にする場合はメッセージを入力してください",
		})
	}
	if len([]rune(msg)) > maintenanceMessageMaxLen {
		issues = append(issues, issue{
			Field:   "maintenanceMessage",
			Code:    "MAINTENANCE_MESSAGE_TOO_LONG",
			Message: fmt.Sprintf("メンテナンスメッセージは %d 文字以内で入力してください", maintenanceMessageMaxLen),
		})
	}

	return issues
}
