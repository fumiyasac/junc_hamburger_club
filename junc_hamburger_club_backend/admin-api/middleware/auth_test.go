package middleware

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
)

const (
	testAdminSecret = "test_admin_secret_at_least_32_chars_long!!"
	testUserSecret  = "test_user_secret_at_least_32_chars_long___"
)

func init() {
	gin.SetMode(gin.TestMode)
}

func newRouter() *gin.Engine {
	r := gin.New()
	r.GET("/protected", AdminAuth(testAdminSecret), func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"ok": true})
	})
	return r
}

type tokenOpts struct {
	secret   string
	audience []string
	issuer   string
	role     string
	exp      time.Time
	method   jwt.SigningMethod
}

func mintToken(t *testing.T, o tokenOpts) string {
	t.Helper()
	if o.method == nil {
		o.method = jwt.SigningMethodHS256
	}
	if o.exp.IsZero() {
		o.exp = time.Now().Add(1 * time.Hour)
	}
	claims := AdminClaims{
		AdminID: 1,
		Email:   "admin@junc-hamburger.com",
		Role:    o.role,
		RegisteredClaims: jwt.RegisteredClaims{
			ExpiresAt: jwt.NewNumericDate(o.exp),
			IssuedAt:  jwt.NewNumericDate(time.Now()),
			Issuer:    o.issuer,
		},
	}
	if o.audience != nil {
		claims.Audience = jwt.ClaimStrings(o.audience)
	}
	tok := jwt.NewWithClaims(o.method, claims)
	s, err := tok.SignedString([]byte(o.secret))
	if err != nil {
		t.Fatalf("sign: %v", err)
	}
	return s
}

func hit(r *gin.Engine, token string) (int, string) {
	req := httptest.NewRequest(http.MethodGet, "/protected", nil)
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	w := httptest.NewRecorder()
	r.ServeHTTP(w, req)
	return w.Code, w.Body.String()
}

func errorCode(body string) string {
	var env struct {
		Error struct {
			Code string `json:"code"`
		} `json:"error"`
	}
	_ = json.Unmarshal([]byte(body), &env)
	return env.Error.Code
}

func TestAdminAuth_ValidToken(t *testing.T) {
	r := newRouter()
	token := mintToken(t, tokenOpts{
		secret:   testAdminSecret,
		audience: []string{AdminAudience},
		issuer:   AdminIssuer,
		role:     AdminRole,
	})
	code, _ := hit(r, token)
	if code != http.StatusOK {
		t.Fatalf("want 200, got %d", code)
	}
}

func TestAdminAuth_MissingHeader(t *testing.T) {
	r := newRouter()
	code, body := hit(r, "")
	if code != http.StatusUnauthorized || errorCode(body) != "TOKEN_MISSING" {
		t.Fatalf("want 401 TOKEN_MISSING, got %d %s", code, body)
	}
}

func TestAdminAuth_RejectsUserAPIToken(t *testing.T) {
	// 一般ユーザー向け user-api で発行されたトークン (別秘密鍵 + aud: junc-user-api)
	// が admin API を叩いても TOKEN_INVALID で拒否されることを確認する。
	// これが本 PR の最重要テスト。
	r := newRouter()
	token := mintToken(t, tokenOpts{
		secret:   testUserSecret,
		audience: []string{"junc-user-api"},
		issuer:   "junc-user-api",
		role:     "", // user は role を持たない
	})
	code, body := hit(r, token)
	if code != http.StatusUnauthorized || errorCode(body) != "TOKEN_INVALID" {
		t.Fatalf("want 401 TOKEN_INVALID, got %d %s", code, body)
	}
}

func TestAdminAuth_RejectsSameSecretButWrongAudience(t *testing.T) {
	// 仮に admin secret が流出し、同じ秘密鍵でも aud が異なるトークンは拒否
	r := newRouter()
	token := mintToken(t, tokenOpts{
		secret:   testAdminSecret,
		audience: []string{"junc-user-api"},
		issuer:   AdminIssuer,
		role:     AdminRole,
	})
	code, body := hit(r, token)
	if code != http.StatusUnauthorized || errorCode(body) != "TOKEN_INVALID" {
		t.Fatalf("want 401 TOKEN_INVALID (wrong aud), got %d %s", code, body)
	}
}

func TestAdminAuth_RejectsWrongIssuer(t *testing.T) {
	r := newRouter()
	token := mintToken(t, tokenOpts{
		secret:   testAdminSecret,
		audience: []string{AdminAudience},
		issuer:   "something-else",
		role:     AdminRole,
	})
	code, body := hit(r, token)
	if code != http.StatusUnauthorized || errorCode(body) != "TOKEN_INVALID" {
		t.Fatalf("want 401 TOKEN_INVALID (wrong iss), got %d %s", code, body)
	}
}

func TestAdminAuth_RejectsMissingRole(t *testing.T) {
	r := newRouter()
	token := mintToken(t, tokenOpts{
		secret:   testAdminSecret,
		audience: []string{AdminAudience},
		issuer:   AdminIssuer,
		role:     "", // role 無し
	})
	code, body := hit(r, token)
	if code != http.StatusUnauthorized || errorCode(body) != "TOKEN_INVALID" {
		t.Fatalf("want 401 TOKEN_INVALID (missing role), got %d %s", code, body)
	}
}

func TestAdminAuth_RejectsExpired(t *testing.T) {
	r := newRouter()
	token := mintToken(t, tokenOpts{
		secret:   testAdminSecret,
		audience: []string{AdminAudience},
		issuer:   AdminIssuer,
		role:     AdminRole,
		exp:      time.Now().Add(-1 * time.Minute),
	})
	code, body := hit(r, token)
	if code != http.StatusUnauthorized || errorCode(body) != "TOKEN_EXPIRED" {
		t.Fatalf("want 401 TOKEN_EXPIRED, got %d %s", code, body)
	}
}

func TestAdminAuth_RejectsAlgNone(t *testing.T) {
	// alg:none を許容してしまうと秘密鍵なしで任意のクレームが通ってしまう。
	r := newRouter()
	claims := AdminClaims{
		AdminID: 1,
		Email:   "x@x",
		Role:    AdminRole,
		RegisteredClaims: jwt.RegisteredClaims{
			Audience:  jwt.ClaimStrings{AdminAudience},
			Issuer:    AdminIssuer,
			ExpiresAt: jwt.NewNumericDate(time.Now().Add(1 * time.Hour)),
		},
	}
	tok := jwt.NewWithClaims(jwt.SigningMethodNone, claims)
	// golang-jwt v5 requires explicit UnsafeAllowNoneSignatureType sentinel
	s, err := tok.SignedString(jwt.UnsafeAllowNoneSignatureType)
	if err != nil {
		t.Fatalf("sign none: %v", err)
	}
	code, body := hit(r, s)
	if code != http.StatusUnauthorized || errorCode(body) != "TOKEN_INVALID" {
		t.Fatalf("want 401 TOKEN_INVALID (alg:none), got %d %s", code, body)
	}
}
