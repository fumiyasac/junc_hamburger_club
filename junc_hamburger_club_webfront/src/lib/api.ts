// 公開 API (burgers / news / store など認証不要) はブラウザから直接 user-api を叩く
const USER_API = process.env.NEXT_PUBLIC_USER_API_URL ?? 'http://localhost:3000/api/v1'
// 認証系・ユーザー認証必須の API は常に Next.js の BFF 経由 (HttpOnly Cookie)
const ADMIN_BFF = '/api/admin'
const AUTH_BFF = '/api/auth'
const USER_BFF = '/api/user'

// 統一エラーレスポンス形式 ({success:false, error:{code,message,details}}) に対応。
// error 文字列 (旧形式) のフォールバックは無い (破壊的変更)。
export class ApiError extends Error {
  readonly code: string
  readonly details?: Record<string, unknown>
  readonly httpStatus: number
  constructor(code: string, message: string, httpStatus: number, details?: Record<string, unknown>) {
    super(message)
    this.code = code
    this.httpStatus = httpStatus
    this.details = details
    this.name = 'ApiError'
  }
}

async function request<T>(url: string, options?: RequestInit): Promise<T> {
  const res = await fetch(url, {
    headers: { 'Content-Type': 'application/json', ...options?.headers },
    ...options,
  })
  const json = await res.json().catch(() => null) as
    | { success: true; data: T }
    | { success: false; error: { code: string; message: string; details?: Record<string, unknown> } }
    | null
  if (!res.ok || !json || json.success === false) {
    if (json && json.success === false && json.error) {
      throw new ApiError(json.error.code, json.error.message, res.status, json.error.details)
    }
    throw new ApiError('INTERNAL_ERROR', `HTTP ${res.status}`, res.status)
  }
  return json.data
}

const TOKEN_ERROR_CODES = new Set(['TOKEN_MISSING', 'TOKEN_EXPIRED', 'TOKEN_INVALID'])

// admin 系 BFF を叩くラッパ。
//  - same-origin なので credentials 'include' で Cookie が自動付与される
//    (Secure Cookie は本番のみ付くため、ローカル http://localhost:3002 でも同様に動く)
//  - 401 系の TOKEN_* エラーは proxy.ts のガードが本来弾くが、トークンが
//    ページ滞在中に期限切れになる競合ケースに備えて、ここでも /admin/login に
//    戻す導線を用意する。
async function adminRequest<T>(path: string, options?: RequestInit): Promise<T> {
  try {
    return await request<T>(`${ADMIN_BFF}${path}`, {
      ...options,
      credentials: 'include',
    })
  } catch (err) {
    if (
      typeof window !== 'undefined' &&
      err instanceof ApiError &&
      TOKEN_ERROR_CODES.has(err.code)
    ) {
      const next = encodeURIComponent(window.location.pathname + window.location.search)
      window.location.href = `/admin/login?next=${next}`
    }
    throw err
  }
}

// ── Public / User API ──────────────────────────────────────────────────

export const burgerApi = {
  list: (params?: Record<string, string>) => {
    const qs = params ? '?' + new URLSearchParams(params).toString() : ''
    return request<{ burgers: import('./types').Burger[]; pagination: import('./types').PaginationMeta }>(
      `${USER_API}/burgers${qs}`
    )
  },
  get: (id: string) =>
    request<import('./types').Burger>(`${USER_API}/burgers/${id}`),
  search: (q: string) =>
    request<import('./types').Burger[]>(`${USER_API}/burgers/search?q=${encodeURIComponent(q)}`),
  categories: () =>
    request<import('./types').Category[]>(`${USER_API}/burgers/categories`),
}

export const newsApi = {
  list: (params?: Record<string, string>) => {
    const qs = params ? '?' + new URLSearchParams(params).toString() : ''
    return request<{
      news: import('./types').NewsListItem[]
      pagination: import('./types').PaginationMeta
    }>(`${USER_API}/news${qs}`)
  },
  get: (id: string) =>
    request<import('./types').News>(`${USER_API}/news/${id}`),
  categories: () =>
    request<import('./types').NewsCategory[]>(`${USER_API}/news/categories`),
}

// ── 認証 BFF (/api/auth/**) ────────────────────────────────────────────
// ブラウザは refreshToken / accessToken を扱わない (HttpOnly Cookie)。
// body は {user} のみが返ってくる。

// 認証系の 401 を受けたら /auth に誘導するラッパ。
async function authRequest<T>(path: string, options?: RequestInit): Promise<T> {
  try {
    return await request<T>(`${AUTH_BFF}${path}`, { ...options, credentials: 'include' })
  } catch (err) {
    // login 中・register 中に 401 で /auth に跳ばすと無限ループになる。
    // /api/auth/me のみ 401 でクライアント側のログイン誘導を任せる想定で、
    // ここではエラーをそのまま投げ返す (呼び出し側が判断)。
    throw err
  }
}

// ユーザー系 BFF (/api/user/**) を叩くラッパ。401 で /auth にリダイレクト。
async function userRequest<T>(path: string, options?: RequestInit): Promise<T> {
  try {
    return await request<T>(`${USER_BFF}${path}`, { ...options, credentials: 'include' })
  } catch (err) {
    if (
      typeof window !== 'undefined' &&
      err instanceof ApiError &&
      TOKEN_ERROR_CODES.has(err.code)
    ) {
      const next = encodeURIComponent(window.location.pathname + window.location.search)
      window.location.href = `/auth?next=${next}`
    }
    throw err
  }
}

export const authApi = {
  register: (name: string, email: string, password: string) =>
    authRequest<{ user: import('./types').User }>('/register', {
      method: 'POST',
      body: JSON.stringify({ name, email, password }),
    }).then((r) => r.user),
  login: (email: string, password: string) =>
    authRequest<{ user: import('./types').User }>('/login', {
      method: 'POST',
      body: JSON.stringify({ email, password }),
    }).then((r) => r.user),
  logout: () => authRequest<null>('/logout', { method: 'POST' }),
  me: () => authRequest<import('./types').User>('/me'),
}

export const orderApi = {
  list: (opts?: { page?: number; limit?: number }) => {
    const qs = new URLSearchParams()
    if (opts?.page) qs.set('page', String(opts.page))
    if (opts?.limit) qs.set('limit', String(opts.limit))
    const query = qs.toString() ? `?${qs}` : ''
    return userRequest<{
      orders: import('./types').OrderListItem[]
      pagination: import('./types').PaginationMeta
    }>(`/orders${query}`)
  },
  get: (orderId: string) =>
    userRequest<import('./types').Order>(`/orders/${orderId}`),
  cancel: (orderId: string) =>
    userRequest<unknown>(`/orders/${orderId}/cancel`, { method: 'PUT' }),
}

export const userApi = {
  me: () => userRequest<import('./types').User>('/users/me'),
  updateProfile: (data: { name?: string; profileImageUrl?: string | null }) =>
    userRequest<import('./types').User>('/users/me', {
      method: 'PUT',
      body: JSON.stringify(data),
    }),
  changePassword: (currentPassword: string, newPassword: string) =>
    userRequest<null>('/users/me/password', {
      method: 'PUT',
      body: JSON.stringify({ currentPassword, newPassword }),
    }),
}

// ── Admin API (BFF 経由 / Cookie ベース) ────────────────────────────

export const adminAuthApi = {
  // POST /api/admin/login — 成功時に Set-Cookie され、body は {user} のみ
  login: (email: string, password: string) =>
    adminRequest<{ user: { id: string; email: string } }>('/login', {
      method: 'POST',
      body: JSON.stringify({ email, password }),
    }),
  // POST /api/admin/logout — Cookie を Max-Age=0 で消す
  logout: () => adminRequest<null>('/logout', { method: 'POST' }),
  // GET /api/admin/me — セッション有無の確認用
  me: () => adminRequest<{ email: string; role: string }>('/me'),
}

export const adminBurgerApi = {
  list: (page = 1) =>
    adminRequest<{ burgers: import('./types').Burger[]; pagination: import('./types').PaginationMeta }>(
      `/burgers?page=${page}`,
    ),
  get: (id: string) => adminRequest<import('./types').Burger>(`/burgers/${id}`),
  create: (data: unknown) =>
    adminRequest<{ id: number }>('/burgers', { method: 'POST', body: JSON.stringify(data) }),
  update: (id: string, data: unknown) =>
    adminRequest<unknown>(`/burgers/${id}`, { method: 'PUT', body: JSON.stringify(data) }),
  toggleAvailability: (id: string) =>
    adminRequest<unknown>(`/burgers/${id}/availability`, { method: 'PUT' }),
  delete: (id: string) => adminRequest<unknown>(`/burgers/${id}`, { method: 'DELETE' }),
}

export const adminOrderApi = {
  // limit 既定 50 (backend は 20)。1 画面で見渡せる件数を広げるため webfront 側でデフォルトを上げる。
  // 1 日の受付が 50 件を超える日が出てきたら、別タスクでページ送り UI を検討する。
  list: (opts?: { status?: string; pickupDate?: string; sort?: 'created_at' | 'pickup_at'; page?: number; limit?: number }) => {
    const qs = new URLSearchParams({
      page: String(opts?.page ?? 1),
      limit: String(opts?.limit ?? 50),
    })
    if (opts?.status) qs.set('status', opts.status)
    if (opts?.pickupDate) qs.set('pickupDate', opts.pickupDate)
    if (opts?.sort) qs.set('sort', opts.sort)
    return adminRequest<{ orders: import('./types').AdminOrder[]; pagination: import('./types').PaginationMeta }>(
      `/orders?${qs}`,
    )
  },
  get: (id: string) => adminRequest<import('./types').AdminOrder>(`/orders/${id}`),
  updateStatus: (id: string, status: string) =>
    adminRequest<unknown>(`/orders/${id}/status`, {
      method: 'PUT',
      body: JSON.stringify({ status }),
    }),
}

export const adminUserApi = {
  list: (page = 1) =>
    adminRequest<{ users: import('./types').AdminUser[]; pagination: import('./types').PaginationMeta }>(
      `/users?page=${page}`,
    ),
  get: (id: string) => adminRequest<import('./types').AdminUser>(`/users/${id}`),
  toggle: (id: string) => adminRequest<unknown>(`/users/${id}/toggle`, { method: 'PUT' }),
}

export const adminCategoriesApi = {
  list: () =>
    adminRequest<import('./types').AdminCategory[]>('/categories'),
  create: (data: import('./types').AdminCategoryInput) =>
    adminRequest<{ id: string }>('/categories', {
      method: 'POST',
      body: JSON.stringify(data),
    }),
  update: (id: string, data: import('./types').AdminCategoryInput) =>
    adminRequest<unknown>(`/categories/${id}`, {
      method: 'PUT',
      body: JSON.stringify(data),
    }),
  toggle: (id: string) =>
    adminRequest<unknown>(`/categories/${id}/toggle`, { method: 'PUT' }),
  remove: (id: string) =>
    adminRequest<unknown>(`/categories/${id}`, { method: 'DELETE' }),
}

export const adminDashboardApi = {
  stats: () => adminRequest<import('./types').DashboardStats>('/dashboard'),
  /**
   * 過去 N 日分 (既定 7、最小 1、最大 30) の日次売上/注文件数を取得する。
   * 該当日に注文が無い日は {orderCount:0, revenue:0} の点で埋まる。
   */
  salesTimeseries: (days = 7) =>
    adminRequest<import('./types').SalesTimeseriesResponse>(
      `/dashboard/sales-timeseries?days=${days}`,
    ),
}

export const adminOptionsApi = {
  listGroups: () => adminRequest<import('./types').OptionGroup[]>('/option-groups'),
  createGroup: (data: { name: string; isRequired: boolean; minSelect: number; maxSelect: number; displayOrder: number }) =>
    adminRequest<{ id: number }>('/option-groups', { method: 'POST', body: JSON.stringify(data) }),
  updateGroup: (
    id: string,
    data: { name: string; isRequired: boolean; minSelect: number; maxSelect: number; displayOrder: number },
  ) => adminRequest<unknown>(`/option-groups/${id}`, { method: 'PUT', body: JSON.stringify(data) }),
  createOption: (data: { groupId: string; name: string; priceDelta: number; isAvailable: boolean; displayOrder: number }) =>
    adminRequest<{ id: number }>('/options', { method: 'POST', body: JSON.stringify(data) }),
  updateOption: (
    id: string,
    data: { groupId: string; name: string; priceDelta: number; isAvailable: boolean; displayOrder: number },
  ) => adminRequest<unknown>(`/options/${id}`, { method: 'PUT', body: JSON.stringify(data) }),
  toggleAvailability: (id: string) =>
    adminRequest<unknown>(`/options/${id}/availability`, { method: 'PUT' }),
  listBurgerGroups: (burgerId: string) =>
    adminRequest<{ groupIds: string[] }>(`/burgers/${burgerId}/option-groups`),
  setBurgerGroups: (burgerId: string, groupIds: string[]) =>
    adminRequest<unknown>(`/burgers/${burgerId}/option-groups`, {
      method: 'PUT',
      body: JSON.stringify({ groupIds }),
    }),
}

export const adminAppConfigApi = {
  get: () => adminRequest<import('./types').AppConfig>('/app-config'),
  update: (body: import('./types').AppConfigUpdate) =>
    adminRequest<import('./types').AppConfig>('/app-config', {
      method: 'PUT',
      body: JSON.stringify(body),
    }),
}

export const adminPickupApi = {
  getSettings: () => adminRequest<import('./types').PickupSettings>('/pickup-settings'),
  updateSettings: (settings: Omit<import('./types').PickupSettings, 'id' | 'storeId'>) =>
    adminRequest<unknown>('/pickup-settings', { method: 'PUT', body: JSON.stringify(settings) }),
  slots: (date: string) =>
    adminRequest<import('./types').AdminPickupSlotList>(`/pickup-slots?date=${date}`),
}
