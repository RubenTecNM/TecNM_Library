import { computed, ref } from 'vue'

export type MockRoleKey = 'admin' | 'librarian' | 'student'

export interface MockRoleConfig {
  key: MockRoleKey
  label: string
  token: string
  userName: string
  roleSubtitle: string
  allowedRoutes: string[]
  defaultRoute: string
}

const STORAGE_KEY = 'tecnm-mock-role'

export const MOCK_ROLE_OPTIONS: MockRoleConfig[] = [
  {
    key: 'admin',
    label: 'Admin',
    token: 'admin-token',
    userName: 'Administrador TecNM',
    roleSubtitle: 'Administrador del Sistema',
    allowedRoutes: ['inventory', 'circulation', 'returns', 'attendance', 'dashboard'],
    defaultRoute: '/dashboard',
  },
  {
    key: 'librarian',
    label: 'Bibliotecario',
    token: 'librarian-token',
    userName: 'Lic. Martha Elena Vázquez',
    roleSubtitle: 'Bibliotecaria en Turno',
    allowedRoutes: ['inventory', 'circulation', 'returns', 'attendance', 'dashboard'],
    defaultRoute: '/inventory',
  },
  {
    key: 'student',
    label: 'Lector',
    token: 'student-token',
    userName: 'Carlos E. Hernández',
    roleSubtitle: 'Lector / Estudiante',
    allowedRoutes: ['inventory'],
    defaultRoute: '/inventory',
  },
]

function readInitialRole(): MockRoleKey {
  if (typeof window === 'undefined') return 'librarian'
  const saved = window.localStorage.getItem(STORAGE_KEY)
  if (saved === 'admin' || saved === 'librarian' || saved === 'student') {
    return saved
  }
  return 'librarian'
}

const activeRole = ref<MockRoleKey>(readInitialRole())

export function getActiveRoleConfig(): MockRoleConfig {
  return MOCK_ROLE_OPTIONS.find((item) => item.key === activeRole.value) ?? MOCK_ROLE_OPTIONS[1]
}

export function getActiveAuthToken(): string {
  return getActiveRoleConfig().token
}

export function canAccessRoute(routeName: string | symbol | null | undefined): boolean {
  if (typeof routeName !== 'string') return true
  return getActiveRoleConfig().allowedRoutes.includes(routeName)
}

export function useMockAuth() {
  const activeRoleConfig = computed(() => getActiveRoleConfig())

  function setMockRole(role: MockRoleKey) {
    activeRole.value = role
    if (typeof window !== 'undefined') {
      window.localStorage.setItem(STORAGE_KEY, role)
    }
  }

  return {
    activeRole,
    activeRoleConfig,
    roleOptions: MOCK_ROLE_OPTIONS,
    setMockRole,
    canAccessRoute,
  }
}
