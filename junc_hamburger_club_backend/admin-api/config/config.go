package config

import (
	"database/sql"
	"fmt"
	"log"
	"os"
	"strconv"
	"time"

	_ "github.com/go-sql-driver/mysql"
)

const minJWTSecretLen = 32

type Config struct {
	DBHost         string
	DBPort         string
	DBName         string
	DBUser         string
	DBPassword     string
	AdminJWTSecret string
	GinMode        string
	// login ブルートフォース対策の rate limit 閾値 (60 秒あたり max 回)。
	// 既定 5。CI / E2E は ADMIN_LOGIN_RATE_LIMIT_MAX=1000 等で緩める。
	AdminLoginRateLimitMax int
}

func Load() *Config {
	// 管理者トークンは user-api の JWT_SECRET と分離する (一般ユーザー token で
	// admin API が通る問題の防止)。
	secret := os.Getenv("ADMIN_JWT_SECRET")
	if secret == "" {
		log.Fatal("[config] ADMIN_JWT_SECRET is required")
	}
	if len(secret) < minJWTSecretLen {
		log.Fatalf("[config] ADMIN_JWT_SECRET must be at least %d chars (got %d)", minJWTSecretLen, len(secret))
	}
	if secret == "secret" || secret == "change_me" {
		log.Fatal("[config] ADMIN_JWT_SECRET must not be a placeholder value")
	}
	return &Config{
		DBHost:         getEnv("DB_HOST", "localhost"),
		DBPort:         getEnv("DB_PORT", "3306"),
		DBName:         getEnv("DB_NAME", "junc_hamburger"),
		DBUser:         getEnv("DB_USER", "junc_user"),
		DBPassword:     getEnv("DB_PASSWORD", "junc_password"),
		AdminJWTSecret:         secret,
		GinMode:                getEnv("GIN_MODE", "debug"),
		AdminLoginRateLimitMax: getEnvInt("ADMIN_LOGIN_RATE_LIMIT_MAX", 5),
	}
}

func getEnvInt(key string, defaultVal int) int {
	if v := os.Getenv(key); v != "" {
		if n, err := strconv.Atoi(v); err == nil && n > 0 {
			return n
		}
	}
	return defaultVal
}

func NewDB(cfg *Config) (*sql.DB, error) {
	// time_zone='+09:00' は MySQL セッションの TZ を JST に揃える (user-api の
	// mysql2 pool と対称)。loc=Asia/Tokyo は driver 内の time.Time 変換のみで、
	// これだけでは MySQL が TIMESTAMP を UTC 解釈し続けるため両方が必要。
	dsn := fmt.Sprintf("%s:%s@tcp(%s:%s)/%s?parseTime=true&loc=Asia%%2FTokyo&charset=utf8mb4&time_zone=%%27%%2B09%%3A00%%27",
		cfg.DBUser, cfg.DBPassword, cfg.DBHost, cfg.DBPort, cfg.DBName)

	db, err := sql.Open("mysql", dsn)
	if err != nil {
		return nil, err
	}

	db.SetMaxOpenConns(25)
	db.SetMaxIdleConns(5)
	db.SetConnMaxLifetime(5 * time.Minute)

	if err := db.Ping(); err != nil {
		return nil, err
	}

	return db, nil
}

func getEnv(key, defaultVal string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return defaultVal
}
