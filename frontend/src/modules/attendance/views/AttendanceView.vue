<script setup lang="ts">
import axios from 'axios'
import { computed, onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import InstitutionalHeader from '../../../shared/components/InstitutionalHeader.vue'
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
  colorClass: string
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

interface PadronEntry {
  matricula: string
  correo: string
  nombre: string
  carrera: string
  majorId: number | null
  genero: GenderType
  rol: VisitorRoleType
}

const PADRON_TECNM: Record<string, PadronEntry> = {
  '21050842': {
    matricula: '21050842',
    correo: 'c.mendoza@monclova.tecnm.mx',
    nombre: 'Carlos Alberto Mendoza Rivas',
    carrera: 'Ing. Informática',
    majorId: 1,
    genero: 'Masculino',
    rol: 'Alumno',
  },
  'c.mendoza@monclova.tecnm.mx': {
    matricula: '21050842',
    correo: 'c.mendoza@monclova.tecnm.mx',
    nombre: 'Carlos Alberto Mendoza Rivas',
    carrera: 'Ing. Informática',
    majorId: 1,
    genero: 'Masculino',
    rol: 'Alumno',
  },
  'docente.rh@monclova.tecnm.mx': {
    matricula: 'DOC-0841',
    correo: 'docente.rh@monclova.tecnm.mx',
    nombre: 'Ing. Roberto Hernández D.',
    carrera: 'Informática / Docente Titular',
    majorId: null,
    genero: 'Masculino',
    rol: 'Docente',
  },
  'doc-0841': {
    matricula: 'DOC-0841',
    correo: 'docente.rh@monclova.tecnm.mx',
    nombre: 'Ing. Roberto Hernández D.',
    carrera: 'Informática / Docente Titular',
    majorId: null,
    genero: 'Masculino',
    rol: 'Docente',
  },
  '21570389': {
    matricula: '21570389',
    correo: 'ana.garza@monclova.tecnm.mx',
    nombre: 'Ana Sofía Garza V.',
    carrera: 'Ing. Informática',
    majorId: 1,
    genero: 'Femenino',
    rol: 'Alumno',
  },
  '22570014': {
    matricula: '22570014',
    correo: 'luis.ramos@monclova.tecnm.mx',
    nombre: 'Luis Fernando Ramos P.',
    carrera: 'Ing. en Gestión Empresarial',
    majorId: 2,
    genero: 'Masculino',
    rol: 'Alumno',
  },
}

const VISITOR_ROLE_OPTIONS: VisitorRoleOption[] = [
  { name: 'Alumno', icon: 'school', colorClass: 'text-[#1B396A]' },
  { name: 'Docente', icon: 'badge', colorClass: 'text-[#C5A059]' },
  { name: 'Administrativo', icon: 'corporate_fare', colorClass: 'text-slate-600' },
  { name: 'Otro', icon: 'person_outline', colorClass: 'text-slate-600' },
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
    badgeClass: 'bg-slate-100 text-slate-700',
    dotClass: 'bg-[#1B396A]',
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

const DEFAULT_MAJORS: MajorApiDto[] = [
  { id: 1, name: 'Ing. Informática' },
  { id: 2, name: 'Ing. en Gestión Empresarial' },
  { id: 3, name: 'Ing. Mecánica' },
  { id: 4, name: 'Ing. Mecatrónica' },
  { id: 5, name: 'Ing. en Energías Renovables' },
  { id: 6, name: 'Ing. Industrial' },
  { id: 7, name: 'Ing. Electrónica' },
]

/** De 7:00 AM a 2:59 PM es Matutino; a partir de 3:00 PM (15:00) es Vespertino. */
function calculateShiftByTime(date = new Date()): ShiftType {
  const hour = date.getHours()
  return hour >= 7 && hour < 15 ? 'Matutino' : 'Vespertino'
}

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

function formatLongSpanishDate(date = new Date()): string {
  const months = [
    'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
    'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
  ]
  return `${date.getDate()} de ${months[date.getMonth()]}, ${date.getFullYear()}`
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

const nowDate = new Date()
const todayIso = toLocalIsoDate(nowDate)

const visits = ref<VisitRecord[]>([])
const usingApiData = ref(false)
const isLoadingVisits = ref(false)
const isSubmitting = ref(false)
const deletingVisitId = ref<number | null>(null)
const apiError = ref('')

const majors = ref<MajorApiDto[]>([...DEFAULT_MAJORS])
const padronSearchInput = ref('')
const currentDateLabel = ref(formatLongSpanishDate(nowDate))
const autoShift = ref<ShiftType>(calculateShiftByTime(nowDate))

const form = reactive({
  dateIso: todayIso,
  visitorName: 'Carlos Alberto Mendoza Rivas',
  visitorRole: 'Alumno' as VisitorRoleType,
  gender: 'Masculino' as GenderType,
  majorId: 1 as number | null,
  majorLabel: 'Ing. Informática',
  service: 'Presencial' as ServiceType,
  note: '',
})

const isMajorDisabled = computed(() => form.visitorRole !== 'Alumno')

// Refresh autoShift periodically so it always matches real clock
let shiftTimer: ReturnType<typeof setInterval> | null = null

function refreshAutoClockAndShift() {
  const now = new Date()
  form.dateIso = toLocalIsoDate(now)
  currentDateLabel.value = formatLongSpanishDate(now)
  autoShift.value = calculateShiftByTime(now)
}

function applyPadronUser(user: PadronEntry) {
  form.visitorName = user.nombre
  form.majorLabel = user.carrera
  form.majorId = user.majorId
  form.gender = user.genero
  form.visitorRole = user.rol
  refreshAutoClockAndShift()
}

function consultarPadron() {
  const query = padronSearchInput.value.trim()
  if (!query) {
    showToast('Consulta de Padrón', 'Por favor ingrese una matrícula o correo institucional.')
    return
  }

  const clean = query.toLowerCase()
  const match =
    PADRON_TECNM[clean] ??
    Object.values(PADRON_TECNM).find(
      (entry) =>
        entry.matricula.toLowerCase() === clean ||
        entry.correo.toLowerCase() === clean ||
        entry.nombre.toLowerCase().includes(clean),
    )

  if (match) {
    applyPadronUser(match)
    showToast('Registro de Asistencia', `Usuario validado: ${match.nombre} (${match.rol})`)
    return
  }

  // Fallback for real visitors not in demo dictionary
  const existingVisit = visits.value.find((v) => v.nombre.toLowerCase().includes(clean))
  if (existingVisit) {
    applyPadronUser({
      matricula: query.toUpperCase(),
      correo: '',
      nombre: existingVisit.nombre,
      carrera: existingVisit.carrera,
      majorId: existingVisit.majorId,
      genero: existingVisit.genero,
      rol: existingVisit.tipo,
    })
    showToast('Registro de Asistencia', `Usuario validado: ${existingVisit.nombre} (${existingVisit.tipo})`)
    return
  }

  applyPadronUser({
    matricula: query.toUpperCase(),
    correo: '',
    nombre: query,
    carrera: 'Visitante Externo / Comunidad',
    majorId: null,
    genero: 'Masculino',
    rol: 'Otro',
  })
  showToast('Registro de Asistencia', `Registro preparado para: ${query}`)
}

function cargarDemoUser(key: string) {
  padronSearchInput.value = key
  consultarPadron()
}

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
  editForm.dateDisplay = formatDisplayDate(visit.dateIso)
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
    showToast('Registro actualizado', `Registro actualizado: ${mapped.nombre}`)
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

const filterFrom = ref(todayIso)
const filterTo = ref(todayIso)
const appliedFrom = ref(todayIso)
const appliedTo = ref(todayIso)
const activePreset = ref<FilterPreset>('hoy')

const pageSize = 6
const currentPage = ref(1)

const toastVisible = ref(false)
const toastTitle = ref('Registro de Asistencia')
const toastDetails = ref('')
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

function selectService(serviceName: ServiceType) {
  form.service = serviceName
}

function limpiarFormulario() {
  padronSearchInput.value = ''
  form.note = ''
  selectService('Presencial')
  refreshAutoClockAndShift()
  showToast('Registro de Asistencia', 'Formulario restablecido.')
}

async function loadMajorsFromApi() {
  try {
    const data = await fetchAttendanceMajors()
    if (data.length > 0) {
      majors.value = data
    }
  } catch {
    // Mantiene catálogo local DEFAULT_MAJORS
  }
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

  refreshAutoClockAndShift()
  const cleanVisitorName = form.visitorName.trim()
  if (!cleanVisitorName) return

  const now = new Date()
  const currentTodayIso = toLocalIsoDate(now)
  const entryDate = buildEntryTimestamp(currentTodayIso, now)
  const serviceId = SERVICE_ID_BY_NAME[form.service]
  const shiftForVisit = calculateShiftByTime(now)

  isSubmitting.value = true
  apiError.value = ''

  try {
    const created = await createAttendanceVisit({
      visitorName: cleanVisitorName,
      visitorType: form.visitorRole,
      gender: form.gender,
      majorId: isMajorDisabled.value ? null : form.majorId,
      serviceId,
      entryDate,
      shift: shiftForVisit,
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
    showToast('Registro de Asistencia', `Visita registrada: ${mapped.nombre} (${mapped.servicio})`)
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
    showToast('Registro de Asistencia', 'Registro eliminado de la bitácora activa.')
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
  showToast('Registro de Asistencia', `Filtro aplicado del ${appliedFrom.value} al ${appliedTo.value}`)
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
  showToast('Registro de Asistencia', `Filtro aplicado del ${appliedFrom.value} al ${appliedTo.value}`)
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
const matutinoCount = computed(() => filteredVisits.value.filter((visit) => visit.shift === 'Matutino').length)
const vespertinoCount = computed(() => filteredVisits.value.filter((visit) => visit.shift === 'Vespertino').length)

const totalPages = computed(() => Math.max(1, Math.ceil(filteredVisits.value.length / pageSize)))

const paginatedVisits = computed(() => {
  const start = (currentPage.value - 1) * pageSize
  return filteredVisits.value.slice(start, start + pageSize)
})

const rangeStart = computed(() => (filteredVisits.value.length === 0 ? 0 : (currentPage.value - 1) * pageSize + 1))
const rangeEnd = computed(() => Math.min(currentPage.value * pageSize, filteredVisits.value.length))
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
  const csvContent = '\uFEFF' + [headers, ...rows].map((row) => row.map((cell) => escapeCsv(String(cell))).join(',')).join('\n')

  const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.setAttribute('download', `registro_asistencias_${appliedFrom.value}_a_${appliedTo.value}.csv`)
  document.body.appendChild(link)
  link.click()
  document.body.removeChild(link)
  URL.revokeObjectURL(url)

  showToast('Registro de Asistencia', `Generando reporte TecNM en formato CSV (${filteredVisits.value.length} visitas)...`)
}

function handleEscapeKey(event: KeyboardEvent) {
  if (event.key === 'Escape' && editModalOpen.value) {
    closeEditModal()
  }
}

onMounted(() => {
  refreshAutoClockAndShift()
  shiftTimer = setInterval(refreshAutoClockAndShift, 30000)
  void loadMajorsFromApi()
  void loadVisitsFromApi()
  window.addEventListener('keydown', handleEscapeKey)
})

onBeforeUnmount(() => {
  if (toastTimer !== null) clearTimeout(toastTimer)
  if (shiftTimer !== null) clearInterval(shiftTimer)
  visitsFetchController?.abort()
  window.removeEventListener('keydown', handleEscapeKey)
})
</script>

<template>
  <div class="attendance-page flex flex-col min-h-screen bg-[#F4F6F9]">
    <InstitutionalHeader />

    <main class="w-full flex-1 px-4 sm:px-8 py-6 flex flex-col gap-6">
      <!-- Dynamic Notification Toast -->
      <div
        :class="[
          'fixed top-6 right-4 sm:right-8 z-50 transition-all duration-300 ease-out flex items-center gap-3 bg-[#1B396A] text-white px-5 py-3.5 rounded-xl shadow-2xl border-l-4 border-[#C5A059] max-w-md',
          toastVisible
            ? 'translate-y-0 opacity-100 pointer-events-auto'
            : '-translate-y-28 opacity-0 pointer-events-none',
        ]"
        role="status"
        aria-live="polite"
      >
        <span class="material-symbols-outlined text-[#D4B06A] text-[24px] shrink-0">verified</span>
        <div class="flex flex-col min-w-0">
          <span class="font-headline-sm text-sm font-semibold text-white">{{ toastTitle }}</span>
          <span class="text-xs text-slate-200">{{ toastDetails }}</span>
        </div>
      </div>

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
          class="px-2.5 py-1 rounded-lg bg-rose-100 hover:bg-rose-200 font-semibold transition-colors cursor-pointer"
          @click="loadVisitsFromApi"
        >
          Reintentar
        </button>
      </div>

      <!-- Sección 1: Formulario 'Nueva Visita' -->
      <section class="bg-white rounded-2xl shadow-sm border border-slate-200/80 overflow-hidden transition-colors">
        <div class="bg-[#1B396A] px-6 py-3.5 flex items-center justify-between text-white border-b border-[#0F2548]">
          <div class="flex items-center gap-2.5">
            <span class="material-symbols-outlined text-[#D4B06A] text-[22px]">how_to_reg</span>
            <h2 class="font-headline-sm !text-base font-bold tracking-wide text-white">Nueva Visita</h2>
          </div>
        </div>

        <form class="p-6 flex flex-col gap-6" @submit.prevent="handleRegisterVisit">
          <!-- Barra de Búsqueda de Usuario -->
          <div class="p-4 bg-slate-50 rounded-xl border border-slate-200 flex flex-col gap-2.5">
            <div class="flex items-center justify-between gap-2 flex-wrap">
              <label class="text-sm font-semibold text-slate-800 flex items-center gap-1.5" for="padronSearchInput">
                <span class="material-symbols-outlined text-[#1B396A] text-[18px]">badge</span>
                <span>Buscar Usuario</span>
              </label>
              <span class="text-xs text-slate-400">Presiona Enter o clic en Consultar</span>
            </div>

            <div class="flex flex-col sm:flex-row items-stretch gap-2.5">
              <div class="relative flex-1">
                <span class="material-symbols-outlined absolute left-3.5 top-3 text-slate-400 text-[20px] pointer-events-none">
                  search
                </span>
                <input
                  id="padronSearchInput"
                  v-model="padronSearchInput"
                  autocomplete="off"
                  class="w-full !h-11 !min-h-0 !pl-10 !pr-4 !py-0 !rounded-xl bg-white text-slate-800 text-sm border border-slate-300 focus:outline-none focus:ring-2 focus:ring-[#1B396A] focus:border-transparent transition-all"
                  placeholder="Ingresa matrícula escolar o correo institucional (ej. 21050389 o docente.rh@monclova.tecnm.mx)..."
                  type="text"
                  @keydown.enter.prevent="consultarPadron"
                />
              </div>
              <button
                type="button"
                class="h-11 px-5 rounded-xl bg-[#1B396A] hover:bg-[#0F2548] text-white font-semibold text-sm flex items-center justify-center gap-2 shadow-sm transition-all active:scale-[0.98] shrink-0 cursor-pointer"
                @click="consultarPadron"
              >
                <span class="material-symbols-outlined text-[19px]">person_search</span>
                <span>Consultar</span>
              </button>
            </div>

            <div class="flex items-center gap-2 flex-wrap pt-1 text-xs">
              <button
                type="button"
                class="px-2.5 py-1 rounded-lg bg-white hover:bg-[#C5A059]/15 border border-slate-200 text-[#1B396A] font-medium transition-colors cursor-pointer"
                @click="cargarDemoUser('21570389')"
              >
                21570389 (Alumna)
              </button>
            </div>
          </div>

          <!-- DATOS BLOQUEADOS / READONLY -->
          <div class="att-grid-12">
            <!-- 1. Fecha Actual -->
            <div class="att-col-4 flex flex-col gap-1.5">
              <label class="text-xs font-semibold text-slate-700 flex items-center justify-between" for="fechaInput">
                <span class="flex items-center gap-1.5">
                  <span class="material-symbols-outlined text-[#1B396A] text-[16px]">event</span>
                  <span>Fecha Actual</span>
                </span>
                <span class="text-[10px] text-slate-400 font-normal flex items-center gap-0.5">
                  <span class="material-symbols-outlined text-[13px]">lock</span> Bloqueado
                </span>
              </label>
              <div class="relative">
                <input
                  id="fechaInput"
                  :value="currentDateLabel"
                  class="w-full !h-11 !min-h-0 !px-3.5 !pr-10 !py-0 !rounded-xl bg-slate-100 text-slate-700 text-sm font-medium border border-slate-200 cursor-not-allowed select-none"
                  readonly
                  type="text"
                />
                <span class="material-symbols-outlined absolute right-3 top-3 text-slate-400 text-[18px] pointer-events-none">
                  calendar_month
                </span>
              </div>
            </div>

            <!-- 2. Turno Asignado (Automático 7am-3pm Matutino / 3pm-10pm Vespertino, Bloqueado) -->
            <div class="att-col-4 flex flex-col gap-1.5">
              <label class="text-xs font-semibold text-slate-700 flex items-center justify-between" for="turnoInput">
                <span class="flex items-center gap-1.5">
                  <span class="material-symbols-outlined text-[#1B396A] text-[16px]">schedule</span>
                  <span>Turno Asignado</span>
                </span>
                <span class="text-[10px] text-slate-400 font-normal flex items-center gap-0.5">
                  <span class="material-symbols-outlined text-[13px]">lock</span> Bloqueado
                </span>
              </label>
              <div class="relative">
                <input
                  id="turnoInput"
                  :value="autoShift"
                  class="w-full !h-11 !min-h-0 !px-3.5 !pr-10 !py-0 !rounded-xl bg-slate-100 text-slate-700 text-sm font-medium border border-slate-200 cursor-not-allowed select-none"
                  readonly
                  disabled
                  type="text"
                  title="Calculado automáticamente: 7:00 AM - 2:59 PM Matutino, 3:00 PM - 10:00 PM Vespertino"
                />
                <span class="material-symbols-outlined absolute right-3 top-3 text-slate-400 text-[18px] pointer-events-none">
                  timer
                </span>
              </div>
            </div>

            <!-- 3. Género Registrado -->
            <div class="att-col-4 flex flex-col gap-1.5">
              <span class="text-xs font-semibold text-slate-700 flex items-center justify-between">
                <span class="flex items-center gap-1.5">
                  <span class="material-symbols-outlined text-[#1B396A] text-[16px]">wc</span>
                  <span>Género Registrado</span>
                </span>
                <span class="text-[10px] text-slate-400 font-normal flex items-center gap-0.5">
                  <span class="material-symbols-outlined text-[13px]">lock</span> Bloqueado
                </span>
              </span>
              <div class="flex items-center gap-2 h-11">
                <div class="flex items-center justify-center gap-1.5 flex-1 h-full rounded-xl bg-slate-100 border border-slate-200 text-xs font-semibold cursor-not-allowed select-none">
                  <span :class="['text-sm font-bold', form.gender === 'Femenino' ? 'text-rose-500' : 'text-[#1B396A]']">
                    {{ form.gender === 'Femenino' ? '♀' : '♂' }}
                  </span>
                  <span :class="['font-semibold', form.gender === 'Femenino' ? 'text-rose-600' : 'text-[#1B396A]']">
                    {{ form.gender }}
                  </span>
                </div>
              </div>
            </div>

            <!-- 4. Nombre del Visitante -->
            <div class="att-col-6 flex flex-col gap-1.5">
              <label class="text-xs font-semibold text-slate-700 flex items-center justify-between" for="nombreVisitanteInput">
                <span class="flex items-center gap-1.5">
                  <span class="material-symbols-outlined text-[#1B396A] text-[16px]">person</span>
                  <span>Nombre del Visitante</span>
                </span>
                <span class="text-[10px] text-slate-400 font-normal flex items-center gap-0.5">
                  <span class="material-symbols-outlined text-[13px]">lock</span> Bloqueado
                </span>
              </label>
              <div class="relative">
                <div class="absolute inset-y-0 left-0 pl-3.5 flex items-center pointer-events-none">
                  <span class="material-symbols-outlined text-slate-400 text-[18px]">verified_user</span>
                </div>
                <input
                  id="nombreVisitanteInput"
                  :value="form.visitorName"
                  class="w-full !h-11 !min-h-0 !pl-10 !pr-4 !py-0 !rounded-xl bg-slate-100 text-slate-800 text-sm font-semibold border border-slate-200 cursor-not-allowed select-none"
                  readonly
                  required
                  type="text"
                />
              </div>
            </div>

            <!-- 5. Carrera / Adscripción -->
            <div class="att-col-3 flex flex-col gap-1.5">
              <label class="text-xs font-semibold text-slate-700 flex items-center justify-between" for="carreraInput">
                <span class="flex items-center gap-1.5">
                  <span class="material-symbols-outlined text-[#1B396A] text-[16px]">school</span>
                  <span>Carrera / Adscripción</span>
                </span>
                <span class="text-[10px] text-slate-400 font-normal flex items-center gap-0.5">
                  <span class="material-symbols-outlined text-[13px]">lock</span> Bloqueado
                </span>
              </label>
              <input
                id="carreraInput"
                :value="form.majorLabel"
                class="w-full !h-11 !min-h-0 !px-3.5 !py-0 !rounded-xl bg-slate-100 text-slate-700 text-sm font-medium border border-slate-200 cursor-not-allowed select-none"
                readonly
                type="text"
              />
            </div>

            <!-- 6. Tipo de Visitante -->
            <div class="att-col-3 flex flex-col gap-1.5">
              <span class="text-xs font-semibold text-slate-700 flex items-center justify-between">
                <span class="flex items-center gap-1.5">
                  <span class="material-symbols-outlined text-[#1B396A] text-[16px]">assignment_ind</span>
                  <span>Tipo de Visitante</span>
                </span>
                <span class="text-[10px] text-slate-400 font-normal flex items-center gap-0.5">
                  <span class="material-symbols-outlined text-[13px]">lock</span> Bloqueado
                </span>
              </span>
              <div class="flex items-center justify-center gap-2 h-11 px-3.5 rounded-xl bg-slate-100 border border-slate-200 text-xs font-semibold cursor-not-allowed select-none">
                <span :class="['material-symbols-outlined text-[18px]', VISITOR_ROLE_META[form.visitorRole].colorClass]">
                  {{ VISITOR_ROLE_META[form.visitorRole].icon }}
                </span>
                <span :class="['font-bold', VISITOR_ROLE_META[form.visitorRole].colorClass]">
                  {{ form.visitorRole }}
                </span>
              </div>
            </div>
          </div>

          <!-- Campos de Selección Manual -->
          <div class="border-t border-slate-200 pt-5 flex flex-col gap-5">
            <div class="flex flex-col gap-2">
              <span class="text-xs font-bold text-slate-800 flex items-center gap-1.5">
                <span class="material-symbols-outlined text-[#1B396A] text-[18px]">category</span>
                <span>Servicio / Motivo</span>
              </span>
              <div class="flex flex-wrap gap-2.5 pt-0.5">
                <button
                  v-for="srv in SERVICE_OPTIONS"
                  :key="srv.id"
                  type="button"
                  :class="[
                    'px-4 py-2.5 rounded-xl text-xs transition-all flex items-center gap-2 cursor-pointer',
                    form.service === srv.name
                      ? 'font-semibold shadow-sm bg-[#1B396A] text-white ring-2 ring-[#C5A059]'
                      : 'font-medium bg-slate-100 text-slate-700 hover:bg-slate-200 border border-slate-200',
                  ]"
                  @click="selectService(srv.name)"
                >
                  <span class="material-symbols-outlined text-[18px]">{{ srv.icon }}</span>
                  <span>{{ srv.name }}</span>
                </button>
              </div>
            </div>

            <div class="flex flex-col gap-1.5">
              <label class="text-xs font-bold text-slate-800 flex items-center gap-1.5" for="notaObservacionInput">
                <span class="material-symbols-outlined text-[#1B396A] text-[18px]">notes</span>
                <span>Nota / Observaciones</span>
              </label>
              <input
                id="notaObservacionInput"
                v-model="form.note"
                autocomplete="off"
                class="w-full !h-11 !min-h-0 !px-4 !py-0 !rounded-xl bg-white text-slate-800 text-sm border border-slate-300 focus:outline-none focus:ring-2 focus:ring-[#1B396A] shadow-sm transition-all"
                placeholder="Ej. Préstamo de equipo, consulta específica de tesis, solicitud de cubículo..."
                type="text"
              />
            </div>

            <div class="flex items-center gap-3 pt-2">
              <button
                type="submit"
                :disabled="isSubmitting"
                class="flex-1 h-12 rounded-xl bg-[#1B396A] hover:bg-[#0F2548] text-white font-headline-sm text-sm font-bold shadow-md flex items-center justify-center gap-2 transition-all active:scale-[0.99] cursor-pointer disabled:opacity-60"
              >
                <span class="material-symbols-outlined text-[20px] text-[#D4B06A]">how_to_reg</span>
                <span>{{ isSubmitting ? 'Registrando...' : 'Registrar Visita' }}</span>
              </button>
              <button
                type="button"
                class="px-5 h-12 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 font-medium text-xs border border-slate-200 transition-colors flex items-center gap-1.5 cursor-pointer"
                @click="limpiarFormulario"
              >
                <span class="material-symbols-outlined text-[18px]">restart_alt</span>
                <span>Limpiar campos</span>
              </button>
            </div>
          </div>
        </form>
      </section>

      <!-- Sección 2: Historial de Visitas Registradas -->
      <section class="bg-white rounded-2xl shadow-sm border border-slate-200/80 overflow-hidden flex flex-col gap-5 p-6 transition-colors">
        <div class="flex flex-col lg:flex-row lg:items-center justify-between gap-4">
          <div>
            <div class="flex items-center gap-2.5">
              <span class="material-symbols-outlined text-[#1B396A] text-[24px]">history</span>
              <h3 class="font-headline-sm !text-xl font-bold text-slate-900">Historial de Visitas Registradas</h3>
            </div>
            <p class="text-xs text-slate-500 mt-0.5">
              Auditoría en tiempo real para acreditaciones y reportes del Tecnológico de Monclova.
            </p>
          </div>

          <div class="flex items-center gap-2.5 flex-wrap">
            <div class="bg-slate-50 px-3.5 py-2 rounded-xl flex items-center gap-2 border border-slate-200">
              <span class="text-[11px] text-slate-500 uppercase font-bold">Total periodo</span>
              <span class="text-base font-bold text-[#1B396A]">{{ totalCount }}</span>
            </div>
            <div class="bg-slate-50 px-3.5 py-2 rounded-xl flex items-center gap-2 border border-slate-200">
              <span class="w-2.5 h-2.5 rounded-full bg-amber-500"></span>
              <span class="text-[11px] text-slate-500 uppercase font-bold">Matutino</span>
              <span class="text-base font-bold text-slate-800">{{ matutinoCount }}</span>
            </div>
            <div class="bg-slate-50 px-3.5 py-2 rounded-xl flex items-center gap-2 border border-slate-200">
              <span class="w-2.5 h-2.5 rounded-full bg-indigo-500"></span>
              <span class="text-[11px] text-slate-500 uppercase font-bold">Vespertino</span>
              <span class="text-base font-bold text-slate-800">{{ vespertinoCount }}</span>
            </div>
          </div>
        </div>

        <!-- Barra de Filtros de Periodo -->
        <div class="bg-slate-50 p-4 rounded-xl flex flex-col lg:flex-row lg:items-center justify-between gap-4 border border-slate-200">
          <div class="flex flex-wrap items-center gap-3">
            <div class="flex items-center gap-2 flex-wrap">
              <span class="text-xs text-[#1B396A] font-bold flex items-center gap-1 shrink-0">
                <span class="material-symbols-outlined text-[17px]">date_range</span>
                <span>Periodo de consulta</span>
              </span>
              <div class="flex items-center gap-1.5">
                <input
                  v-model="filterFrom"
                  class="h-9 px-3 rounded-lg bg-white text-slate-800 text-xs border border-slate-300 focus:outline-none focus:ring-1 focus:ring-[#1B396A]"
                  type="date"
                  @change="onManualDateInput"
                />
                <span class="text-xs text-slate-500">al</span>
                <input
                  v-model="filterTo"
                  class="h-9 px-3 rounded-lg bg-white text-slate-800 text-xs border border-slate-300 focus:outline-none focus:ring-1 focus:ring-[#1B396A]"
                  type="date"
                  @change="onManualDateInput"
                />
              </div>
              <button
                type="button"
                class="h-9 px-3.5 rounded-lg bg-[#1B396A] hover:bg-[#0F2548] text-white text-xs font-semibold transition-colors flex items-center gap-1 shadow-sm shrink-0 cursor-pointer"
                @click="applyDateFilter"
              >
                <span class="material-symbols-outlined text-[16px]">filter_alt</span>
                <span>Filtrar</span>
              </button>
            </div>

            <div class="flex items-center gap-1 bg-white p-1 rounded-lg border border-slate-200">
              <button
                v-for="p in [
                  { id: 'hoy', label: 'Hoy' },
                  { id: 'semana', label: 'Semana' },
                  { id: 'mes', label: 'Mes' },
                ]"
                :key="p.id"
                type="button"
                :class="[
                  'px-2.5 py-1 rounded text-xs font-semibold cursor-pointer transition-colors',
                  activePreset === p.id ? 'bg-[#1B396A] text-white' : 'text-slate-600 hover:bg-slate-100',
                ]"
                @click="setFilterPreset(p.id as 'hoy' | 'semana' | 'mes')"
              >
                {{ p.label }}
              </button>
            </div>
          </div>

          <div class="flex items-center shrink-0 self-end lg:self-center">
            <button
              type="button"
              class="h-9 px-3.5 rounded-lg bg-white hover:bg-slate-100 text-slate-700 text-xs font-semibold border border-slate-200 transition-colors flex items-center gap-1.5 shadow-sm cursor-pointer"
              @click="exportToCSV"
            >
              <span class="material-symbols-outlined text-emerald-600 text-[18px]">download</span>
              <span>Exportar CSV</span>
            </button>
          </div>
        </div>

        <!-- Attendance Live Table -->
        <div class="overflow-x-auto rounded-xl border border-slate-200">
          <table class="w-full text-left border-collapse">
            <thead>
              <tr class="bg-slate-100/80 text-slate-600 text-xs uppercase font-bold tracking-wider border-b border-slate-200">
                <th class="py-3 px-4">Fecha</th>
                <th class="py-3 px-4">Hora</th>
                <th class="py-3 px-4">Nombre</th>
                <th class="py-3 px-4">Carrera</th>
                <th class="py-3 px-4">Género</th>
                <th class="py-3 px-4">Servicio</th>
                <th class="py-3 px-4 text-center">Editar</th>
                <th class="py-3 px-4 text-center">Acción</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-slate-200 text-xs text-slate-700">
              <tr v-if="isLoadingVisits">
                <td class="py-8 px-4 text-center text-slate-500 text-xs" colspan="8">
                  Cargando registros de asistencia...
                </td>
              </tr>
              <tr v-else-if="paginatedVisits.length === 0">
                <td class="py-8 px-4 text-center text-slate-500 text-xs" colspan="8">
                  No se encontraron visitas registradas en el periodo seleccionado.
                </td>
              </tr>
              <tr
                v-for="visit in paginatedVisits"
                v-else
                :key="visit.id"
                :class="[
                  'hover:bg-slate-50 transition-colors',
                  visit.isNew ? 'bg-blue-50/40' : '',
                ]"
              >
                <td class="py-3 px-4 font-mono text-slate-500 whitespace-nowrap">
                  {{ formatDisplayDate(visit.dateIso) }}
                </td>
                <td class="py-3 px-4 font-semibold text-[#1B396A] whitespace-nowrap">
                  {{ visit.timeLabel }}
                </td>
                <td class="py-3 px-4">
                  <div class="flex flex-col">
                    <span class="font-semibold text-slate-900">{{ visit.nombre }}</span>
                    <span :class="['inline-flex items-center gap-1 text-[11px] font-medium mt-0.5', VISITOR_ROLE_META[visit.tipo].colorClass]">
                      <span class="material-symbols-outlined text-[13px]">{{ VISITOR_ROLE_META[visit.tipo].icon }}</span>
                      <span>{{ visit.tipo }}</span>
                    </span>
                  </div>
                </td>
                <td class="py-3 px-4">
                  <span class="inline-block bg-slate-100 px-2 py-0.5 rounded text-[11px] font-medium border border-slate-200">
                    {{ visit.carrera }}
                  </span>
                </td>
                <td class="py-3 px-4 whitespace-nowrap">
                  <span
                    :class="[
                      'inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-medium border',
                      visit.genero === 'Femenino'
                        ? 'bg-rose-50 text-rose-700 border-rose-200'
                        : 'bg-blue-50 text-blue-700 border-blue-200',
                    ]"
                  >
                    <span class="text-[12px] font-bold">{{ visit.genero === 'Femenino' ? '♀' : '♂' }}</span>
                    <span>{{ visit.genero }}</span>
                  </span>
                </td>
                <td class="py-3 px-4">
                  <span :class="['inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-[11px] font-semibold', SERVICE_META[visit.servicio].badgeClass]">
                    <span :class="['w-1.5 h-1.5 rounded-full', SERVICE_META[visit.servicio].dotClass]"></span>
                    <span>{{ visit.servicio }}</span>
                  </span>
                </td>
                <td class="py-3 px-4 text-center">
                  <button
                    type="button"
                    class="w-8 h-8 rounded-lg bg-slate-100 hover:bg-[#1B396A] hover:text-white text-[#1B396A] inline-flex items-center justify-center transition-all shadow-sm border border-slate-200 cursor-pointer"
                    title="Editar registro de visita"
                    @click="openEditModal(visit)"
                  >
                    <span class="material-symbols-outlined text-[17px]">edit</span>
                  </button>
                </td>
                <td class="py-3 px-4 text-center">
                  <button
                    type="button"
                    class="w-8 h-8 rounded-lg hover:bg-rose-100 text-slate-400 hover:text-rose-600 inline-flex items-center justify-center transition-colors cursor-pointer disabled:opacity-40"
                    title="Anular o cancelar registro"
                    :disabled="deletingVisitId === visit.id"
                    @click="handleDeleteVisit(visit)"
                  >
                    <span class="material-symbols-outlined text-[17px]">cancel</span>
                  </button>
                </td>
              </tr>
            </tbody>
          </table>
        </div>

        <!-- Paginación -->
        <div class="flex flex-col sm:flex-row items-center justify-between gap-4 pt-1">
          <div class="text-xs text-slate-500">
            Mostrando <span class="font-semibold text-slate-700">{{ rangeStart }} - {{ rangeEnd }}</span> de
            <span class="font-semibold text-slate-700">{{ totalCount }}</span> visitas registradas
          </div>
          <div class="flex items-center gap-1 bg-slate-100 p-1 rounded-xl border border-slate-200">
            <button
              type="button"
              class="w-7 h-7 rounded-lg flex items-center justify-center text-slate-500 hover:bg-white transition-colors disabled:opacity-40 cursor-pointer"
              title="Página anterior"
              :disabled="currentPage <= 1"
              @click="currentPage = Math.max(1, currentPage - 1)"
            >
              <span class="material-symbols-outlined text-[16px]">chevron_left</span>
            </button>
            <button
              v-for="p in pageNumbers"
              :key="p"
              type="button"
              :class="[
                'w-7 h-7 rounded-lg flex items-center justify-center text-xs transition-colors cursor-pointer',
                currentPage === p ? 'font-bold bg-[#1B396A] text-white shadow-sm' : 'font-medium text-slate-600 hover:bg-white',
              ]"
              @click="currentPage = p"
            >
              {{ p }}
            </button>
            <button
              type="button"
              class="w-7 h-7 rounded-lg flex items-center justify-center text-slate-500 hover:bg-white transition-colors disabled:opacity-40 cursor-pointer"
              title="Página siguiente"
              :disabled="currentPage >= totalPages"
              @click="currentPage = Math.min(totalPages, currentPage + 1)"
            >
              <span class="material-symbols-outlined text-[16px]">chevron_right</span>
            </button>
          </div>
        </div>
      </section>
    </main>

    <!-- Modal: Editar Registro de Visita -->
    <div
      v-if="editModalOpen"
      class="fixed inset-0 z-50 flex items-center justify-center bg-black/60 backdrop-blur-sm p-4 overflow-y-auto"
      role="dialog"
      aria-modal="true"
      @click.self="closeEditModal"
    >
      <div class="relative w-full max-w-2xl bg-white rounded-2xl shadow-2xl overflow-hidden border border-slate-200 my-8">
        <div class="bg-[#1B396A] px-6 py-4 flex items-center justify-between text-white border-b border-[#0F2548]">
          <div class="flex items-center gap-2.5">
            <div class="w-9 h-9 rounded-xl bg-white/10 flex items-center justify-center text-[#D4B06A]">
              <span class="material-symbols-outlined text-[20px]">edit_note</span>
            </div>
            <div class="flex flex-col">
              <h3 class="font-headline-sm !text-base font-bold text-white">Editar Registro de Visita</h3>
              <span class="text-xs text-slate-300">Actualice o corrija la información en la bitácora</span>
            </div>
          </div>
          <button
            type="button"
            aria-label="Cerrar modal"
            class="w-8 h-8 rounded-full hover:bg-white/10 text-white/80 hover:text-white flex items-center justify-center transition-colors cursor-pointer"
            @click="closeEditModal"
          >
            <span class="material-symbols-outlined text-[20px]">close</span>
          </button>
        </div>

        <form class="p-6 flex flex-col gap-4 max-h-[calc(100vh-12rem)] overflow-y-auto" @submit.prevent="handleSaveEdit">
          <div class="att-grid-12">
            <div class="att-col-7 flex flex-col gap-1.5">
              <label class="text-xs font-semibold text-slate-700 flex items-center gap-1.5" for="modalEditFecha">
                <span class="material-symbols-outlined text-[#1B396A] text-[16px]">event</span>
                <span>Fecha</span>
              </label>
              <input
                id="modalEditFecha"
                :value="editForm.dateDisplay"
                class="w-full !h-10 !min-h-0 !px-3.5 !py-0 !rounded-xl bg-slate-100 text-slate-600 text-xs border border-slate-200 cursor-not-allowed"
                readonly
                type="text"
              />
            </div>
            <div class="att-col-5 flex flex-col gap-1.5">
              <label class="text-xs font-semibold text-slate-700 flex items-center gap-1.5" for="modalEditTurno">
                <span class="material-symbols-outlined text-[#1B396A] text-[16px]">schedule</span>
                <span>Turno</span>
              </label>
              <select
                id="modalEditTurno"
                v-model="editForm.shift"
                class="w-full !h-10 !min-h-0 !px-3.5 !py-0 !rounded-xl bg-slate-50 text-slate-800 text-xs border border-slate-300 focus:outline-none focus:ring-2 focus:ring-[#1B396A]"
              >
                <option value="Matutino">Matutino</option>
                <option value="Vespertino">Vespertino</option>
              </select>
            </div>
          </div>

          <div class="flex flex-col gap-1.5">
            <label class="text-xs font-semibold text-slate-700 flex items-center gap-1.5" for="modalEditNombre">
              <span class="material-symbols-outlined text-[#1B396A] text-[16px]">person</span>
              <span>Nombre del Visitante</span>
            </label>
            <input
              id="modalEditNombre"
              v-model="editForm.visitorName"
              class="w-full !h-10 !min-h-0 !px-3.5 !py-0 !rounded-xl bg-slate-50 text-slate-800 text-xs border border-slate-300 focus:outline-none focus:ring-2 focus:ring-[#1B396A]"
              required
              type="text"
            />
          </div>

          <div class="att-grid-12">
            <div class="att-col-7 flex flex-col gap-1.5">
              <label class="text-xs font-semibold text-slate-700 flex items-center gap-1.5" for="modalEditCarrera">
                <span class="material-symbols-outlined text-[#1B396A] text-[16px]">school</span>
                <span>Carrera / Adscripción</span>
              </label>
              <select
                id="modalEditCarrera"
                v-model="editForm.majorId"
                :disabled="isEditMajorDisabled"
                class="w-full !h-10 !min-h-0 !px-3.5 !py-0 !rounded-xl bg-slate-50 text-slate-800 text-xs border border-slate-300 focus:outline-none focus:ring-2 focus:ring-[#1B396A] disabled:opacity-60"
              >
                <option :value="null">No aplica (Docente / Administrativo)</option>
                <option v-for="m in majors" :key="m.id" :value="m.id">{{ m.name }}</option>
              </select>
            </div>

            <div class="att-col-5 flex flex-col gap-1.5">
              <span class="text-xs font-semibold text-slate-700 flex items-center gap-1.5">
                <span class="material-symbols-outlined text-[#1B396A] text-[16px]">wc</span>
                <span>Género</span>
              </span>
              <div class="flex items-center gap-2 h-10">
                <button
                  type="button"
                  :class="[
                    'px-3 py-1.5 rounded-xl text-xs transition-all flex items-center gap-1 flex-1 justify-center cursor-pointer',
                    editForm.gender === 'Masculino'
                      ? 'font-semibold bg-[#1B396A] text-white'
                      : 'font-medium bg-slate-100 text-slate-700 border border-slate-200',
                  ]"
                  @click="editForm.gender = 'Masculino'"
                >
                  <span>♂</span><span>Masculino</span>
                </button>
                <button
                  type="button"
                  :class="[
                    'px-3 py-1.5 rounded-xl text-xs transition-all flex items-center gap-1 flex-1 justify-center cursor-pointer',
                    editForm.gender === 'Femenino'
                      ? 'font-semibold bg-[#1B396A] text-white'
                      : 'font-medium bg-slate-100 text-slate-700 border border-slate-200',
                  ]"
                  @click="editForm.gender = 'Femenino'"
                >
                  <span>♀</span><span>Femenino</span>
                </button>
              </div>
            </div>
          </div>

          <div class="flex flex-col gap-1.5">
            <span class="text-xs font-semibold text-slate-700 flex items-center gap-1.5">
              <span class="material-symbols-outlined text-[#1B396A] text-[16px]">assignment_ind</span>
              <span>Tipo de Visitante</span>
            </span>
            <div class="flex flex-wrap gap-2 pt-0.5">
              <button
                v-for="role in VISITOR_ROLE_OPTIONS"
                :key="role.name"
                type="button"
                :class="[
                  'px-3 py-1.5 rounded-xl text-xs flex items-center gap-1.5 cursor-pointer transition-colors',
                  editForm.visitorRole === role.name
                    ? 'font-semibold bg-[#1B396A] text-white'
                    : 'font-medium bg-slate-100 text-slate-700 border border-slate-200',
                ]"
                @click="selectEditVisitorRole(role.name)"
              >
                <span class="material-symbols-outlined text-[15px]">{{ role.icon }}</span>
                <span>{{ role.name }}</span>
              </button>
            </div>
          </div>

          <div class="flex flex-col gap-1.5">
            <span class="text-xs font-semibold text-slate-700 flex items-center gap-1.5">
              <span class="material-symbols-outlined text-[#1B396A] text-[16px]">category</span>
              <span>Servicio / Motivo</span>
            </span>
            <div class="flex flex-wrap gap-2 pt-0.5">
              <button
                v-for="srv in SERVICE_OPTIONS"
                :key="srv.id"
                type="button"
                :class="[
                  'px-3 py-1.5 rounded-xl text-xs flex items-center gap-1.5 cursor-pointer transition-colors',
                  editForm.service === srv.name
                    ? 'font-semibold bg-[#1B396A] text-white'
                    : 'font-medium bg-slate-100 text-slate-700 border border-slate-200',
                ]"
                @click="editForm.service = srv.name"
              >
                <span class="material-symbols-outlined text-[15px]">{{ srv.icon }}</span>
                <span>{{ srv.name }}</span>
              </button>
            </div>
          </div>

          <div class="flex flex-col gap-1.5">
            <label class="text-xs font-semibold text-slate-700 flex items-center gap-1.5" for="modalEditNota">
              <span class="material-symbols-outlined text-[#1B396A] text-[16px]">notes</span>
              <span>Nota / Observaciones</span>
            </label>
            <input
              id="modalEditNota"
              v-model="editForm.note"
              class="w-full !h-10 !min-h-0 !px-3.5 !py-0 !rounded-xl bg-slate-50 text-slate-800 text-xs border border-slate-300 focus:outline-none focus:ring-2 focus:ring-[#1B396A]"
              placeholder="Ej. Préstamo de aula, consulta de material..."
              type="text"
            />
          </div>

          <p
            v-if="editError"
            class="px-3 py-2 rounded-lg bg-rose-50 border border-rose-200 text-rose-700 text-[11px] font-semibold"
            role="alert"
          >
            {{ editError }}
          </p>

          <div class="flex items-center justify-end gap-3 pt-3 border-t border-slate-200">
            <button
              type="button"
              class="px-4 py-2 rounded-xl text-xs font-medium text-slate-600 hover:bg-slate-100 transition-colors border border-slate-200 cursor-pointer"
              @click="closeEditModal"
            >
              Cancelar
            </button>
            <button
              type="submit"
              :disabled="isSavingEdit"
              class="px-5 py-2 rounded-xl text-xs font-semibold bg-[#1B396A] hover:bg-[#0F2548] text-white shadow-md flex items-center gap-1.5 transition-all cursor-pointer disabled:opacity-60"
            >
              <span class="material-symbols-outlined text-[17px] text-[#D4B06A]">save</span>
              <span>{{ isSavingEdit ? 'Guardando...' : 'Guardar Cambios' }}</span>
            </button>
          </div>
        </form>
      </div>
    </div>
  </div>
</template>

<style scoped>
/* Isolated 12-column responsive grid to avoid global.css .grid collision */
.att-grid-12 {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1.25rem;
}

@media (min-width: 768px) {
  .att-grid-12 {
    grid-template-columns: repeat(12, minmax(0, 1fr));
  }
  .att-col-3 { grid-column: span 6 / span 6; }
  .att-col-4 { grid-column: span 6 / span 6; }
  .att-col-5 { grid-column: span 5 / span 5; }
  .att-col-6 { grid-column: span 12 / span 12; }
  .att-col-7 { grid-column: span 7 / span 7; }
}

@media (min-width: 1024px) {
  .att-col-3 { grid-column: span 3 / span 3; }
  .att-col-4 { grid-column: span 4 / span 4; }
  .att-col-6 { grid-column: span 6 / span 6; }
}
</style>
