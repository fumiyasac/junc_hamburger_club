package handlers

import (
	"net/http"
	"os"

	"github.com/gin-gonic/gin"
)

// Swagger UI (手書き YAML + CDN 版)。
//
// 設計: user-api は `swagger-ui-express` で `/api-docs` を serve しているが、
// admin-api は Go/Gin なので外部依存を増やさずに実現する。
//   - `GET /swagger/doc.yaml` → `docs/swagger.yaml` をそのまま配信
//   - `GET /swagger/`         → Swagger UI の CDN (unpkg) をロードする HTML を返す
//
// Docker: Dockerfile で `COPY docs ./docs` されている前提。
// YAML パスは env `SWAGGER_YAML_PATH` で上書き可能 (既定 `docs/swagger.yaml`)。

const swaggerUIHTML = `<!DOCTYPE html>
<html lang="ja">
  <head>
    <meta charset="UTF-8" />
    <title>JUNC Admin API — Swagger UI</title>
    <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5/swagger-ui.css" />
    <style>body { margin: 0; }</style>
  </head>
  <body>
    <div id="swagger-ui"></div>
    <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-bundle.js" crossorigin></script>
    <script>
      window.onload = () => {
        window.ui = SwaggerUIBundle({
          url: "/swagger/doc.yaml",
          dom_id: "#swagger-ui",
          deepLinking: true,
          docExpansion: "list",
          defaultModelsExpandDepth: 0,
        });
      };
    </script>
  </body>
</html>`

func swaggerYAMLPath() string {
	if p := os.Getenv("SWAGGER_YAML_PATH"); p != "" {
		return p
	}
	return "docs/swagger.yaml"
}

// ServeSwaggerYAML は openapi spec の YAML を Content-Type: application/yaml で返す。
func ServeSwaggerYAML(c *gin.Context) {
	path := swaggerYAMLPath()
	data, err := os.ReadFile(path)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"error": gin.H{
				"code":    "SWAGGER_SPEC_MISSING",
				"message": "swagger spec not found on server",
			},
		})
		return
	}
	c.Data(http.StatusOK, "application/yaml; charset=utf-8", data)
}

// ServeSwaggerUI は Swagger UI の HTML (CDN 読み込み) を返す。
func ServeSwaggerUI(c *gin.Context) {
	c.Data(http.StatusOK, "text/html; charset=utf-8", []byte(swaggerUIHTML))
}
