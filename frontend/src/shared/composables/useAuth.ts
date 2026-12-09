import { computed, ref } from 'vue'
import { http } from '../api/http'

export type AuthRole = 'Admin' | 'Bibliotecario' | 'Lector'

export interface AuthUser {
  id: string
  name: string
  role: AuthRole
  institutionalId: string
}

const ROLE_ROUTES: Record<AuthRole, string[]> = {
  Admin: ['admin', 'admin-backups'],
  Bibliotecario: ['inventory', 'circulation', 'returns', 'attendance', 'dashboard'],
  Lector: ['inventory'],
}

const ROLE_DEFAULT: Record<AuthRole, string> = {
  Admin: '/admin',
  Bibliotecario: '/inventory',
  Lector: '/inventory',
}

const ROLE_SUBTITLE: Record<AuthRole, string> = {
  Admin: 'Administrador del Sistema',
  Bibliotecario: 'Bibliotecario en Turno',
  Lector: 'Lector / Estudiante',
}

export const loginUrl = import.meta.env.VITE_LOGIN_URL ?? '/auth/remote-login'

const currentUser = ref<AuthUser | null>(null)
const loading = ref(false)
const loaded = ref(false)

function normalizeRole(raw: string | null | undefined): AuthRole {
  const value = (raw ?? '').trim().toLowerCase()
  if (value === 'admin') return 'Admin'
  if (value === 'bibliotecario' || value === 'librarian') return 'Bibliotecario'
  return 'Lector'
}

export async function fetchCurrentUser(force = false): Promise<AuthUser | null> {
  if (loaded.value && !force) {
    return currentUser.value
  }

  loading.value = true
  try {
    const { data } = await http.get('/auth/me')
    const user = data?.user
    currentUser.value = user
      ? {
          id: String(user.id ?? ''),
          name: String(user.name ?? 'Usuario TecNM'),
          role: normalizeRole(user.role),
          institutionalId: String(user.institutionalId ?? ''),
        }
      : null
  } catch {
    currentUser.value = null
  } finally {
    loading.value = false
    loaded.value = true
  }

  return currentUser.value
}

export function canAccessRoute(routeName: string | symbol | null | undefined): boolean {
  if (typeof routeName !== 'string') return true
  const role = currentUser.value?.role
  if (!role) return false
  return ROLE_ROUTES[role].includes(routeName)
}

export function getDefaultRoute(): string {
  const role = currentUser.value?.role
  return role ? ROLE_DEFAULT[role] : '/inventory'
}

export async function logout(): Promise<void> {
  try {
    await http.post('/auth/logout')
  } catch {
    // La sesión se limpia localmente aunque el servidor no responda.
  }

  currentUser.value = null
  loaded.value = false
}

export function useAuth() {
  const role = computed<AuthRole | null>(() => currentUser.value?.role ?? null)
  const isReader = computed(() => role.value === 'Lector')
  const roleSubtitle = computed(() => (role.value ? ROLE_SUBTITLE[role.value] : ''))
  const userName = computed(() => currentUser.value?.name ?? '')
  const isAuthenticated = computed(() => currentUser.value !== null)

  return {
    currentUser,
    loading,
    role,
    isReader,
    isAuthenticated,
    roleSubtitle,
    userName,
    fetchCurrentUser,
    canAccessRoute,
    getDefaultRoute,
    logout,
  }
}
