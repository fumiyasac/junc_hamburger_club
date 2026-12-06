package appconfig

import "testing"

func TestIsValidVersion(t *testing.T) {
	tests := []struct {
		in   string
		want bool
	}{
		{"1.0.0", true},
		{"0.0.0", true},
		{"0.0.1", true},
		{"10.20.30", true},
		{"1.9.0", true},
		{"1.10.0", true},
		{"9999.9999.9999", true},
		// invalid
		{"", false},
		{"1.2", false},
		{"1.2.3.4", false},
		{"v1.2.3", false},
		{"1.2.3-beta", false},
		{"1.2.3-beta.1", false},
		{"1.2.3+build.1", false},
		{"01.0.0", false}, // leading zero (except "0" itself)
		{"0.01.0", false},
		{"0.0.01", false},
		{"-1.0.0", false},
		{"10000.0.0", false}, // > 9999
		{"a.b.c", false},
		{" 1.0.0", false},
		{"1.0.0 ", false},
	}
	for _, tc := range tests {
		t.Run(tc.in, func(t *testing.T) {
			if got := IsValidVersion(tc.in); got != tc.want {
				t.Fatalf("IsValidVersion(%q) = %v, want %v", tc.in, got, tc.want)
			}
		})
	}
}

func TestCompareVersions(t *testing.T) {
	tests := []struct {
		a, b string
		want int
	}{
		// 文字列比較だと 10 > 9 を間違えるケース
		{"1.10.0", "1.9.0", 1},
		{"1.9.0", "1.10.0", -1},
		{"0.10.0", "0.9.9", 1},
		{"0.9.9", "0.10.0", -1},
		// 同値
		{"1.0.0", "1.0.0", 0},
		{"0.0.0", "0.0.0", 0},
		{"9999.9999.9999", "9999.9999.9999", 0},
		// 単純順
		{"1.2.3", "1.2.4", -1},
		{"1.2.4", "1.2.3", 1},
		{"1.2.0", "2.0.0", -1},
		// 境界
		{"0.0.0", "0.0.1", -1},
		{"0.0.1", "0.0.0", 1},
	}
	for _, tc := range tests {
		t.Run(tc.a+"_vs_"+tc.b, func(t *testing.T) {
			got, err := CompareVersions(tc.a, tc.b)
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if got != tc.want {
				t.Fatalf("CompareVersions(%q, %q) = %d, want %d", tc.a, tc.b, got, tc.want)
			}
		})
	}
}

func TestCompareVersions_InvalidInput(t *testing.T) {
	cases := []struct{ a, b string }{
		{"1.2", "1.0.0"},
		{"1.0.0", "a.b.c"},
		{"", "1.0.0"},
	}
	for _, c := range cases {
		if _, err := CompareVersions(c.a, c.b); err == nil {
			t.Fatalf("CompareVersions(%q, %q) expected error, got nil", c.a, c.b)
		}
	}
}
