<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, reactive, ref, watch } from 'vue'
import InstitutionalHeader from '../../../shared/components/InstitutionalHeader.vue'
import { http } from '../../../shared/api/http'

type AdminUserRole = 'Lector' | 'Bibliotecario' | 'Admin'
type AccountStatus = 'Activo' | 'Suspendido'

interface DirectoryUser {
  id: number
  name: string
  email: string
  code: string
  role: AdminUserRole
  lastAccess: string
  status: AccountStatus
  isNew?: boolean
}

interface UserAccessRecord {
  id: number
  email: string
  roleId: number
  roleName: string
  dateCreate: string
}

function formatAccessDate(value: string): string {
  const date = new Date(value)
  return Number.isNaN(date.getTime())
    ? 'Sin registro'
    : date.toLocaleString('es-MX', { dateStyle: 'medium', timeStyle: 'short' })
}

function toDirectoryUser(record: UserAccessRecord): DirectoryUser {
  const role = (['Admin', 'Bibliotecario', 'Lector'].includes(record.roleName)
    ? record.roleName
    : 'Lector') as AdminUserRole

  return {
    id: record.id,
    name: record.email.split('@')[0],
    email: record.email,
    code: `#${record.id}`,
    role,
    lastAccess: formatAccessDate(record.dateCreate),
    status: 'Activo',
  }
}

const users = ref<DirectoryUser[]>([])
const loadingAccess = ref(false)

async function loadAccess() {
  loadingAccess.value = true
  try {
    const { data } = await http.get<UserAccessRecord[]>('/admin/user-access')
    users.value = data.map(toDirectoryUser)
  } catch {
    triggerToast('No se pudo cargar', 'No fue posible consultar los accesos del servidor.', 'error')
  } finally {
    loadingAccess.value = false
  }
}

const form = reactive({
  name: '',
  code: '',
  email: '',
  status: 'Activo' as AccountStatus,
  role: 'Bibliotecario' as AdminUserRole,
})

const roleCards: { key: AdminUserRole; label: string; icon: string }[] = [
  { key: 'Lector', label: 'Lector', icon: 'menu_book' },
  { key: 'Bibliotecario', label: 'Bibliotecario', icon: 'local_library' },
  { key: 'Admin', label: 'Admin', icon: 'admin_panel_settings' },
]

interface AuditChange {
  field: string
  oldValue: string | null
  newValue: string | null
}

interface AuditEntry {
  id: number
  operationDate: string
  tableName: string
  tableLabel: string
  operation: string
  operationLabel: string
  recordId: number | null
  actorId: string | null
  actorName: string | null
  actorEmail: string | null
  actorRole: string | null
  institutionalUserId: number
  summary: string
  changes: AuditChange[]
}

interface AuditListResponse {
  items: AuditEntry[]
  total: number
  page: number
  pageSize: number
}

function toLocalIsoDate(date: Date): string {
  const year = date.getFullYear()
  const month = String(date.getMonth() + 1).padStart(2, '0')
  const day = String(date.getDate()).padStart(2, '0')
  return `${year}-${month}-${day}`
}

function auditDefaultRange(): { from: string; to: string } {
  const today = new Date()
  const from = new Date(today)
  from.setDate(today.getDate() - 29)
  return { from: toLocalIsoDate(from), to: toLocalIsoDate(today) }
}

const auditEntries = ref<AuditEntry[]>([])
const auditLoading = ref(false)
const auditTotal = ref(0)
const auditPage = ref(1)
const auditPageSize = ref(10)
const expandedAuditId = ref<number | null>(null)
const auditFilters = reactive({
  from: auditDefaultRange().from,
  to: auditDefaultRange().to,
  table: '',
  operation: '',
  actor: '',
})

const auditTableOptions = [
  { value: '', label: 'Todas las tablas' },
  { value: 'book', label: 'Libros' },
  { value: 'loan', label: 'Préstamos' },
  { value: 'visit', label: 'Visitas' },
  { value: 'user_access', label: 'Accesos' },
  { value: 'bookstatus', label: 'Estados de libro' },
  { value: 'shelf', label: 'Estantes' },
  { value: 'topic', label: 'Temas' },
  { value: 'author', label: 'Autores' },
  { value: 'major', label: 'Carreras' },
  { value: 'service', label: 'Servicios' },
  { value: 'role', label: 'Roles' },
  { value: 'book_author', label: 'Libro-Autor' },
  { value: 'book_topic', label: 'Libro-Tema' },
]

const auditOperationOptions = [
  { value: '', label: 'Todos los movimientos' },
  { value: 'INSERT', label: 'Altas' },
  { value: 'UPDATE', label: 'Ediciones y bajas' },
  { value: 'DELETE', label: 'Eliminaciones' },
]

async function loadAudit() {
  auditLoading.value = true
  try {
    const params: Record<string, string | number> = {
      page: auditPage.value,
      pageSize: auditPageSize.value,
    }
    if (auditFilters.from) params.from = auditFilters.from
    if (auditFilters.to) params.to = auditFilters.to
    if (auditFilters.table) params.table = auditFilters.table
    if (auditFilters.operation) params.operation = auditFilters.operation
    if (auditFilters.actor.trim()) params.actor = auditFilters.actor.trim()

    const { data } = await http.get<AuditListResponse>('/audit', { params })
    auditEntries.value = data.items
    auditTotal.value = data.total
  } catch {
    triggerToast('No se pudo cargar', 'No fue posible consultar el historial de auditoría.', 'error')
  } finally {
    auditLoading.value = false
  }
}

function applyAuditFilters() {
  auditPage.value = 1
  expandedAuditId.value = null
  void loadAudit()
}

function toggleAuditDetail(id: number) {
  expandedAuditId.value = expandedAuditId.value === id ? null : id
}

function actorLabel(entry: AuditEntry): string {
  if (entry.actorName) return entry.actorName
  if (entry.actorEmail) return entry.actorEmail
  if (entry.actorId) return `ID ${entry.actorId}`
  return `Usuario #${entry.institutionalUserId}`
}

function operationBadgeClass(entry: AuditEntry): string {
  if (entry.operationLabel === 'Alta') return 'bg-secondary-container text-on-secondary-container'
  if (entry.operationLabel === 'Baja lógica') return 'bg-error-container text-error'
  if (entry.operation === 'DELETE') return 'bg-error text-white'
  return 'bg-surface-container text-primary'
}

const searchQuery = ref('')
const activeRoleFilter = ref<'Todos' | AdminUserRole>('Todos')
const currentPage = ref(1)
const pageSize = ref(5)

// Toast
const toastVisible = ref(false)
const toastTitle = ref('Operación Exitosa')
const toastMessage = ref('')
const toastIcon = ref('check_circle')
let toastTimer: ReturnType<typeof setTimeout> | null = null

function triggerToast(title: string, message: string, icon = 'check_circle') {
  toastTitle.value = title
  toastMessage.value = message
  toastIcon.value = icon
  toastVisible.value = true
  if (toastTimer !== null) clearTimeout(toastTimer)
  toastTimer = setTimeout(() => {
    toastVisible.value = false
    toastTimer = null
  }, 3500)
}

function getInitials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean)
  if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase()
  if (parts[0]) return parts[0].slice(0, 2).toUpperCase()
  return 'US'
}

const totalUsersCount = computed(() => users.value.length)
const activeReadersCount = computed(
  () => users.value.filter((u) => u.role === 'Lector' && u.status === 'Activo').length,
)
const librariansCount = computed(() => users.value.filter((u) => u.role === 'Bibliotecario').length)
const adminsCount = computed(() => users.value.filter((u) => u.role === 'Admin').length)

const filteredUsers = computed(() => {
  const q = searchQuery.value.trim().toLowerCase()
  return users.value.filter((u) => {
    const roleMatches = activeRoleFilter.value === 'Todos' || u.role === activeRoleFilter.value
    const textMatches =
      !q ||
      u.name.toLowerCase().includes(q) ||
      u.email.toLowerCase().includes(q) ||
      u.code.toLowerCase().includes(q)
    return roleMatches && textMatches
  })
})

const totalPages = computed(() => Math.max(1, Math.ceil(filteredUsers.value.length / pageSize.value)))

const paginatedUsers = computed(() => {
  const safePage = Math.min(Math.max(1, currentPage.value), totalPages.value)
  const start = (safePage - 1) * pageSize.value
  return filteredUsers.value.slice(start, start + pageSize.value)
})

const rangeStart = computed(() =>
  filteredUsers.value.length === 0 ? 0 : (currentPage.value - 1) * pageSize.value + 1,
)
const rangeEnd = computed(() => Math.min(currentPage.value * pageSize.value, filteredUsers.value.length))
const pageNumbers = computed(() => Array.from({ length: totalPages.value }, (_, idx) => idx + 1))

watch([searchQuery, activeRoleFilter, pageSize], () => {
  currentPage.value = 1
})

function resetUserForm() {
  form.name = ''
  form.code = ''
  form.email = ''
  form.status = 'Activo'
  form.role = 'Bibliotecario'
}

async function handleCreateUser() {
  const email = form.email.trim().toLowerCase()
  if (!email) return

  try {
    await http.post('/admin/user-access', { email, role: form.role })
    triggerToast('Acceso Autorizado', `${email} ahora tiene rol ${form.role}.`, 'how_to_reg')
    resetUserForm()
    await loadAccess()
  } catch {
    triggerToast('No se pudo guardar', 'Verifica que el correo sea institucional e inténtalo de nuevo.', 'error')
  }
}

async function cycleUserRole(user: DirectoryUser) {
  const order: AdminUserRole[] = ['Lector', 'Bibliotecario', 'Admin']
  const nextRole = order[(order.indexOf(user.role) + 1) % order.length]

  try {
    await http.post('/admin/user-access', { email: user.email, role: nextRole })
    triggerToast('Rol Actualizado', `${user.email} ahora tiene rol ${nextRole}.`, 'manage_accounts')
    await loadAccess()
  } catch {
    triggerToast('No se pudo actualizar', 'Inténtalo de nuevo en unos momentos.', 'error')
  }
}

async function toggleUserStatus(user: DirectoryUser) {
  try {
    await http.delete(`/admin/user-access/${user.id}`)
    triggerToast('Acceso revocado', `Se retiró el acceso de ${user.email}.`, 'block')
    await loadAccess()
  } catch {
    triggerToast('No se pudo revocar', 'Inténtalo de nuevo en unos momentos.', 'error')
  }
}

const auditTotalPages = computed(() =>
  Math.max(1, Math.ceil(auditTotal.value / auditPageSize.value)),
)

function changeAuditPage(nextPage: number) {
  const safePage = Math.min(Math.max(1, nextPage), auditTotalPages.value)
  if (safePage === auditPage.value) return
  auditPage.value = safePage
  void loadAudit()
}

onMounted(() => {
  void loadAccess()
  void loadAudit()
})

onBeforeUnmount(() => {
  if (toastTimer !== null) clearTimeout(toastTimer)
})
</script>

<template>
  <div class="admin-panel-view flex flex-col flex-1 min-h-screen bg-background">
    <InstitutionalHeader />

    <main class="w-full flex-1 bg-background px-4 sm:px-8 py-6">
      <div class="flex flex-col w-full gap-6">
        <!-- KPI Cards: 4-Up Institutional Grid -->
        <section class="admin-kpi-grid">
          <div class="bg-surface-container-lowest p-4 rounded-xl shadow-sm border border-slate-200 flex flex-col items-center text-center justify-between hover:shadow-md transition-shadow h-full">
            <div class="w-12 h-12 rounded-xl bg-surface-container flex items-center justify-center text-primary shrink-0 shadow-sm">
              <span class="material-symbols-outlined text-[26px]">groups</span>
            </div>
            <div class="flex flex-col items-center my-2">
              <span class="font-headline-lg !text-3xl text-primary font-bold tracking-tight">
                {{ totalUsersCount.toLocaleString('es-MX') }}
              </span>
              <span class="font-label-md text-label-md text-on-surface font-semibold mt-0.5">
                Total de Usuarios
              </span>
            </div>
            <span class="font-body-sm text-body-sm text-on-surface-variant bg-surface px-3 py-0.5 rounded-full">
              Registrados
            </span>
          </div>

          <div class="bg-surface-container-lowest p-4 rounded-xl shadow-sm border border-slate-200 flex flex-col items-center text-center justify-between hover:shadow-md transition-shadow h-full">
            <div class="w-12 h-12 rounded-xl bg-secondary-container/40 flex items-center justify-center text-secondary shrink-0 shadow-sm">
              <span class="material-symbols-outlined text-[26px]">school</span>
            </div>
            <div class="flex flex-col items-center my-2">
              <span class="font-headline-lg !text-3xl text-primary font-bold tracking-tight">
                {{ activeReadersCount.toLocaleString('es-MX') }}
              </span>
              <span class="font-label-md text-label-md text-on-surface font-semibold mt-0.5">
                Lectores Activos
              </span>
            </div>
            <span class="font-body-sm text-body-sm text-on-surface-variant bg-surface px-3 py-0.5 rounded-full">
              Vigentes
            </span>
          </div>

          <div class="bg-surface-container-lowest p-4 rounded-xl shadow-sm border border-slate-200 flex flex-col items-center text-center justify-between hover:shadow-md transition-shadow h-full">
            <div class="w-12 h-12 rounded-xl bg-surface-container flex items-center justify-center text-primary shrink-0 shadow-sm">
              <span class="material-symbols-outlined text-[26px]">badge</span>
            </div>
            <div class="flex flex-col items-center my-2">
              <span class="font-headline-lg !text-3xl text-primary font-bold tracking-tight">
                {{ librariansCount.toLocaleString('es-MX') }}
              </span>
              <span class="font-label-md text-label-md text-on-surface font-semibold mt-0.5">
                Bibliotecarios
              </span>
            </div>
            <span class="font-body-sm text-body-sm text-on-surface-variant bg-surface px-3 py-0.5 rounded-full">
              Personal
            </span>
          </div>

          <div class="bg-surface-container-lowest p-4 rounded-xl shadow-sm border border-slate-200 flex flex-col items-center text-center justify-between hover:shadow-md transition-shadow h-full">
            <div class="w-12 h-12 rounded-xl bg-primary-container flex items-center justify-center text-white shrink-0 shadow-sm">
              <span class="material-symbols-outlined text-[26px]">shield_person</span>
            </div>
            <div class="flex flex-col items-center my-2">
              <span class="font-headline-lg !text-3xl text-primary font-bold tracking-tight">
                {{ adminsCount.toLocaleString('es-MX') }}
              </span>
              <span class="font-label-md text-label-md text-on-surface font-semibold mt-0.5">
                Administradores del Sistema
              </span>
            </div>
            <span class="font-body-sm text-body-sm text-on-surface-variant bg-surface px-3 py-0.5 rounded-full">
              Gobernanza
            </span>
          </div>
        </section>

        <!-- Main Functional Split: Left = User Form (7 cols) / Right = Executive Reports (5 cols) -->
        <section class="admin-split-grid">
          <!-- Left: Crear Nuevo Usuario y Asignar Rol -->
          <div class="admin-col-12 bg-surface-container-lowest rounded-xl p-6 shadow-sm border border-slate-200 flex flex-col">
            <div class="flex items-center gap-3 pb-4">
              <div class="w-9 h-9 rounded-lg bg-surface-container flex items-center justify-center text-primary shrink-0">
                <span class="material-symbols-outlined text-[20px]">person_add</span>
              </div>
              <h2 class="font-headline-sm !text-lg text-primary font-bold">
                Crear Nuevo Usuario y Asignar Rol
              </h2>
            </div>

            <form class="flex flex-col gap-4 mt-1" @submit.prevent="handleCreateUser">
              <div class="admin-form-grid-2">
                <div class="flex flex-col gap-1">
                  <label class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1" for="userNameInput">
                    <span>Nombre Completo</span>
                    <span class="text-error font-bold">*</span>
                  </label>
                  <div class="relative">
                    <span class="material-symbols-outlined absolute left-3 top-2.5 text-outline text-[18px] pointer-events-none">badge</span>
                    <input
                      id="userNameInput"
                      v-model="form.name"
                      class="w-full !h-10 !min-h-0 !pl-10 !pr-3 !py-0 bg-surface !rounded-lg border border-slate-200 text-on-surface font-body-md text-body-md focus:ring-2 focus:ring-secondary outline-none transition-all"
                      placeholder="Ej. Ing. Fernando Morales Silva"
                      required
                      type="text"
                    />
                  </div>
                </div>

                <div class="flex flex-col gap-1">
                  <label class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1" for="userCodeInput">
                    <span>Matrícula / Clave Nómina</span>
                    <span class="text-error font-bold">*</span>
                  </label>
                  <div class="relative">
                    <span class="material-symbols-outlined absolute left-3 top-2.5 text-outline text-[18px] pointer-events-none">tag</span>
                    <input
                      id="userCodeInput"
                      v-model="form.code"
                      class="w-full !h-10 !min-h-0 !pl-10 !pr-3 !py-0 bg-surface !rounded-lg border border-slate-200 text-on-surface font-body-md text-body-md focus:ring-2 focus:ring-secondary outline-none transition-all font-mono uppercase"
                      placeholder="Ej. DOC-49021 ó 21050319"
                      required
                      type="text"
                    />
                  </div>
                </div>
              </div>

              <div class="admin-form-grid-2">
                <div class="flex flex-col gap-1">
                  <label class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1" for="userEmailInput">
                    <span>Correo Institucional</span>
                    <span class="text-error font-bold">*</span>
                  </label>
                  <div class="relative">
                    <span class="material-symbols-outlined absolute left-3 top-2.5 text-outline text-[18px] pointer-events-none">mail</span>
                    <input
                      id="userEmailInput"
                      v-model="form.email"
                      class="w-full !h-10 !min-h-0 !pl-10 !pr-3 !py-0 bg-surface !rounded-lg border border-slate-200 text-on-surface font-body-md text-body-md focus:ring-2 focus:ring-secondary outline-none transition-all"
                      placeholder="f.morales@monclova.tecnm.mx"
                      required
                      type="email"
                    />
                  </div>
                </div>

                <div class="flex flex-col gap-1">
                  <label class="font-label-lg text-label-lg text-on-surface font-semibold" for="userStatusSelect">
                    Estado de Cuenta Inicial
                  </label>
                  <div class="relative">
                    <select
                      id="userStatusSelect"
                      v-model="form.status"
                      class="admin-select w-full !h-10 !min-h-0 !pl-3 !pr-9 !py-0 bg-surface !rounded-lg border border-slate-200 text-on-surface font-body-md text-body-md focus:ring-2 focus:ring-secondary outline-none transition-all cursor-pointer appearance-none"
                    >
                      <option value="Activo">Activo</option>
                      <option value="Suspendido">Suspendido</option>
                    </select>
                    <span class="material-symbols-outlined absolute right-3 top-2.5 text-outline pointer-events-none text-[20px]">expand_more</span>
                  </div>
                </div>
              </div>

              <!-- Role Selector Cards -->
              <div class="flex flex-col gap-1.5 mt-1">
                <span class="font-label-lg text-label-lg text-on-surface font-semibold">Asignación de Rol</span>
                <div class="admin-role-grid">
                  <button
                    v-for="card in roleCards"
                    :key="card.key"
                    type="button"
                    :class="[
                      'cursor-pointer rounded-xl p-3 transition-all flex items-center justify-between gap-2 text-left border',
                      form.role === card.key
                        ? 'bg-surface-container-highest border-primary/40 shadow-sm'
                        : 'bg-surface hover:bg-surface-container border-slate-200',
                    ]"
                    @click="form.role = card.key"
                  >
                    <div class="flex items-center gap-2 min-w-0">
                      <div
                        :class="[
                          'w-7 h-7 rounded-md flex items-center justify-center shrink-0',
                          card.key === 'Admin'
                            ? 'bg-secondary text-on-secondary'
                            : card.key === 'Bibliotecario'
                              ? 'bg-primary-container text-white'
                              : 'bg-surface-container-high text-on-surface-variant',
                        ]"
                      >
                        <span class="material-symbols-outlined text-[16px]">{{ card.icon }}</span>
                      </div>
                      <span
                        :class="[
                          'font-label-lg text-label-lg font-bold truncate',
                          form.role === card.key ? 'text-primary' : 'text-on-surface',
                        ]"
                      >
                        {{ card.label }}
                      </span>
                    </div>
                    <span
                      :class="[
                        'material-symbols-outlined text-[18px] shrink-0',
                        form.role === card.key ? 'text-primary' : 'text-on-surface-variant',
                      ]"
                    >
                      {{ form.role === card.key ? 'check_circle' : 'radio_button_unchecked' }}
                    </span>
                  </button>
                </div>
              </div>

              <!-- Form Actions -->
              <div class="flex items-center justify-end gap-2 pt-3 border-t border-slate-200 mt-1">
                <button
                  type="button"
                  class="px-4 py-2.5 rounded-lg text-on-surface-variant hover:text-on-surface hover:bg-surface transition-colors font-label-lg text-label-lg flex items-center gap-1 cursor-pointer"
                  @click="resetUserForm"
                >
                  <span class="material-symbols-outlined text-[18px]">restart_alt</span>
                  <span>Limpiar</span>
                </button>
                <button
                  type="submit"
                  class="px-6 py-2.5 rounded-lg bg-primary text-on-primary hover:bg-primary-container transition-all font-label-lg text-label-lg shadow-sm hover:shadow flex items-center gap-2 cursor-pointer"
                >
                  <span class="material-symbols-outlined text-[20px]">how_to_reg</span>
                  <span>Crear Usuario</span>
                </button>
              </div>
            </form>
          </div>
        </section>

        <!-- Historial de Auditoría -->
        <section class="bg-surface-container-lowest rounded-xl p-6 shadow-sm border border-slate-200 flex flex-col">
          <div class="flex flex-col md:flex-row md:items-center md:justify-between gap-4 pb-4">
            <div class="flex items-center gap-3">
              <div class="w-9 h-9 rounded-lg bg-secondary-container/40 flex items-center justify-center text-secondary shrink-0">
                <span class="material-symbols-outlined text-[20px]">history</span>
              </div>
              <div>
                <h2 class="font-headline-sm !text-lg text-primary font-bold">Historial de Auditoría</h2>
                <p class="font-body-sm text-body-sm text-on-surface-variant">
                  Movimientos registrados en el sistema, con filtros por fecha
                </p>
              </div>
            </div>
            <span class="font-body-sm text-body-sm text-on-surface-variant">
              {{ auditTotal.toLocaleString('es-MX') }} movimientos
            </span>
          </div>

          <form class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-6 gap-3 pb-4" @submit.prevent="applyAuditFilters">
            <label class="flex flex-col gap-1">
              <span class="font-label-lg text-label-lg text-on-surface font-semibold">Fecha desde</span>
              <input
                v-model="auditFilters.from"
                type="date"
                class="h-10 px-3 rounded-lg border border-slate-200 bg-surface text-on-surface font-body-md text-body-md focus:ring-2 focus:ring-secondary outline-none"
              />
            </label>
            <label class="flex flex-col gap-1">
              <span class="font-label-lg text-label-lg text-on-surface font-semibold">Fecha hasta</span>
              <input
                v-model="auditFilters.to"
                type="date"
                class="h-10 px-3 rounded-lg border border-slate-200 bg-surface text-on-surface font-body-md text-body-md focus:ring-2 focus:ring-secondary outline-none"
              />
            </label>
            <label class="flex flex-col gap-1">
              <span class="font-label-lg text-label-lg text-on-surface font-semibold">Tabla</span>
              <select
                v-model="auditFilters.table"
                class="admin-select h-10 px-3 rounded-lg border border-slate-200 bg-surface text-on-surface font-body-md text-body-md focus:ring-2 focus:ring-secondary outline-none cursor-pointer appearance-none"
              >
                <option v-for="option in auditTableOptions" :key="option.value" :value="option.value">
                  {{ option.label }}
                </option>
              </select>
            </label>
            <label class="flex flex-col gap-1">
              <span class="font-label-lg text-label-lg text-on-surface font-semibold">Movimiento</span>
              <select
                v-model="auditFilters.operation"
                class="admin-select h-10 px-3 rounded-lg border border-slate-200 bg-surface text-on-surface font-body-md text-body-md focus:ring-2 focus:ring-secondary outline-none cursor-pointer appearance-none"
              >
                <option v-for="option in auditOperationOptions" :key="option.value" :value="option.value">
                  {{ option.label }}
                </option>
              </select>
            </label>
            <label class="flex flex-col gap-1">
              <span class="font-label-lg text-label-lg text-on-surface font-semibold">Usuario</span>
              <input
                v-model="auditFilters.actor"
                type="text"
                placeholder="Nombre, correo o ID"
                class="h-10 px-3 rounded-lg border border-slate-200 bg-surface text-on-surface font-body-md text-body-md focus:ring-2 focus:ring-secondary outline-none"
              />
            </label>
            <div class="flex items-end">
              <button
                type="submit"
                :disabled="auditLoading"
                class="h-10 px-4 rounded-lg bg-primary text-on-primary hover:bg-primary-container transition-colors font-label-lg text-label-lg flex items-center gap-2 cursor-pointer disabled:opacity-50"
              >
                <span class="material-symbols-outlined text-[18px]">filter_list</span>
                <span>Filtrar</span>
              </button>
            </div>
          </form>

          <div class="overflow-x-auto w-full">
            <table class="w-full text-left border-collapse">
              <thead>
                <tr class="bg-surface text-on-surface-variant font-label-md text-label-md uppercase tracking-wider">
                  <th class="py-3 px-4 rounded-l-lg">Fecha</th>
                  <th class="py-3 px-4">Usuario</th>
                  <th class="py-3 px-4">Movimiento</th>
                  <th class="py-3 px-4">Tabla</th>
                  <th class="py-3 px-4">Registro afectado</th>
                  <th class="py-3 px-4 text-right rounded-r-lg">Detalle</th>
                </tr>
              </thead>
              <tbody class="font-body-md text-body-md divide-y divide-slate-200">
                <tr v-if="auditLoading">
                  <td colspan="6" class="py-8 px-4 text-center text-on-surface-variant text-xs">
                    Cargando historial...
                  </td>
                </tr>
                <tr v-else-if="auditEntries.length === 0">
                  <td colspan="6" class="py-8 px-4 text-center text-on-surface-variant text-xs">
                    Sin movimientos en el rango seleccionado.
                  </td>
                </tr>
                <template v-else>
                  <template v-for="entry in auditEntries" :key="entry.id">
                    <tr class="hover:bg-surface/60 transition-colors">
                      <td class="py-3 px-4 text-on-surface-variant font-body-sm text-body-sm whitespace-nowrap">
                        {{ formatAccessDate(entry.operationDate) }}
                      </td>
                      <td class="py-3 px-4">
                        <div class="flex flex-col gap-0.5">
                          <span class="font-label-lg text-label-lg font-semibold text-on-surface">{{ actorLabel(entry) }}</span>
                          <span class="font-body-sm text-body-sm text-on-surface-variant">
                            {{ entry.actorEmail || entry.actorId || `Usuario #${entry.institutionalUserId}` }}
                          </span>
                          <span
                            v-if="entry.actorRole"
                            class="inline-flex w-fit items-center gap-1 px-2 py-0.5 rounded-full font-label-sm text-label-sm font-semibold bg-surface-container text-primary"
                          >
                            <span class="material-symbols-outlined text-[12px]">badge</span>
                            {{ entry.actorRole }}
                          </span>
                          <span v-else class="font-body-sm text-body-sm text-on-surface-variant">
                            Sin rol registrado
                          </span>
                        </div>
                      </td>
                      <td class="py-3 px-4">
                        <span
                          class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full font-label-sm text-label-sm font-semibold"
                          :class="operationBadgeClass(entry)"
                        >
                          {{ entry.operationLabel }}
                        </span>
                      </td>
                      <td class="py-3 px-4 text-on-surface-variant">{{ entry.tableLabel }}</td>
                      <td class="py-3 px-4">
                        <div class="flex flex-col">
                          <span class="font-label-lg text-label-lg text-on-surface">{{ entry.summary }}</span>
                          <span v-if="entry.recordId" class="font-body-sm text-body-sm text-on-surface-variant">
                            #{{ entry.recordId }}
                          </span>
                        </div>
                      </td>
                      <td class="py-3 px-4 text-right">
                        <button
                          type="button"
                          class="p-1.5 rounded-lg text-primary hover:bg-surface-container transition-colors cursor-pointer"
                          :title="expandedAuditId === entry.id ? 'Ocultar detalle' : 'Ver detalle'"
                          @click="toggleAuditDetail(entry.id)"
                        >
                          <span class="material-symbols-outlined text-[18px]">
                            {{ expandedAuditId === entry.id ? 'expand_less' : 'expand_more' }}
                          </span>
                        </button>
                      </td>
                    </tr>
                    <tr v-if="expandedAuditId === entry.id" class="bg-surface/60">
                      <td colspan="6" class="py-3 px-4">
                        <div v-if="entry.changes.length === 0" class="font-body-sm text-body-sm text-on-surface-variant">
                          Sin cambios de campos visibles para este movimiento.
                        </div>
                        <ul v-else class="flex flex-col gap-1">
                          <li
                            v-for="change in entry.changes"
                            :key="change.field"
                            class="font-mono text-xs text-on-surface"
                          >
                            <span class="font-semibold">{{ change.field }}:</span>
                            <span class="text-error">{{ change.oldValue ?? '—' }}</span>
                            <span class="text-on-surface-variant"> → </span>
                            <span class="text-emerald-700">{{ change.newValue ?? '—' }}</span>
                          </li>
                        </ul>
                      </td>
                    </tr>
                  </template>
                </template>
              </tbody>
            </table>
          </div>

          <div class="flex flex-col sm:flex-row items-center justify-between gap-3 pt-4 mt-2 border-t border-slate-200">
            <span class="font-body-sm text-body-sm text-on-surface-variant">
              Página <span class="font-semibold text-primary">{{ auditPage }}</span> de
              <span class="font-semibold text-primary">{{ auditTotalPages }}</span>
            </span>
            <div class="flex items-center gap-1">
              <button
                type="button"
                class="w-8 h-8 rounded-lg flex items-center justify-center text-on-surface-variant hover:bg-surface hover:text-on-surface transition-colors disabled:opacity-40 cursor-pointer"
                :disabled="auditPage <= 1 || auditLoading"
                @click="changeAuditPage(auditPage - 1)"
              >
                <span class="material-symbols-outlined text-[18px]">chevron_left</span>
              </button>
              <button
                type="button"
                class="w-8 h-8 rounded-lg flex items-center justify-center text-on-surface-variant hover:bg-surface hover:text-on-surface transition-colors disabled:opacity-40 cursor-pointer"
                :disabled="auditPage >= auditTotalPages || auditLoading"
                @click="changeAuditPage(auditPage + 1)"
              >
                <span class="material-symbols-outlined text-[18px]">chevron_right</span>
              </button>
            </div>
          </div>
        </section>

        <!-- Directorio de Usuarios del Sistema y Roles Asignados -->
        <section class="bg-surface-container-lowest rounded-xl p-6 shadow-sm border border-slate-200 flex flex-col">
          <div class="flex flex-col md:flex-row md:items-center md:justify-between gap-4 pb-4">
            <h2 class="font-headline-sm !text-lg text-primary font-bold">
              Directorio de Usuarios del Sistema y Roles Asignados
            </h2>

            <div class="flex flex-col sm:flex-row sm:items-center gap-2.5">
              <div class="relative min-w-[260px]">
                <span class="material-symbols-outlined absolute left-3 top-2.5 text-outline text-[18px] pointer-events-none">search</span>
                <input
                  v-model="searchQuery"
                  class="w-full !h-10 !min-h-0 !pl-9 !pr-3 !py-0 bg-surface !rounded-lg border border-slate-200 text-on-surface font-body-md text-body-md focus:ring-2 focus:ring-secondary outline-none transition-all"
                  placeholder="Buscar nombre, correo, nómina..."
                  type="text"
                />
              </div>

              <div class="flex items-center gap-1 bg-surface p-1 rounded-lg border border-slate-200 shrink-0 flex-wrap">
                <button
                  v-for="tab in [
                    { key: 'Todos', label: 'Todos' },
                    { key: 'Lector', label: 'Lectores' },
                    { key: 'Bibliotecario', label: 'Bibliotecarios' },
                    { key: 'Admin', label: 'Admins' },
                  ]"
                  :key="tab.key"
                  type="button"
                  :class="[
                    'px-3 py-1.5 rounded-md font-label-md text-label-md font-medium transition-colors cursor-pointer',
                    activeRoleFilter === tab.key
                      ? 'bg-primary text-on-primary'
                      : 'text-on-surface-variant hover:text-on-surface',
                  ]"
                  @click="activeRoleFilter = tab.key as 'Todos' | AdminUserRole"
                >
                  {{ tab.label }}
                </button>
              </div>
            </div>
          </div>

          <div class="overflow-x-auto w-full">
            <table class="w-full text-left border-collapse">
              <thead>
                <tr class="bg-surface text-on-surface-variant font-label-md text-label-md uppercase tracking-wider">
                  <th class="py-3 px-4 rounded-l-lg">Usuario y Contacto</th>
                  <th class="py-3 px-4">Identificador / Nómina</th>
                  <th class="py-3 px-4">Rol Asignado</th>
                  <th class="py-3 px-4">Último Acceso</th>
                  <th class="py-3 px-4">Estado</th>
                  <th class="py-3 px-4 text-right rounded-r-lg">Acciones</th>
                </tr>
              </thead>
              <tbody class="font-body-md text-body-md divide-y divide-slate-200">
                <tr v-if="paginatedUsers.length === 0">
                  <td class="py-8 px-4 text-center text-on-surface-variant text-xs" colspan="6">
                    No se encontraron usuarios con los criterios actuales.
                  </td>
                </tr>
                <tr
                  v-for="user in paginatedUsers"
                  :key="user.id"
                  :class="[
                    'hover:bg-surface/60 transition-colors',
                    user.isNew ? 'bg-blue-50/40' : '',
                  ]"
                >
                  <td class="py-3 px-4">
                    <div class="flex items-center gap-3">
                      <div
                        :class="[
                          'w-10 h-10 rounded-full font-bold flex items-center justify-center shrink-0 shadow-sm text-label-lg',
                          user.role === 'Admin'
                            ? 'bg-primary text-on-primary'
                            : user.role === 'Bibliotecario'
                              ? 'bg-primary-container text-primary-fixed-dim'
                              : 'bg-surface-container-high text-primary',
                        ]"
                      >
                        {{ getInitials(user.name) }}
                      </div>
                      <div class="flex flex-col min-w-0">
                        <span class="font-label-lg text-label-lg font-bold text-on-surface truncate">
                          {{ user.name }}
                        </span>
                        <span class="font-body-sm text-body-sm text-on-surface-variant truncate">
                          {{ user.email }}
                        </span>
                      </div>
                    </div>
                  </td>
                  <td class="py-3 px-4 font-mono text-xs text-on-surface">
                    {{ user.code }}
                  </td>
                  <td class="py-3 px-4">
                    <span
                      v-if="user.role === 'Admin'"
                      class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full font-label-sm text-label-sm font-semibold bg-primary-container text-white"
                    >
                      <span class="material-symbols-outlined text-[14px]">shield</span>
                      <span>Admin</span>
                    </span>
                    <span
                      v-else-if="user.role === 'Bibliotecario'"
                      class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full font-label-sm text-label-sm font-semibold bg-surface-container text-primary"
                    >
                      <span class="material-symbols-outlined text-[14px]">local_library</span>
                      <span>Bibliotecario</span>
                    </span>
                    <span
                      v-else
                      class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full font-label-sm text-label-sm font-semibold bg-surface-container-low text-on-surface-variant"
                    >
                      <span class="material-symbols-outlined text-[14px]">school</span>
                      <span>Lector</span>
                    </span>
                  </td>
                  <td class="py-3 px-4 text-on-surface-variant font-body-sm text-body-sm">
                    {{ user.lastAccess }}
                  </td>
                  <td class="py-3 px-4">
                    <span
                      :class="[
                        'inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full font-label-sm text-label-sm font-semibold',
                        user.status === 'Activo'
                          ? 'bg-secondary-container text-on-secondary-container'
                          : 'bg-error-container text-on-error-container',
                      ]"
                    >
                      <span
                        :class="[
                          'w-1.5 h-1.5 rounded-full inline-block',
                          user.status === 'Activo' ? 'bg-secondary' : 'bg-error',
                        ]"
                      ></span>
                      <span>{{ user.status }}</span>
                    </span>
                  </td>
                  <td class="py-3 px-4 text-right">
                    <div class="flex items-center justify-end gap-1">
                      <button
                        type="button"
                        class="p-1.5 rounded-lg text-primary hover:bg-surface-container transition-colors cursor-pointer"
                        title="Cambiar Rol"
                        @click="cycleUserRole(user)"
                      >
                        <span class="material-symbols-outlined text-[18px]">manage_accounts</span>
                      </button>
                      <button
                        type="button"
                        class="p-1.5 rounded-lg text-error hover:bg-error-container hover:text-on-error-container transition-colors cursor-pointer"
                        :title="user.status === 'Activo' ? 'Suspender Usuario' : 'Reactivar Usuario'"
                        @click="toggleUserStatus(user)"
                      >
                        <span class="material-symbols-outlined text-[18px]">
                          {{ user.status === 'Activo' ? 'block' : 'check_circle' }}
                        </span>
                      </button>
                    </div>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>

          <!-- Pagination -->
          <div class="flex flex-col sm:flex-row items-center justify-between gap-3 pt-4 mt-2 border-t border-slate-200">
            <span class="font-body-sm text-body-sm text-on-surface-variant">
              Mostrando <span class="font-semibold text-primary">{{ rangeStart }} a {{ rangeEnd }}</span> de
              <span class="font-semibold text-primary">{{ filteredUsers.length }}</span> usuarios registrados
            </span>

            <div class="flex items-center gap-1">
              <button
                type="button"
                class="w-8 h-8 rounded-lg flex items-center justify-center text-on-surface-variant hover:bg-surface hover:text-on-surface transition-colors disabled:opacity-40 cursor-pointer"
                :disabled="currentPage <= 1"
                @click="currentPage = Math.max(1, currentPage - 1)"
              >
                <span class="material-symbols-outlined text-[18px]">chevron_left</span>
              </button>
              <button
                v-for="p in pageNumbers"
                :key="p"
                type="button"
                :class="[
                  'w-8 h-8 rounded-lg font-label-md text-label-md font-semibold transition-colors cursor-pointer',
                  currentPage === p ? 'bg-primary text-on-primary' : 'text-on-surface-variant hover:bg-surface',
                ]"
                @click="currentPage = p"
              >
                {{ p }}
              </button>
              <button
                type="button"
                class="w-8 h-8 rounded-lg flex items-center justify-center text-on-surface-variant hover:bg-surface hover:text-on-surface transition-colors disabled:opacity-40 cursor-pointer"
                :disabled="currentPage >= totalPages"
                @click="currentPage = Math.min(totalPages, currentPage + 1)"
              >
                <span class="material-symbols-outlined text-[18px]">chevron_right</span>
              </button>
            </div>

            <div class="flex items-center gap-2 text-on-surface-variant font-label-sm text-label-sm">
              <label for="adminPageSize">Filas por página:</label>
              <select
                id="adminPageSize"
                v-model.number="pageSize"
                class="bg-surface px-2 py-1 rounded text-primary font-medium outline-none border border-slate-200 cursor-pointer"
              >
                <option :value="5">5</option>
                <option :value="10">10</option>
                <option :value="25">25</option>
                <option :value="50">50</option>
              </select>
            </div>
          </div>
        </section>
      </div>
    </main>

    <!-- Feedback Toast -->
    <div
      :class="[
        'fixed bottom-6 right-6 z-50 transition-all duration-300 pointer-events-none',
        toastVisible ? 'translate-y-0 opacity-100' : 'translate-y-24 opacity-0',
      ]"
      role="status"
    >
      <div class="bg-primary text-white px-4 py-3 rounded-xl shadow-xl flex items-center gap-2.5">
        <span class="material-symbols-outlined text-secondary-fixed text-[22px]">{{ toastIcon }}</span>
        <div class="flex flex-col">
          <span class="font-label-lg text-label-lg font-bold">{{ toastTitle }}</span>
          <span class="font-body-sm text-body-sm text-primary-fixed">{{ toastMessage }}</span>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.admin-select {
  -webkit-appearance: none !important;
  appearance: none !important;
  background-image: none !important;
}

/* Isolated grids to prevent global.css .grid collision */
.admin-kpi-grid {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1rem;
}

.admin-split-grid,
.admin-form-grid-2,
.admin-role-grid {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1rem;
  align-items: start;
}

@media (min-width: 640px) {
  .admin-kpi-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
  .admin-role-grid {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}

@media (min-width: 768px) {
  .admin-form-grid-2 {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (min-width: 1024px) {
  .admin-split-grid {
    grid-template-columns: repeat(12, minmax(0, 1fr));
    gap: 1.5rem;
  }
  .admin-col-7 { grid-column: span 7 / span 7; }
  .admin-col-5 { grid-column: span 5 / span 5; }
  .admin-col-12 { grid-column: span 12 / span 12; }
}

@media (min-width: 1280px) {
  .admin-kpi-grid {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }
}
</style>
