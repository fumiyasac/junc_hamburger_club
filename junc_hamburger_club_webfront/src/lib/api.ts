const USER_API = process.env.NEXT_PUBLIC_USER_API_URL ?? 'http://localhost:3000/api/v1'
// admin API はブラウザから直接呼ばない。常に Next.js の BFF (/api/admin/**) を経由する。
// Cookie (HttpOnly) に乗せた admin token を Route Handler が Authorization に展開する。
const ADMIN_BFF = '/api/admin'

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

function authHeader(token: string) {
  return { Authorization: `Bearer ${token}` }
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

// 新スキーマ: accessToken / refreshToken / expires。webfront では refreshToken は保持しない (任意実装)
export interface AuthData {
  accessToken: string
  refreshToken: string
  accessTokenExpiresIn: number
  refreshTokenExpiresIn: number
  user: import('./types').User
}

export const authApi = {
  register: (name: string, email: string, password: string) =>
    request<AuthData>(`${USER_API}/auth/register`, {
      method: 'POST',
      body: JSON.stringify({ name, email, password }),
    }),
  login: (email: string, password: string) =>
    request<AuthData>(`${USER_API}/auth/login`, {
      method: 'POST',
      body: JSON.stringify({ email, password }),
    }),
  logout: (refreshToken: string) =>
    request<unknown>(`${USER_API}/auth/logout`, {
      method: 'POST',
      body: JSON.stringify({ refreshToken }),
    }),
  refresh: (refreshToken: string) =>
    request<AuthData>(`${USER_API}/auth/refresh`, {
      method: 'POST',
      body: JSON.stringify({ refreshToken }),
    }),
}

export const cartApi = {
  get: (token: string) =>
    request<import('./types').Cart>(`${USER_API}/cart`, { headers: authHeader(token) }),
  add: (token: string, burgerId: string, quantity = 1, selectedOptionIds: string[] = []) =>
    request<import('./types').CartItem>(`${USER_API}/cart`, {
      method: 'POST',
      headers: authHeader(token),
      body: JSON.stringify({ burgerId, quantity, selectedOptionIds }),
    }),
  update: (token: string, itemId: string, quantity: number) =>
    request<unknown>(`${USER_API}/cart/${itemId}`, {
      method: 'PUT',
      headers: authHeader(token),
      body: JSON.stringify({ quantity }),
    }),
  remove: (token: string, itemId: string) =>
    request<unknown>(`${USER_API}/cart/${itemId}`, {
      method: 'DELETE',
      headers: authHeader(token),
    }),
  clear: (token: string) =>
    request<unknown>(`${USER_API}/cart`, { method: 'DELETE', headers: authHeader(token) }),
}

export const orderApi = {
  create: (token: string, notes?: string) =>
    request<import('./types').Order>(`${USER_API}/orders`, {
      method: 'POST',
      headers: authHeader(token),
      body: JSON.stringify({ notes }),
    }),
  list: (token: string) =>
    request<import('./types').Order[]>(`${USER_API}/orders`, { headers: authHeader(token) }),
  get: (token: string, orderId: string) =>
    request<import('./types').Order>(`${USER_API}/orders/${orderId}`, { headers: authHeader(token) }),
}

export const userApi = {
  me: (token: string) =>
    request<import('./types').User>(`${USER_API}/users/me`, { headers: authHeader(token) }),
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

export const adminDashboardApi = {
  stats: () => adminRequest<import('./types').DashboardStats>('/dashboard'),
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
