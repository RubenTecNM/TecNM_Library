<script setup lang="ts">
import axios from 'axios'
import { computed, onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import ThemeToggleButton from '../../../shared/components/ThemeToggleButton.vue'
import {
  createAttendanceVisit,
  deleteAttendanceVisit,
  fetchAttendanceMajors,
  fetchAttendanceVisits,
  updateAttendanceVisit,
  type MajorApiDto,
  type VisitApiDto,
} from '../api/attendanceApi'

type ServiceType = 'Presencial' | 'Virtual' | 'Reunión' | 'Clase' | 'Mantenimiento' | 'Otra'
type VisitorRoleType = 'Alumno' | 'Docente' | 'Administrativo' | 'Otro'
type GenderType = 'Masculino' | 'Femenino'
type ShiftType = 'Matutino' | 'Vespertino'
type FilterPreset = 'hoy' | 'semana' | 'mes' | 'custom'

interface ServiceOption {
  id: number
  name: ServiceType
  icon: string
  badgeClass: string
  dotClass: string
}

interface VisitorRoleOption {
  name: VisitorRoleType
  icon: string
  tagClass: string
}

interface VisitRecord {
  id: number
  dateIso: string
  timeLabel: string
  shift: ShiftType
  nombre: string
  genero: GenderType
  tipo: VisitorRoleType
  majorId: number | null
  carrera: string
  servicio: ServiceType
  nota?: string
  isNew?: boolean
}

const VISITOR_ROLE_OPTIONS: VisitorRoleOption[] = [
  { name: 'Alumno', icon: 'school', tagClass: 'text-primary' },
  { name: 'Docente', icon: 'badge', tagClass: 'text-amber-900' },
  { name: 'Administrativo', icon: 'corporate_fare', tagClass: 'text-slate-800' },
  { name: 'Otro', icon: 'person_outline', tagClass: 'text-on-surface-variant' },
]

const VISITOR_ROLE_META: Record<VisitorRoleType, VisitorRoleOption> = Object.fromEntries(
  VISITOR_ROLE_OPTIONS.map((opt) => [opt.name, opt]),
) as Record<VisitorRoleType, VisitorRoleOption>

const SERVICE_OPTIONS: ServiceOption[] = [
  {
    id: 1,
    name: 'Presencial',
    icon: 'menu_book',
    badgeClass: 'bg-blue-100 text-blue-800',
    dotClass: 'bg-blue-600',
  },
  {
    id: 2,
    name: 'Virtual',
    icon: 'computer',
    badgeClass: 'bg-emerald-100 text-emerald-800',
    dotClass: 'bg-emerald-600',
  },
  {
    id: 3,
    name: 'Reunión',
    icon: 'groups',
    badgeClass: 'bg-purple-100 text-purple-800',
    dotClass: 'bg-purple-600',
  },
  {
    id: 4,
    name: 'Clase',
    icon: 'co_present',
    badgeClass: 'bg-amber-100 text-amber-900',
    dotClass: 'bg-amber-600',
  },
  {
    id: 5,
    name: 'Mantenimiento',
    icon: 'build',
    badgeClass: 'bg-slate-200 text-slate-800',
    dotClass: 'bg-slate-600',
  },
  {
    id: 6,
    name: 'Otra',
    icon: 'more_horiz',
    badgeClass: 'bg-surface-container text-on-surface',
    dotClass: 'bg-primary',
  },
]

const SERVICE_META: Record<ServiceType, ServiceOption> = Object.fromEntries(
  SERVICE_OPTIONS.map((opt) => [opt.name, opt]),
) as Record<ServiceType, ServiceOption>

const SERVICE_ID_BY_NAME: Record<ServiceType, number> = {
  Presencial: 1,
  Virtual: 2,
  Reunión: 3,
  Clase: 4,
  Mantenimiento: 5,
  Otra: 6,
}

const GENDER_OPTIONS: { name: GenderType; icon: string }[] = [
  { name: 'Masculino', icon: 'male' },
  { name: 'Femenino', icon: 'female' },
]

const DEFAULT_MAJORS: MajorApiDto[] = [
  { id: 1, name: 'Ing. Informática' },
  { id: 2, name: 'Ing. en Gestión Empresarial' },
  { id: 3, name: 'Ing. Mecánica' },
  { id: 4, name: 'Ing. Mecatrónica' },
  { id: 5, name: 'Ing. en Energías Renovables' },
  { id: 6, name: 'Ing. Industrial' },
  { id: 7, name: 'Ing. Electrónica' },
]

function toLocalIsoDate(date: Date): string {
  const year = date.getFullYear()
  const month = String(date.getMonth() + 1).padStart(2, '0')
  const day = String(date.getDate()).padStart(2, '0')
  return `${year}-${month}-${day}`
}

function addDaysIso(baseIso: string, deltaDays: number): string {
  const [y, m, d] = baseIso.split('-').map(Number)
  const dt = new Date(y, (m || 1) - 1, d || 1)
  dt.setDate(dt.getDate() + deltaDays)
  return toLocalIsoDate(dt)
}

function formatDisplayDate(isoDate: string): string {
  const [y, m, d] = isoDate.split('-')
  if (!y || !m || !d) return isoDate
  return `${d}/${m}/${y}`
}

function formatTime12h(date: Date): string {
  let hours = date.getHours()
  const minutes = String(date.getMinutes()).padStart(2, '0')
  const ampm = hours >= 12 ? 'PM' : 'AM'
  hours = hours % 12
  hours = hours || 12
  return `${String(hours).padStart(2, '0')}:${minutes} ${ampm}`
}

function buildEntryTimestamp(dateIso: string, now: Date): string {
  const hh = String(now.getHours()).padStart(2, '0')
  const mm = String(now.getMinutes()).padStart(2, '0')
  const ss = String(now.getSeconds()).padStart(2, '0')
  return `${dateIso}T${hh}:${mm}:${ss}`
}

function normalizeRole(value?: string | null): VisitorRoleType {
  if (value === 'Alumno' || value === 'Docente' || value === 'Administrativo' || value === 'Otro') {
    return value
  }
  return 'Otro'
}

function normalizeService(value?: string | null): ServiceType {
  if (value === 'Física') return 'Presencial'
  if (
    value === 'Presencial' ||
    value === 'Virtual' ||
    value === 'Reunión' ||
    value === 'Clase' ||
    value === 'Mantenimiento' ||
    value === 'Otra'
  ) {
    return value
  }
  return 'Presencial'
}

function normalizeShift(value?: string | null): ShiftType | null {
  const clean = value?.trim().toLowerCase()
  if (clean === 'matutino') return 'Matutino'
  if (clean === 'vespertino') return 'Vespertino'
  return null
}

function normalizeGender(value?: string | null): GenderType {
  return value === 'Femenino' ? 'Femenino' : 'Masculino'
}

function mapApiVisit(dto: VisitApiDto): VisitRecord {
  const parsed = new Date(dto.entryDate)
  const validDate = !Number.isNaN(parsed.getTime())
  const dateIso = validDate ? toLocalIsoDate(parsed) : dto.entryDate.slice(0, 10)
  const timeLabel = validDate ? formatTime12h(parsed) : '00:00 AM'

  return {
    id: dto.id,
    dateIso,
    timeLabel,
    shift: normalizeShift(dto.shift) ?? 'Matutino',
    nombre: dto.visitorName,
    genero: normalizeGender(dto.gender),
    tipo: normalizeRole(dto.visitorType),
    majorId: dto.majorId ?? null,
    carrera: dto.major || 'No aplica',
    servicio: normalizeService(dto.serviceName),
    nota: dto.notes || undefined,
  }
}

const todayIso = toLocalIsoDate(new Date())

const visits = ref<VisitRecord[]>([])
const usingApiData = ref(false)
const isLoadingVisits = ref(false)
const isSubmitting = ref(false)
const deletingVisitId = ref<number | null>(null)
const apiError = ref('')
const borrowerValidationError = ref('')

const majors = ref<MajorApiDto[]>([...DEFAULT_MAJORS])

const form = reactive({
  dateIso: todayIso,
  shift: 'Matutino' as ShiftType,
  visitorInput: '',
  visitorRole: 'Alumno' as VisitorRoleType,
  gender: 'Masculino' as GenderType,
  majorId: 1 as number | null,
  service: 'Presencial' as ServiceType,
  note: '',
})

const isMajorDisabled = computed(() => form.visitorRole !== 'Alumno')

// Edit modal state
const editModalOpen = ref(false)
const isSavingEdit = ref(false)
const editError = ref('')
const editForm = reactive({
  id: 0,
  dateDisplay: '',
  shift: 'Matutino' as ShiftType,
  visitorName: '',
  visitorRole: 'Alumno' as VisitorRoleType,
  gender: 'Masculino' as GenderType,
  majorId: 1 as number | null,
  service: 'Presencial' as ServiceType,
  note: '',
})
const isEditMajorDisabled = computed(() => editForm.visitorRole !== 'Alumno')

function openEditModal(visit: VisitRecord) {
  editForm.id = visit.id
  editForm.dateDisplay = `${formatDisplayDate(visit.dateIso)} • ${visit.timeLabel}`
  editForm.shift = visit.shift
  editForm.visitorName = visit.nombre
  editForm.visitorRole = visit.tipo
  editForm.gender = visit.genero
  editForm.majorId = visit.tipo === 'Alumno' ? (visit.majorId ?? majors.value[0]?.id ?? 1) : null
  editForm.service = visit.servicio
  editForm.note = visit.nota ?? ''
  editError.value = ''
  editModalOpen.value = true
}

function closeEditModal() {
  if (isSavingEdit.value) return
  editModalOpen.value = false
  editError.value = ''
}

function selectEditVisitorRole(roleName: VisitorRoleType) {
  editForm.visitorRole = roleName
  if (roleName !== 'Alumno') {
    editForm.majorId = null
  } else if (editForm.majorId === null) {
    editForm.majorId = majors.value[0]?.id ?? 1
  }
}

async function handleSaveEdit() {
  if (isSavingEdit.value) return
  const cleanName = editForm.visitorName.trim()
  if (!cleanName) {
    editError.value = 'El nombre del visitante es obligatorio.'
    return
  }

  isSavingEdit.value = true
  editError.value = ''

  try {
    const updated = await updateAttendanceVisit(editForm.id, {
      visitorName: cleanName,
      visitorType: editForm.visitorRole,
      gender: editForm.gender,
      majorId: isEditMajorDisabled.value ? null : editForm.majorId,
      serviceId: SERVICE_ID_BY_NAME[editForm.service],
      shift: editForm.shift,
      notes: editForm.note.trim() || null,
    })

    const mapped = mapApiVisit(updated)
    mapped.isNew = true
    setTimeout(() => {
      mapped.isNew = false
    }, 1200)

    const idx = visits.value.findIndex((v) => v.id === mapped.id)
    if (idx !== -1) {
      visits.value[idx] = mapped
    }

    editModalOpen.value = false
    showToast('Visita actualizada', `Se actualizaron los datos de ${mapped.nombre}.`)
  } catch (error) {
    const serverMsg = axios.isAxiosError(error)
      ? (error.response?.data as { message?: string } | undefined)?.message
      : undefined
    editError.value = serverMsg || 'No se pudo actualizar la visita en el servidor.'
  } finally {
    isSavingEdit.value = false
  }
}

let visitsFetchController: AbortController | null = null

// Period filters (default to current week so recent seeded visits are visible immediately)
const filterFrom = ref(todayIso)
const filterTo = ref(todayIso)
const appliedFrom = ref(todayIso)
const appliedTo = ref(todayIso)
const activePreset = ref<FilterPreset>('hoy')

// Pagination
const pageSize = 6
const currentPage = ref(1)

// Toast notification
const toastVisible = ref(false)
const toastTitle = ref('Visita registrada exitosamente')
const toastDetails = ref('Registro añadido a la bitácora institucional')
let toastTimer: ReturnType<typeof setTimeout> | null = null

function showToast(title: string, details: string) {
  toastTitle.value = title
  toastDetails.value = details
  toastVisible.value = true
  if (toastTimer !== null) {
    clearTimeout(toastTimer)
  }
  toastTimer = setTimeout(() => {
    toastVisible.value = false
    toastTimer = null
  }, 3500)
}

function selectVisitorRole(roleName: VisitorRoleType) {
  form.visitorRole = roleName
  if (roleName !== 'Alumno') {
    form.majorId = null
  } else if (form.majorId === null) {
    form.majorId = majors.value[0]?.id ?? 1
  }
}

async function loadMajorsFromApi() {
  try {
    const data = await fetchAttendanceMajors()
    if (data.length > 0) {
      majors.value = data
      if (form.visitorRole === 'Alumno' && !data.some((m) => m.id === form.majorId)) {
        form.majorId = data[0].id
      }
    }
  } catch {
    // Mantiene el catálogo local DEFAULT_MAJORS si el servidor no responde aún
  }
}

function selectGender(genderName: GenderType) {
  form.gender = genderName
}

function selectService(serviceName: ServiceType) {
  form.service = serviceName
}

async function loadVisitsFromApi() {
  visitsFetchController?.abort()
  const controller = new AbortController()
  visitsFetchController = controller

  isLoadingVisits.value = true
  apiError.value = ''

  try {
    const data = await fetchAttendanceVisits(
      { from: appliedFrom.value, to: appliedTo.value },
      controller.signal,
    )
    visits.value = data.map(mapApiVisit)
    usingApiData.value = true
  } catch (error) {
    if (axios.isCancel(error) || (error as { name?: string })?.name === 'AbortError') {
      return
    }
    apiError.value = 'No se pudo conectar con el servidor de asistencias.'
  } finally {
    if (visitsFetchController === controller) {
      isLoadingVisits.value = false
    }
  }
}

async function handleRegisterVisit() {
  if (isSubmitting.value) return

  const cleanVisitorName = form.visitorInput.trim()
  if (!cleanVisitorName) {
    borrowerValidationError.value = 'Escribe el nombre del visitante antes de registrar.'
    return
  }

  const now = new Date()
  const currentTodayIso = toLocalIsoDate(now)
  form.dateIso = currentTodayIso
  const entryDate = buildEntryTimestamp(currentTodayIso, now)
  const serviceId = SERVICE_ID_BY_NAME[form.service]

  isSubmitting.value = true
  borrowerValidationError.value = ''
  apiError.value = ''

  try {
    const created = await createAttendanceVisit({
      visitorName: cleanVisitorName,
      visitorType: form.visitorRole,
      gender: form.gender,
      majorId: isMajorDisabled.value ? null : form.majorId,
      serviceId,
      entryDate,
      shift: form.shift,
      notes: form.note.trim() || null,
    })

    const mapped = mapApiVisit(created)
    mapped.isNew = true
    setTimeout(() => {
      mapped.isNew = false
    }, 1200)

    const rangeAdjusted = currentTodayIso < appliedFrom.value || currentTodayIso > appliedTo.value
    if (currentTodayIso < appliedFrom.value) {
      filterFrom.value = currentTodayIso
      appliedFrom.value = currentTodayIso
      activePreset.value = 'custom'
    }
    if (currentTodayIso > appliedTo.value) {
      filterTo.value = currentTodayIso
      appliedTo.value = currentTodayIso
      activePreset.value = 'custom'
    }

    if (rangeAdjusted) {
      await loadVisitsFromApi()
    } else {
      visits.value.unshift(mapped)
    }

    currentPage.value = 1
    showToast(
      'Visita registrada exitosamente',
      `Registrado: ${mapped.nombre} (${mapped.servicio} - Turno ${mapped.shift})`,
    )

    form.visitorInput = ''
    form.note = ''
  } catch (error) {
    const serverMsg = axios.isAxiosError(error)
      ? (error.response?.data as { message?: string } | undefined)?.message
      : undefined
    apiError.value = serverMsg || 'No se pudo registrar la visita en el servidor.'
  } finally {
    isSubmitting.value = false
  }
}

async function handleDeleteVisit(visit: VisitRecord) {
  if (deletingVisitId.value !== null) return
  if (!window.confirm('¿Desea anular esta entrada del registro de asistencias?')) {
    return
  }

  deletingVisitId.value = visit.id
  apiError.value = ''

  try {
    await deleteAttendanceVisit(visit.id)
    visits.value = visits.value.filter((item) => item.id !== visit.id)
    if (currentPage.value > totalPages.value) {
      currentPage.value = totalPages.value
    }
    showToast('Registro anulado', `Se anuló la visita de ${visit.nombre}.`)
  } catch (error) {
    const serverMsg = axios.isAxiosError(error)
      ? (error.response?.data as { message?: string } | undefined)?.message
      : undefined
    apiError.value = serverMsg || 'No se pudo anular el registro en el servidor.'
  } finally {
    deletingVisitId.value = null
  }
}

function applyDateFilter() {
  if (filterFrom.value && filterTo.value && filterFrom.value > filterTo.value) {
    const temp = filterFrom.value
    filterFrom.value = filterTo.value
    filterTo.value = temp
  }
  appliedFrom.value = filterFrom.value || todayIso
  appliedTo.value = filterTo.value || todayIso
  currentPage.value = 1
  void loadVisitsFromApi()
  showToast(
    'Filtro aplicado',
    `Mostrando visitas del ${formatDisplayDate(appliedFrom.value)} al ${formatDisplayDate(appliedTo.value)}.`,
  )
}

function setFilterPreset(preset: 'hoy' | 'semana' | 'mes') {
  activePreset.value = preset
  if (preset === 'hoy') {
    filterFrom.value = todayIso
    filterTo.value = todayIso
  } else if (preset === 'semana') {
    filterFrom.value = addDaysIso(todayIso, -6)
    filterTo.value = todayIso
  } else if (preset === 'mes') {
    const [y, m] = todayIso.split('-')
    filterFrom.value = `${y}-${m}-01`
    filterTo.value = todayIso
  }
  appliedFrom.value = filterFrom.value
  appliedTo.value = filterTo.value
  currentPage.value = 1
  void loadVisitsFromApi()
  showToast(
    'Periodo actualizado',
    `Consulta del ${formatDisplayDate(appliedFrom.value)} al ${formatDisplayDate(appliedTo.value)}.`,
  )
}

function onManualDateInput() {
  activePreset.value = 'custom'
}

const filteredVisits = computed(() => {
  if (usingApiData.value) {
    return visits.value
  }
  return visits.value.filter((visit) => {
    const afterStart = !appliedFrom.value || visit.dateIso >= appliedFrom.value
    const beforeEnd = !appliedTo.value || visit.dateIso <= appliedTo.value
    return afterStart && beforeEnd
  })
})

const totalCount = computed(() => filteredVisits.value.length)
const matutinoCount = computed(
  () => filteredVisits.value.filter((visit) => visit.shift === 'Matutino').length,
)
const vespertinoCount = computed(
  () => filteredVisits.value.filter((visit) => visit.shift === 'Vespertino').length,
)

const totalPages = computed(() => Math.max(1, Math.ceil(filteredVisits.value.length / pageSize)))

const paginatedVisits = computed(() => {
  const start = (currentPage.value - 1) * pageSize
  return filteredVisits.value.slice(start, start + pageSize)
})

const rangeStart = computed(() => {
  if (filteredVisits.value.length === 0) return 0
  return (currentPage.value - 1) * pageSize + 1
})

const rangeEnd = computed(() =>
  Math.min(currentPage.value * pageSize, filteredVisits.value.length),
)

const pageNumbers = computed(() => Array.from({ length: totalPages.value }, (_, idx) => idx + 1))

function exportToCSV() {
  const headers = ['Fecha', 'Hora', 'Turno', 'Nombre', 'Género', 'Tipo de Visitante', 'Carrera', 'Servicio', 'Nota']
  const rows = filteredVisits.value.map((visit) => [
    formatDisplayDate(visit.dateIso),
    visit.timeLabel,
    visit.shift,
    visit.nombre,
    visit.genero,
    visit.tipo,
    visit.carrera,
    visit.servicio,
    visit.nota ?? '',
  ])

  const escapeCsv = (val: string) => `"${val.replace(/"/g, '""')}"`
  const csvContent =
    '\uFEFF' +
    [headers, ...rows].map((row) => row.map((cell) => escapeCsv(String(cell))).join(',')).join('\n')

  const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.setAttribute('download', `registro_asistencias_${appliedFrom.value}_a_${appliedTo.value}.csv`)
  document.body.appendChild(link)
  link.click()
  document.body.removeChild(link)
  URL.revokeObjectURL(url)

  showToast('Reporte CSV generado', `Se exportaron ${filteredVisits.value.length} visitas del periodo.`)
}

onMounted(() => {
  void loadMajorsFromApi()
  void loadVisitsFromApi()
})

onBeforeUnmount(() => {
  if (toastTimer !== null) clearTimeout(toastTimer)
  visitsFetchController?.abort()
})
</script>

<template>
  <div class="attendance-page flex flex-col min-h-screen bg-background">
    <!-- Top Institutional Header -->
    <header
      class="w-full px-4 sm:px-space-xl pt-space-lg pb-space-md flex flex-col gap-space-xs bg-surface-container-lowest shadow-[0_1px_8px_rgba(0,0,0,0.04)]"
    >
      <div class="flex flex-wrap items-center justify-between gap-3">
        <div class="flex flex-col">
          <h1 class="font-headline-lg !text-[24px] sm:!text-[30px] text-primary font-bold tracking-tight !leading-tight">
            Biblioteca Tec Monclova
          </h1>
        </div>
        <div class="flex items-center gap-space-sm">
          <ThemeToggleButton />
          <div class="flex items-center gap-space-xs bg-surface-container-low px-space-md py-space-xs rounded-full">
            <span class="w-2 h-2 rounded-full bg-emerald-600"></span>
            <span class="font-label-sm text-label-sm text-on-surface-variant font-medium">
              Servicio Activo • Sala General
            </span>
          </div>
        </div>
      </div>
    </header>

    <main class="w-full flex-1 px-4 sm:px-space-xl py-space-lg bg-background">
      <div class="flex flex-col w-full gap-space-lg">
        <!-- Dynamic Notification Toast -->
        <div
          :class="[
            'fixed top-6 right-4 sm:right-8 z-50 transition-all duration-300 ease-out flex items-center gap-space-md bg-primary text-on-primary px-space-lg py-space-md rounded-xl shadow-xl border-l-4 border-secondary-fixed max-w-md',
            toastVisible
              ? 'translate-y-0 opacity-100 pointer-events-auto'
              : '-translate-y-24 opacity-0 pointer-events-none',
          ]"
          role="status"
          aria-live="polite"
        >
          <span class="material-symbols-outlined text-secondary-fixed text-[26px] shrink-0">check_circle</span>
          <div class="flex flex-col min-w-0">
            <span class="font-headline-sm text-headline-sm text-on-primary">{{ toastTitle }}</span>
            <span class="font-body-sm text-body-sm text-primary-fixed truncate">{{ toastDetails }}</span>
          </div>
        </div>

        <!-- Header Banner Section -->
        <section
          class="flex flex-col md:flex-row md:items-center justify-between gap-space-md bg-surface-container-lowest p-space-lg rounded-xl shadow-sm"
        >
          <div class="flex items-center gap-space-md">
            <div class="flex flex-col">
              <div class="flex items-center gap-space-sm flex-wrap">
                <span class="font-label-sm text-label-sm uppercase tracking-wider text-secondary font-bold">
                  TecNM • Campus Monclova
                </span>
              </div>
              <h2 class="font-headline-md !text-[22px] text-primary mt-0.5 font-semibold">
                Registro de Asistencias y Visitas Diarias
              </h2>
              <p class="font-body-sm text-body-sm !text-on-surface-variant !max-w-none mt-0.5">
                Control de afluencia, consulta en sala de lectura, módulos virtuales y aulas magnas.
              </p>
            </div>
          </div>

          <div class="flex items-center gap-space-sm shrink-0 self-start md:self-auto">
            <div class="flex items-center gap-space-xs bg-surface-container-low px-space-md py-space-sm rounded-lg">
              <span class="material-symbols-outlined text-primary text-[20px]">calendar_today</span>
              <div class="flex flex-col text-right">
                <span class="font-label-sm text-label-sm text-on-surface-variant uppercase">Periodo Vigente</span>
                <span class="font-label-lg text-label-lg text-primary font-bold">Ago - Dic 2026</span>
              </div>
            </div>
          </div>
        </section>

        <!-- Error Banner -->
        <div
          v-if="apiError"
          class="px-4 py-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs font-medium flex items-center justify-between gap-3"
          role="alert"
        >
          <span class="flex items-center gap-2">
            <span class="material-symbols-outlined text-[18px]">error</span>
            <span>{{ apiError }}</span>
          </span>
          <button
            type="button"
            class="px-2.5 py-1 rounded-lg bg-rose-100 hover:bg-rose-200 font-semibold transition-colors"
            @click="loadVisitsFromApi"
          >
            Reintentar
          </button>
        </div>

        <!-- Top Section: 'Nueva Visita' Registration Form Card -->
        <section class="bg-surface-container-lowest rounded-xl shadow-sm overflow-visible">
          <div class="bg-primary-container px-space-lg py-space-md flex items-center justify-between text-on-primary rounded-t-xl">
            <div class="flex items-center gap-space-sm">
              <span class="material-symbols-outlined text-[22px]">how_to_reg</span>
              <h3 class="font-headline-sm !text-[18px] text-on-primary tracking-wide font-semibold">
                Nueva Visita
              </h3>
            </div>
          </div>

          <form class="p-space-lg flex flex-col gap-space-lg" @submit.prevent="handleRegisterVisit">
            <!-- Row 1: Fecha & Turno -->
            <div class="attendance-date-shift-grid">
              <div class="attendance-col-fecha flex flex-col gap-space-xs">
                <label
                  class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1.5"
                  for="fechaInput"
                >
                  <span class="material-symbols-outlined text-primary text-[18px]">event</span>
                  Fecha:
                </label>
                <div class="relative">
                  <input
                    id="fechaInput"
                    v-model="form.dateIso"
                    :min="todayIso"
                    :max="todayIso"
                    disabled
                    readonly
                    tabindex="-1"
                    class="w-full !h-11 !min-h-0 !px-space-md !py-0 !rounded-lg bg-slate-100 text-slate-600 font-body-md !text-[14px] cursor-not-allowed select-none border border-slate-200 pointer-events-none disabled:opacity-90"
                    title="La fecha se asigna automáticamente al día actual"
                    type="date"
                  />
                </div>
              </div>

              <div class="attendance-col-turno flex flex-col gap-space-xs">
                <label
                  class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1.5"
                  for="turnoSelect"
                >
                  <span class="material-symbols-outlined text-primary text-[18px]">schedule</span>
                  Turno:
                </label>
                <div class="relative">
                  <select
                    id="turnoSelect"
                    v-model="form.shift"
                    class="w-full !h-11 !min-h-0 !pl-space-md !pr-10 !py-0 !rounded-lg bg-surface-container-low text-on-surface font-body-md !text-[14px] focus:outline-none focus:bg-surface-container-lowest focus:ring-2 focus:ring-primary appearance-none cursor-pointer border border-transparent"
                  >
                    <option value="Matutino">Matutino</option>
                    <option value="Vespertino">Vespertino</option>
                  </select>
                  <span
                    class="material-symbols-outlined absolute right-3 top-3 text-on-surface-variant text-[20px] pointer-events-none"
                  >
                    expand_more
                  </span>
                </div>
              </div>
            </div>

            <!-- Row 2: Nombre del Visitante -->
            <div class="flex flex-col gap-space-xs">
              <label
                class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1.5"
                for="usuarioSearchInput"
              >
                <span class="material-symbols-outlined text-primary text-[18px]">person</span>
                Nombre del Visitante:
              </label>

              <div class="relative">
                <div class="absolute inset-y-0 left-0 pl-3.5 flex items-center pointer-events-none">
                  <span class="material-symbols-outlined text-primary text-[20px]">badge</span>
                </div>
                <input
                  id="usuarioSearchInput"
                  v-model="form.visitorInput"
                  autocomplete="off"
                  class="w-full !h-11 !min-h-0 !pl-11 !pr-4 !py-0 !rounded-lg bg-surface-container-low text-on-surface font-body-md !text-[14px] focus:outline-none focus:bg-surface-container-lowest focus:ring-2 focus:ring-primary shadow-inner border border-transparent"
                  placeholder="Ej. Juan Carlos Pérez Morales"
                  maxlength="150"
                  required
                  type="text"
                  @input="borrowerValidationError = ''"
                />
              </div>

              <p
                v-if="borrowerValidationError"
                class="font-body-sm text-xs !text-error !max-w-none mt-0.5 flex items-center gap-1"
                role="alert"
              >
                <span class="material-symbols-outlined text-[15px]">warning</span>
                <span>{{ borrowerValidationError }}</span>
              </p>
            </div>

            <!-- Row 2.2: Género y Carrera / Área -->
            <div class="attendance-date-shift-grid">
              <div class="attendance-col-fecha flex flex-col gap-space-xs">
                <label
                  class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1.5"
                  for="carreraSelect"
                >
                  <span class="material-symbols-outlined text-primary text-[18px]">school</span>
                  Carrera:
                </label>
                <div class="relative">
                  <select
                    id="carreraSelect"
                    v-model="form.majorId"
                    :disabled="isMajorDisabled"
                    class="w-full !h-11 !min-h-0 !pl-space-md !pr-10 !py-0 !rounded-lg bg-surface-container-low text-on-surface font-body-md !text-[14px] focus:outline-none focus:bg-surface-container-lowest focus:ring-2 focus:ring-primary appearance-none cursor-pointer border border-transparent disabled:opacity-60 disabled:cursor-not-allowed disabled:bg-surface-container"
                  >
                    <option v-if="isMajorDisabled" :value="null">No aplica</option>
                    <option v-for="majorOption in majors" :key="majorOption.id" :value="majorOption.id">
                      {{ majorOption.name }}
                    </option>
                  </select>
                  <span
                    class="material-symbols-outlined absolute right-3 top-3 text-on-surface-variant text-[20px] pointer-events-none"
                  >
                    expand_more
                  </span>
                </div>
              </div>

              <div class="attendance-col-turno flex flex-col gap-space-xs">
                <span class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1.5">
                  <span class="material-symbols-outlined text-primary text-[18px]">wc</span>
                  Género:
                </span>
                <div class="flex flex-wrap gap-2">
                  <button
                    v-for="genderOption in GENDER_OPTIONS"
                    :key="genderOption.name"
                    type="button"
                    :class="[
                      'flex-1 !h-11 px-4 rounded-lg font-label-lg text-label-lg font-medium transition-all flex items-center justify-center gap-1.5',
                      form.gender === genderOption.name
                        ? 'shadow-md bg-primary text-on-primary'
                        : 'shadow-sm bg-surface-container text-on-surface hover:bg-surface-container-high',
                    ]"
                    @click="selectGender(genderOption.name)"
                  >
                    <span class="material-symbols-outlined text-[18px]">{{ genderOption.icon }}</span>
                    <span>{{ genderOption.name }}</span>
                  </button>
                </div>
              </div>
            </div>

            <!-- Row 2.5: Tipo de Visitante -->
            <div class="flex flex-col gap-space-xs">
              <span class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1.5">
                <span class="material-symbols-outlined text-primary text-[18px]">assignment_ind</span>
                Tipo de Visitante:
              </span>
              <div class="flex flex-wrap gap-2.5 pt-1">
                <button
                  v-for="roleOption in VISITOR_ROLE_OPTIONS"
                  :key="roleOption.name"
                  type="button"
                  :class="[
                    'px-4 py-2 rounded-lg font-label-lg text-label-lg font-medium transition-all flex items-center gap-2',
                    form.visitorRole === roleOption.name
                      ? 'shadow-md bg-primary text-on-primary'
                      : 'shadow-sm bg-surface-container text-on-surface hover:bg-surface-container-high',
                  ]"
                  @click="selectVisitorRole(roleOption.name)"
                >
                  <span class="material-symbols-outlined text-[18px]">{{ roleOption.icon }}</span>
                  <span>{{ roleOption.name }}</span>
                </button>
              </div>
            </div>

            <!-- Row 3: Servicio / Motivo -->
            <div class="flex flex-col gap-space-xs">
              <span class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1.5">
                <span class="material-symbols-outlined text-primary text-[18px]">category</span>
                Servicio / Motivo:
              </span>
              <div class="flex flex-wrap gap-2.5 pt-1">
                <button
                  v-for="option in SERVICE_OPTIONS"
                  :key="option.name"
                  type="button"
                  :class="[
                    'px-5 py-2.5 rounded-lg font-label-lg text-label-lg font-medium transition-all flex items-center gap-2',
                    form.service === option.name
                      ? 'shadow-md bg-primary text-on-primary'
                      : 'shadow-sm bg-surface-container text-on-surface hover:bg-surface-container-high',
                  ]"
                  @click="selectService(option.name)"
                >
                  <span class="material-symbols-outlined text-[18px]">{{ option.icon }}</span>
                  <span>{{ option.name }}</span>
                </button>
              </div>
            </div>

            <!-- Row 4: Nota / Observaciones -->
            <div class="flex flex-col gap-space-xs">
              <label
                class="font-label-lg text-label-lg text-on-surface font-semibold flex items-center gap-1.5"
                for="notaObservacionInput"
              >
                <span class="material-symbols-outlined text-primary text-[18px]">notes</span>
                Nota / Observaciones:
              </label>
              <div class="relative">
                <input
                  id="notaObservacionInput"
                  v-model="form.note"
                  autocomplete="off"
                  class="w-full !h-11 !min-h-0 !px-space-md !py-0 !rounded-lg bg-surface-container-low text-on-surface font-body-md !text-[14px] focus:outline-none focus:bg-surface-container-lowest focus:ring-2 focus:ring-primary shadow-inner border border-transparent"
                  placeholder="Ej. Préstamo de equipo, consulta específica de tesis, etc. (Opcional)"
                  type="text"
                />
              </div>
            </div>

            <!-- Main Action Submit Button -->
            <div>
              <button
                class="w-full h-12 rounded-lg bg-primary hover:bg-primary-container text-on-primary font-headline-sm text-headline-sm font-semibold shadow-md flex items-center justify-center gap-space-sm transition-all duration-150 transform active:scale-[0.99] disabled:opacity-60"
                :disabled="isSubmitting"
                type="submit"
              >
                <span class="material-symbols-outlined text-[22px]">
                  {{ isSubmitting ? 'progress_activity' : 'how_to_reg' }}
                </span>
                <span>{{ isSubmitting ? 'Registrando visita...' : 'Registrar Visita' }}</span>
              </button>
            </div>
          </form>
        </section>

        <!-- Bottom Section: 'Historial de Visitas Registradas' -->
        <section class="bg-surface-container-lowest rounded-xl shadow-sm overflow-hidden flex flex-col gap-space-md p-space-lg">
          <!-- Table Header & Metric Chips Row -->
          <div class="flex flex-col lg:flex-row lg:items-center justify-between gap-space-md">
            <div>
              <div class="flex items-center gap-space-sm">
                <span class="material-symbols-outlined text-primary text-[24px]">history</span>
                <h3 class="font-headline-md !text-[22px] text-primary font-semibold">
                  Historial de Visitas Registradas
                </h3>
              </div>
              <p class="font-body-sm text-body-sm !text-on-surface-variant !max-w-none mt-0.5">
                Auditoría en tiempo real para acreditaciones y reportes del Tecnológico de Monclova.
              </p>
            </div>

            <!-- Metric Pills -->
            <div class="flex items-center gap-space-sm flex-wrap">
              <div class="bg-surface-container-low px-space-md py-2 rounded-lg flex items-center gap-2 shadow-inner">
                <span class="font-label-sm text-label-sm text-on-surface-variant uppercase font-semibold">
                  Total periodo:
                </span>
                <span class="font-headline-sm text-headline-sm text-primary font-bold">{{ totalCount }}</span>
              </div>
              <div class="bg-surface-container-low px-space-md py-2 rounded-lg flex items-center gap-2 shadow-inner">
                <span class="w-2.5 h-2.5 rounded-full bg-amber-500"></span>
                <span class="font-label-sm text-label-sm text-on-surface-variant uppercase font-semibold">
                  Matutino:
                </span>
                <span class="font-headline-sm text-headline-sm text-on-surface font-bold">{{ matutinoCount }}</span>
              </div>
              <div class="bg-surface-container-low px-space-md py-2 rounded-lg flex items-center gap-2 shadow-inner">
                <span class="w-2.5 h-2.5 rounded-full bg-indigo-500"></span>
                <span class="font-label-sm text-label-sm text-on-surface-variant uppercase font-semibold">
                  Vespertino:
                </span>
                <span class="font-headline-sm text-headline-sm text-on-surface font-bold">{{ vespertinoCount }}</span>
              </div>
            </div>
          </div>

          <!-- Time Period Filter Bar -->
          <div class="bg-surface-container-low p-space-md rounded-xl flex flex-col lg:flex-row lg:items-center justify-between gap-4">
            <div class="flex flex-wrap items-center gap-4">
              <div class="flex flex-wrap items-center gap-2">
                <span class="font-label-lg text-label-lg text-primary font-bold flex items-center gap-1.5 shrink-0">
                  <span class="material-symbols-outlined text-[18px]">date_range</span>
                  Periodo de consulta:
                </span>
                <div class="flex flex-wrap items-center gap-2">
                  <input
                    id="filtroDesde"
                    v-model="filterFrom"
                    class="!w-auto !h-10 !min-h-0 !px-3 !py-0 !rounded-lg bg-surface-container-lowest text-on-surface font-body-sm !text-[12px] focus:outline-none focus:ring-2 focus:ring-primary shadow-sm border border-transparent"
                    aria-label="Fecha inicial"
                    type="date"
                    @input="onManualDateInput"
                  />
                  <span class="font-body-sm text-body-sm text-on-surface-variant">al</span>
                  <input
                    id="filtroHasta"
                    v-model="filterTo"
                    class="!w-auto !h-10 !min-h-0 !px-3 !py-0 !rounded-lg bg-surface-container-lowest text-on-surface font-body-sm !text-[12px] focus:outline-none focus:ring-2 focus:ring-primary shadow-sm border border-transparent"
                    aria-label="Fecha final"
                    type="date"
                    @input="onManualDateInput"
                  />
                </div>
                <button
                  class="h-10 px-4 rounded-lg bg-primary text-on-primary font-label-lg text-label-lg hover:bg-primary-container transition-colors shadow-sm flex items-center gap-1.5 shrink-0"
                  type="button"
                  @click="applyDateFilter"
                >
                  <span class="material-symbols-outlined text-[18px]">filter_alt</span>
                  <span>Filtrar</span>
                </button>
              </div>

              <div class="flex items-center gap-1 bg-surface-container-lowest p-1 rounded-lg shadow-sm">
                <button
                  type="button"
                  :class="[
                    'px-3 py-1 rounded text-[12px] font-semibold transition-colors',
                    activePreset === 'hoy'
                      ? 'bg-primary text-on-primary'
                      : 'text-on-surface-variant hover:bg-surface-container',
                  ]"
                  @click="setFilterPreset('hoy')"
                >
                  Hoy
                </button>
                <button
                  type="button"
                  :class="[
                    'px-3 py-1 rounded text-[12px] font-semibold transition-colors',
                    activePreset === 'semana'
                      ? 'bg-primary text-on-primary'
                      : 'text-on-surface-variant hover:bg-surface-container',
                  ]"
                  @click="setFilterPreset('semana')"
                >
                  Semana
                </button>
                <button
                  type="button"
                  :class="[
                    'px-3 py-1 rounded text-[12px] font-semibold transition-colors',
                    activePreset === 'mes'
                      ? 'bg-primary text-on-primary'
                      : 'text-on-surface-variant hover:bg-surface-container',
                  ]"
                  @click="setFilterPreset('mes')"
                >
                  Mes
                </button>
              </div>
            </div>

            <div class="flex items-center gap-2 shrink-0 self-end lg:self-center">
              <button
                class="h-10 px-4 rounded-lg bg-surface-container-lowest hover:bg-surface-container text-primary font-label-lg text-label-lg shadow-sm transition-all flex items-center gap-1.5"
                title="Exportar asistencias a hoja de cálculo"
                type="button"
                @click="exportToCSV"
              >
                <span class="material-symbols-outlined text-emerald-700 text-[18px]">download</span>
                <span>Exportar CSV</span>
              </button>
            </div>
          </div>

          <!-- Attendance Table Container -->
          <div class="overflow-x-auto rounded-lg">
            <table id="visitasTable" class="w-full text-left border-collapse">
              <thead>
                <tr class="bg-surface-container-low text-on-surface-variant font-label-md text-label-md uppercase tracking-wider">
                  <th class="!py-space-md !px-space-md">Fecha</th>
                  <th class="!py-space-md !px-space-md">Hora</th>
                  <th class="!py-space-md !px-space-md">Nombre</th>
                  <th class="!py-space-md !px-space-md">Carrera</th>
                  <th class="!py-space-md !px-space-md">Género</th>
                  <th class="!py-space-md !px-space-md">Servicio</th>
                  <th class="!py-space-md !px-space-md text-center">Editar</th>
                  <th class="!py-space-md !px-space-md text-center">Acción</th>
                </tr>
              </thead>
              <tbody class="divide-y divide-surface-container-low font-body-md text-body-md text-on-surface">
                <tr v-if="isLoadingVisits">
                  <td colspan="8" class="!py-10 !px-space-md text-center text-on-surface-variant text-sm">
                    Cargando visitas del periodo...
                  </td>
                </tr>
                <tr v-else-if="paginatedVisits.length === 0">
                  <td colspan="8" class="!py-10 !px-space-md text-center text-on-surface-variant text-sm">
                    No hay visitas registradas en el periodo seleccionado.
                  </td>
                </tr>
                <tr
                  v-for="visit in paginatedVisits"
                  :key="visit.id"
                  :class="[
                    'hover:bg-surface-container-low/60 transition-colors',
                    visit.isNew ? 'bg-surface-container-low/80' : '',
                  ]"
                >
                  <td class="!py-3 !px-space-md font-body-sm text-body-sm text-on-surface-variant whitespace-nowrap">
                    {{ formatDisplayDate(visit.dateIso) }}
                  </td>
                  <td class="!py-3 !px-space-md font-label-md text-label-md text-primary font-semibold whitespace-nowrap">
                    {{ visit.timeLabel }}
                  </td>
                  <td class="!py-3 !px-space-md">
                    <div class="flex flex-col">
                      <span class="font-label-lg text-label-lg text-on-surface font-semibold">{{ visit.nombre }}</span>
                      <span
                        :class="[
                          'inline-flex items-center gap-1 font-label-sm text-[11px] font-medium mt-0.5',
                          VISITOR_ROLE_META[visit.tipo].tagClass,
                        ]"
                      >
                        <span class="material-symbols-outlined text-[14px]">
                          {{ VISITOR_ROLE_META[visit.tipo].icon }}
                        </span>
                        <span>{{ visit.tipo }} • {{ visit.shift }}</span>
                      </span>
                      <span v-if="visit.nota" class="font-body-sm text-[11px] text-on-surface-variant mt-0.5">
                        {{ visit.nota }}
                      </span>
                    </div>
                  </td>
                  <td class="!py-3 !px-space-md text-on-surface-variant">
                    <span class="inline-block bg-surface-container px-2 py-0.5 rounded text-[12px]">
                      {{ visit.carrera }}
                    </span>
                  </td>
                  <td class="!py-3 !px-space-md whitespace-nowrap">
                    <span
                      :class="[
                        'inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-[12px] font-medium border',
                        visit.genero === 'Femenino'
                          ? 'bg-rose-50 text-rose-700 border-rose-200/60 dark:bg-rose-950/60 dark:text-rose-300 dark:border-rose-800/40'
                          : 'bg-blue-50 text-blue-700 border-blue-200/60 dark:bg-blue-950/60 dark:text-blue-300 dark:border-blue-800/40',
                      ]"
                    >
                      <span class="text-[13px] font-bold">{{ visit.genero === 'Femenino' ? '♀' : '♂' }}</span>
                      <span>{{ visit.genero }}</span>
                    </span>
                  </td>
                  <td class="!py-3 !px-space-md whitespace-nowrap">
                    <span
                      :class="[
                        'inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-[12px] font-semibold',
                        SERVICE_META[visit.servicio].badgeClass,
                      ]"
                    >
                      <span :class="['w-1.5 h-1.5 rounded-full', SERVICE_META[visit.servicio].dotClass]"></span>
                      <span>{{ visit.servicio }}</span>
                    </span>
                  </td>
                  <td class="!py-3 !px-space-md text-center">
                    <button
                      class="w-8 h-8 rounded-lg bg-surface-container-low hover:bg-primary hover:text-on-primary text-primary inline-flex items-center justify-center transition-all shadow-sm border border-outline-variant/30"
                      title="Editar registro de visita"
                      aria-label="Editar registro de visita"
                      type="button"
                      @click="openEditModal(visit)"
                    >
                      <span class="material-symbols-outlined text-[18px]">edit</span>
                    </button>
                  </td>
                  <td class="!py-3 !px-space-md text-center">
                    <button
                      class="w-8 h-8 rounded-full hover:bg-error-container text-on-surface-variant hover:text-error inline-flex items-center justify-center transition-colors disabled:opacity-40"
                      :disabled="deletingVisitId === visit.id"
                      title="Anular o cancelar registro"
                      aria-label="Anular registro de visita"
                      type="button"
                      @click="handleDeleteVisit(visit)"
                    >
                      <span class="material-symbols-outlined text-[18px]">cancel</span>
                    </button>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>

          <!-- Table Footer: Pagination & Records Summary -->
          <div class="flex flex-col sm:flex-row items-center justify-between gap-space-md pt-space-sm">
            <div class="font-body-sm text-body-sm text-on-surface-variant">
              Mostrando
              <span class="font-semibold text-on-surface">{{ rangeStart }} - {{ rangeEnd }}</span>
              de
              <span class="font-semibold text-on-surface">{{ totalCount }}</span>
              visitas registradas
            </div>

            <div class="flex items-center gap-1 bg-surface-container-low p-1 rounded-lg">
              <button
                class="w-8 h-8 rounded flex items-center justify-center text-on-surface-variant hover:bg-surface-container-lowest transition-colors disabled:opacity-40"
                :disabled="currentPage <= 1"
                title="Página anterior"
                aria-label="Página anterior"
                type="button"
                @click="currentPage = Math.max(1, currentPage - 1)"
              >
                <span class="material-symbols-outlined text-[18px]">chevron_left</span>
              </button>
              <button
                v-for="page in pageNumbers"
                :key="page"
                type="button"
                :class="[
                  'w-8 h-8 rounded flex items-center justify-center font-label-md text-label-md font-semibold transition-colors',
                  currentPage === page
                    ? 'bg-primary text-on-primary shadow-sm'
                    : 'text-on-surface hover:bg-surface-container-lowest',
                ]"
                @click="currentPage = page"
              >
                {{ page }}
              </button>
              <button
                class="w-8 h-8 rounded flex items-center justify-center text-on-surface-variant hover:bg-surface-container-lowest transition-colors disabled:opacity-40"
                :disabled="currentPage >= totalPages"
                title="Página siguiente"
                aria-label="Página siguiente"
                type="button"
                @click="currentPage = Math.min(totalPages, currentPage + 1)"
              >
                <span class="material-symbols-outlined text-[18px]">chevron_right</span>
              </button>
            </div>
          </div>
        </section>
      </div>
    </main>

    <!-- Modal: Editar Registro de Visita -->
    <div
      v-if="editModalOpen"
      class="fixed inset-0 z-50 flex items-center justify-center bg-black/60 backdrop-blur-sm p-4 overflow-y-auto"
      role="dialog"
      aria-modal="true"
      aria-labelledby="editVisitModalTitle"
      @click.self="closeEditModal"
    >
      <div class="relative w-full max-w-2xl bg-surface-container-lowest rounded-2xl shadow-2xl overflow-hidden border border-outline-variant/30 my-8">
        <div class="bg-primary px-6 py-4 flex items-center justify-between text-on-primary">
          <div class="flex items-center gap-2.5">
            <div class="w-9 h-9 rounded-lg bg-primary-container flex items-center justify-center text-on-primary">
              <span class="material-symbols-outlined text-[22px]">edit_note</span>
            </div>
            <div class="flex flex-col">
              <h3 id="editVisitModalTitle" class="font-headline-sm text-headline-sm text-on-primary font-bold">
                Editar Registro de Visita
              </h3>
              <span class="font-label-sm text-[11px] text-primary-fixed-dim">
                Actualiza los datos del visitante (se registra fecha y usuario de modificación)
              </span>
            </div>
          </div>
          <button
            aria-label="Cerrar modal"
            class="w-8 h-8 rounded-full hover:bg-on-primary/10 text-on-primary/80 hover:text-on-primary flex items-center justify-center transition-colors"
            type="button"
            @click="closeEditModal"
          >
            <span class="material-symbols-outlined text-[20px]">close</span>
          </button>
        </div>

        <form class="p-6 flex flex-col gap-5 max-h-[calc(100vh-12rem)] overflow-y-auto" @submit.prevent="handleSaveEdit">
          <div
            v-if="editError"
            class="px-3.5 py-2.5 rounded-lg bg-rose-50 border border-rose-200 text-rose-800 text-xs font-medium flex items-center gap-2"
            role="alert"
          >
            <span class="material-symbols-outlined text-[16px]">error</span>
            <span>{{ editError }}</span>
          </div>

          <!-- Row 1: Fecha (bloqueada) & Turno -->
          <div class="attendance-date-shift-grid">
            <div class="attendance-col-fecha flex flex-col gap-1.5">
              <label class="font-label-md text-label-md text-on-surface font-semibold flex items-center gap-1.5" for="modalEditFecha">
                <span class="material-symbols-outlined text-primary text-[16px]">event</span>
                Fecha y Hora Original:
              </label>
              <input
                id="modalEditFecha"
                :value="editForm.dateDisplay"
                disabled
                readonly
                class="w-full !h-10 !min-h-0 !px-3.5 !py-0 !rounded-lg bg-surface-container text-on-surface-variant font-body-sm !text-[13px] border border-outline-variant/30 cursor-not-allowed opacity-80"
                type="text"
              />
            </div>
            <div class="attendance-col-turno flex flex-col gap-1.5">
              <label class="font-label-md text-label-md text-on-surface font-semibold flex items-center gap-1.5" for="modalEditTurno">
                <span class="material-symbols-outlined text-primary text-[16px]">schedule</span>
                Turno:
              </label>
              <div class="relative">
                <select
                  id="modalEditTurno"
                  v-model="editForm.shift"
                  class="w-full !h-10 !min-h-0 !pl-3.5 !pr-9 !py-0 !rounded-lg bg-surface-container-low text-on-surface font-body-sm !text-[13px] focus:outline-none focus:ring-2 focus:ring-primary appearance-none cursor-pointer border border-outline-variant/30"
                >
                  <option value="Matutino">Matutino</option>
                  <option value="Vespertino">Vespertino</option>
                </select>
                <span class="material-symbols-outlined absolute right-3 top-2.5 text-on-surface-variant text-[18px] pointer-events-none">
                  expand_more
                </span>
              </div>
            </div>
          </div>

          <!-- Row 2: Nombre -->
          <div class="flex flex-col gap-1.5">
            <label class="font-label-md text-label-md text-on-surface font-semibold flex items-center gap-1.5" for="modalEditNombre">
              <span class="material-symbols-outlined text-primary text-[16px]">person</span>
              Nombre del Visitante:
            </label>
            <input
              id="modalEditNombre"
              v-model="editForm.visitorName"
              maxlength="150"
              required
              class="w-full !h-10 !min-h-0 !px-3.5 !py-0 !rounded-lg bg-surface-container-low text-on-surface font-body-sm !text-[13px] focus:outline-none focus:ring-2 focus:ring-primary border border-outline-variant/30"
              type="text"
            />
          </div>

          <!-- Row 3: Carrera & Género -->
          <div class="attendance-date-shift-grid">
            <div class="attendance-col-fecha flex flex-col gap-1.5">
              <label class="font-label-md text-label-md text-on-surface font-semibold flex items-center gap-1.5" for="modalEditCarrera">
                <span class="material-symbols-outlined text-primary text-[16px]">school</span>
                Carrera:
              </label>
              <div class="relative">
                <select
                  id="modalEditCarrera"
                  v-model="editForm.majorId"
                  :disabled="isEditMajorDisabled"
                  class="w-full !h-10 !min-h-0 !pl-3.5 !pr-9 !py-0 !rounded-lg bg-surface-container-low text-on-surface font-body-sm !text-[13px] focus:outline-none focus:ring-2 focus:ring-primary appearance-none cursor-pointer border border-outline-variant/30 disabled:opacity-60 disabled:cursor-not-allowed disabled:bg-surface-container"
                >
                  <option v-if="isEditMajorDisabled" :value="null">No aplica</option>
                  <option v-for="majorOption in majors" :key="majorOption.id" :value="majorOption.id">
                    {{ majorOption.name }}
                  </option>
                </select>
                <span class="material-symbols-outlined absolute right-3 top-2.5 text-on-surface-variant text-[18px] pointer-events-none">
                  expand_more
                </span>
              </div>
            </div>
            <div class="attendance-col-turno flex flex-col gap-1.5">
              <span class="font-label-md text-label-md text-on-surface font-semibold flex items-center gap-1.5">
                <span class="material-symbols-outlined text-primary text-[16px]">wc</span>
                Género:
              </span>
              <div class="flex items-center gap-2">
                <button
                  v-for="genderOption in GENDER_OPTIONS"
                  :key="genderOption.name"
                  type="button"
                  :class="[
                    'flex-1 !h-10 px-3 rounded-lg font-label-md text-label-md font-medium transition-all flex items-center justify-center gap-1',
                    editForm.gender === genderOption.name
                      ? 'shadow-sm bg-primary text-on-primary font-semibold'
                      : 'shadow-sm bg-surface-container text-on-surface hover:bg-surface-container-high border border-outline-variant/30',
                  ]"
                  @click="editForm.gender = genderOption.name"
                >
                  <span>{{ genderOption.name === 'Femenino' ? '♀' : '♂' }}</span>
                  <span>{{ genderOption.name }}</span>
                </button>
              </div>
            </div>
          </div>

          <!-- Row 4: Tipo de Visitante -->
          <div class="flex flex-col gap-1.5">
            <span class="font-label-md text-label-md text-on-surface font-semibold flex items-center gap-1.5">
              <span class="material-symbols-outlined text-primary text-[16px]">assignment_ind</span>
              Tipo de Visitante:
            </span>
            <div class="flex flex-wrap gap-2 pt-0.5">
              <button
                v-for="roleOption in VISITOR_ROLE_OPTIONS"
                :key="roleOption.name"
                type="button"
                :class="[
                  'px-3 py-1.5 rounded-lg font-label-md text-label-md font-medium transition-all flex items-center gap-1.5',
                  editForm.visitorRole === roleOption.name
                    ? 'shadow-sm bg-primary text-on-primary'
                    : 'shadow-sm bg-surface-container text-on-surface hover:bg-surface-container-high border border-outline-variant/30',
                ]"
                @click="selectEditVisitorRole(roleOption.name)"
              >
                <span class="material-symbols-outlined text-[16px]">{{ roleOption.icon }}</span>
                <span>{{ roleOption.name }}</span>
              </button>
            </div>
          </div>

          <!-- Row 5: Servicio / Motivo -->
          <div class="flex flex-col gap-1.5">
            <span class="font-label-md text-label-md text-on-surface font-semibold flex items-center gap-1.5">
              <span class="material-symbols-outlined text-primary text-[16px]">category</span>
              Servicio / Motivo:
            </span>
            <div class="flex flex-wrap gap-2 pt-0.5">
              <button
                v-for="option in SERVICE_OPTIONS"
                :key="option.name"
                type="button"
                :class="[
                  'px-3.5 py-1.5 rounded-lg font-label-md text-label-md font-medium transition-all flex items-center gap-1.5',
                  editForm.service === option.name
                    ? 'shadow-sm bg-primary text-on-primary'
                    : 'shadow-sm bg-surface-container text-on-surface hover:bg-surface-container-high border border-outline-variant/30',
                ]"
                @click="editForm.service = option.name"
              >
                <span class="material-symbols-outlined text-[16px]">{{ option.icon }}</span>
                <span>{{ option.name }}</span>
              </button>
            </div>
          </div>

          <!-- Row 6: Nota -->
          <div class="flex flex-col gap-1.5">
            <label class="font-label-md text-label-md text-on-surface font-semibold flex items-center gap-1.5" for="modalEditNota">
              <span class="material-symbols-outlined text-primary text-[16px]">notes</span>
              Nota / Observaciones:
            </label>
            <input
              id="modalEditNota"
              v-model="editForm.note"
              class="w-full !h-10 !min-h-0 !px-3.5 !py-0 !rounded-lg bg-surface-container-low text-on-surface font-body-sm !text-[13px] focus:outline-none focus:ring-2 focus:ring-primary border border-outline-variant/30"
              placeholder="Ej. Consulta específica de material, préstamo de aula, etc."
              type="text"
            />
          </div>

          <div class="flex items-center justify-end gap-3 pt-3 border-t border-outline-variant/20">
            <button
              class="px-5 py-2.5 rounded-lg font-label-lg text-label-lg font-medium text-on-surface-variant hover:bg-surface-container transition-colors border border-outline-variant/40"
              type="button"
              :disabled="isSavingEdit"
              @click="closeEditModal"
            >
              Cancelar
            </button>
            <button
              class="px-6 py-2.5 rounded-lg font-label-lg text-label-lg font-semibold bg-primary text-on-primary hover:bg-primary-container shadow-md flex items-center gap-2 transition-all disabled:opacity-60"
              type="submit"
              :disabled="isSavingEdit"
            >
              <span class="material-symbols-outlined text-[18px]">save</span>
              <span>{{ isSavingEdit ? 'Guardando...' : 'Guardar Cambios' }}</span>
            </button>
          </div>
        </form>
      </div>
    </div>
  </div>
</template>

<style scoped>
/* Isolated grid to avoid collision with global.css .grid */
.attendance-date-shift-grid {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1rem;
}

@media (min-width: 768px) {
  .attendance-date-shift-grid {
    grid-template-columns: repeat(12, minmax(0, 1fr));
  }

  .attendance-col-fecha {
    grid-column: span 7 / span 7;
  }

  .attendance-col-turno {
    grid-column: span 5 / span 5;
  }
}
</style>
