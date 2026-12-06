import { computed, reactive } from 'vue'

export type UserRole = 'Admin' | 'Librarian' | 'Reader'

interface AuthState {
  role: UserRole
  name: string
  token: string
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

const state = reactive<AuthState>({
  role: 'Admin',
  name: 'Lic. M. Rodríguez',
  token: 'admin-token',
})

const canManageBooks = computed(() => state.role === 'Admin' || state.role === 'Librarian')
const roleLabel = computed(() => ROLE_LABELS[state.role])

function setSession(role: UserRole, name?: string) {
  state.role = role
  state.token = ROLE_TOKENS[role]
  if (name) {
    state.name = name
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
    get token() {
      return state.token
    },
    canManageBooks,
    roleLabel,
    setSession,
  }
}
