FROM golang:1.26-alpine AS builder

WORKDIR /app

COPY go.mod ./
# go.sum is generated on first build via go mod tidy
RUN apk add --no-cache git
COPY . .
RUN go mod tidy && CGO_ENABLED=0 GOOS=linux go build -o admin-api .

# ─── production stage ───────────────────────────────
FROM alpine:3.19

RUN apk add --no-cache ca-certificates tzdata
ENV TZ=Asia/Tokyo

WORKDIR /app
COPY --from=builder /app/admin-api .
# Swagger UI が参照する openapi spec。router.go の /swagger/doc.yaml が読む
# (SWAGGER_YAML_PATH env で上書き可、既定 docs/swagger.yaml)。
COPY --from=builder /app/docs ./docs

EXPOSE 8080
CMD ["./admin-api"]
