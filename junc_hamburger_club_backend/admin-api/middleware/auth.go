package middleware

import (
	"errors"
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
	apierr "github.com/junc/admin-api/errors"
)

// JWT の aud / iss / role を分離することで、user-api で発行された
// 一般ユーザーのアクセストークンが admin API を叩けないようにする。
const (
	AdminAudience = "junc-admin-api"
	AdminIssuer   = "junc-admin-api"
	AdminRole     = "admin"
)

type AdminClaims struct {
	AdminID int    `json:"adminId"`
	Email   string `json:"email"`
	Role    string `json:"role"`
	jwt.RegisteredClaims
}

func AdminAuth(secret string) gin.HandlerFunc {
	return func(c *gin.Context) {
		header := c.GetHeader("Authorization")
		if !strings.HasPrefix(header, "Bearer ") {
			apierr.TokenMissing(c)
			c.Abort()
			return
		}

		tokenStr := strings.TrimPrefix(header, "Bearer ")
		claims := &AdminClaims{}

		token, err := jwt.ParseWithClaims(
			tokenStr,
			claims,
			func(_ *jwt.Token) (interface{}, error) { return []byte(secret), nil },
			// 署名アルゴリズムは HS256 固定 (alg:none / RS256 混同攻撃の遮断)
			jwt.WithValidMethods([]string{"HS256"}),
			// aud / iss は admin-api 専用の値にマッチしなければ拒否
			jwt.WithAudience(AdminAudience),
			jwt.WithIssuer(AdminIssuer),
		)

		if err != nil || !token.Valid {
			if errors.Is(err, jwt.ErrTokenExpired) {
				apierr.TokenExpired(c)
			} else {
				apierr.TokenInvalid(c)
			}
			c.Abort()
			return
		}

		// 多層防御: role クレームも必ず "admin"
		if claims.Role != AdminRole {
			apierr.TokenInvalid(c)
			c.Abort()
			return
		}

		c.Set("adminId", claims.AdminID)
		c.Set("email", claims.Email)
		c.Next()
	}
}
