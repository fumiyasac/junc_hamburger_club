// Package appconfig はアプリ設定のバージョン文字列バリデーション・比較を提供する。
// ルールは docs/app_config_rules.md に明文化。Flutter 側も同一ロジックで判定する想定。
package appconfig

import (
	"errors"
	"regexp"
	"strconv"
	"strings"
)

// x.y.z の 3 要素。0 または 1-9 始まり、各最大 9999 までの非負整数。
// プレリリース表記 (-beta.1 等) は許容しない。
var versionPattern = regexp.MustCompile(`^(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})$`)

// IsValidVersion は x.y.z 形式かつ各要素が [0, 9999] なら true。
func IsValidVersion(v string) bool {
	return versionPattern.MatchString(v)
}

// ParseVersion は "1.2.3" を [1,2,3] に分解する。
// 不正な入力は error を返す (呼び出し側は IsValidVersion で先にチェックする想定)。
func ParseVersion(v string) ([3]int, error) {
	var out [3]int
	if !IsValidVersion(v) {
		return out, errors.New("invalid version: " + v)
	}
	parts := strings.Split(v, ".")
	for i, p := range parts {
		n, err := strconv.Atoi(p)
		if err != nil {
			return out, err
		}
		out[i] = n
	}
	return out, nil
}

// CompareVersions は数値比較で a と b を比べる。
// a < b なら -1、a == b なら 0、a > b なら 1。
// 例: CompareVersions("1.10.0", "1.9.0") == 1 (文字列比較だと -1 になる罠を避ける)。
// どちらかが不正な場合は error を返す。
func CompareVersions(a, b string) (int, error) {
	av, err := ParseVersion(a)
	if err != nil {
		return 0, err
	}
	bv, err := ParseVersion(b)
	if err != nil {
		return 0, err
	}
	for i := 0; i < 3; i++ {
		if av[i] < bv[i] {
			return -1, nil
		}
		if av[i] > bv[i] {
			return 1, nil
		}
	}
	return 0, nil
}
