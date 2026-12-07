import { computed, reactive } from 'vue'
import { getSession, logoutSession } from '../api/sessionApi'

export type UserRole = 'Admin' | 'Librarian' | 'Reader'

interface AuthState {
  role: UserRole
  name: string
  email: string
  token: string
  isAuthenticated: boolean
  sessionChecked: boolean
}

const ROLE_TOKENS: Record<UserRole, string> = {
  Admin: 'admin-token',
  Librarian: 'librarian-token',
  Reader: 'reader-token',
}

const ROLE_LABELS: Record<UserRole, string> = {
  Admin: 'Administradora del Sistema',
  Librarian: 'Personal de Biblioteca',
  Reader: 'Lector (Solo consulta)',
}

const INITIAL_TOKEN = 'admin-token'

const state = reactive<AuthState>({
  role: 'Admin',
  name: 'Lic. M. Rodríguez',
  email: '',
  token: INITIAL_TOKEN,
  isAuthenticated: Boolean(INITIAL_TOKEN),
  sessionChecked: false,
})

const canManageBooks = computed(() => state.role === 'Admin' || state.role === 'Librarian')
const roleLabel = computed(() => ROLE_LABELS[state.role])

function normalizeRole(rawRole?: string): UserRole {
  const normalized = (rawRole ?? '').trim().toLowerCase()
  if (normalized === 'admin' || normalized === 'administrator' || normalized === 'administrador') {
    return 'Admin'
  }
  if (normalized === 'librarian' || normalized === 'bibliotecario' || normalized === 'staff') {
    return 'Librarian'
  }
  if (normalized === 'reader' || normalized === 'lector' || normalized === 'user' || normalized === 'student') {
    return 'Reader'
  }
  return 'Admin'
}

function setSession(role: UserRole, name?: string) {
  state.role = role
  state.token = ROLE_TOKENS[role]
  state.isAuthenticated = true
  if (name) {
    state.name = name
  }
}

async function hydrateSession(): Promise<boolean> {
  try {
    const session = await getSession()
    state.name = session.user.name || state.name
    state.email = session.user.email || ''
    state.role = normalizeRole(session.user.role)
    state.isAuthenticated = true
    state.sessionChecked = true
    return true
  } catch {
    state.token = ''
    state.email = ''
    state.isAuthenticated = false
    state.sessionChecked = true
    return false
  }
}

async function logout(): Promise<void> {
  try {
    await logoutSession()
  } catch {
    // Clear local session state even if backend logout fails.
  } finally {
    state.token = ''
    state.email = ''
    state.isAuthenticated = false
    state.sessionChecked = true
  }
}

export function useAuthStore() {
  return {
    state,
    get role() {
      return state.role
    },
    get name() {
      return state.name
    },
    get email() {
      return state.email
    },
    get token() {
      return state.token
    },
    get isAuthenticated() {
      return state.isAuthenticated
    },
    get sessionChecked() {
      return state.sessionChecked
    },
    canManageBooks,
    roleLabel,
    setSession,
    hydrateSession,
    logout,
  }
}
