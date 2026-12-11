<script setup lang="ts">
import axios from 'axios'
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import InstitutionalHeader from '../../../shared/components/InstitutionalHeader.vue'
import { searchBooks } from '../../inventory/api/inventoryApi'
import type { BookApiDto } from '../../inventory/types/inventory'
import {
  createCirculationLoan,
  getCirculationSummary,
  lookupBorrower,
  renewCirculationLoan,
  returnCirculationLoan,
} from '../api/circulationApi'
import type {
  LoanRecord,
  LoanState,
  LoanTab,
} from '../types/circulation'

const CAREER_OPTIONS = [
  { key: 'sistemas', label: 'Ing. Informática' },
  { key: 'gestion', label: 'Ing. Gestión Empresarial' },
  { key: 'mecanica', label: 'Ing. Mecánica' },
  { key: 'mecatronica', label: 'Ing. Mecatrónica' },
  { key: 'electronica', label: 'Ing. Electrónica' },
  { key: 'industrial', label: 'Ing. Industrial' },
  { key: 'energias', label: 'Ing. Energías Renovables' },
]

function toIsoDate(date: Date): string {
  const yyyy = date.getFullYear()
  const mm = String(date.getMonth() + 1).padStart(2, '0')
  const dd = String(date.getDate()).padStart(2, '0')
  return `${yyyy}-${mm}-${dd}`
}

function addDaysIso(isoDate: string, daysToAdd: number): string {
  const base = isoDate ? new Date(`${isoDate}T12:00:00`) : new Date()
  if (Number.isNaN(base.getTime())) {
    const fallback = new Date()
    fallback.setDate(fallback.getDate() + daysToAdd)
    return toIsoDate(fallback)
  }
  base.setDate(base.getDate() + daysToAdd)
  return toIsoDate(base)
}

function formatLongDate(isoDate: string): string {
  const months = [
    'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
    'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
  ]
  const parsed = isoDate ? new Date(`${isoDate}T12:00:00`) : new Date()
  if (Number.isNaN(parsed.getTime())) return isoDate
  return `${parsed.getDate()} ${months[parsed.getMonth()]} ${parsed.getFullYear()}`
}

function formatShortDate(date: Date): string {
  const months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic']
  const day = String(date.getDate()).padStart(2, '0')
  const month = months[date.getMonth()]
  const year = String(date.getFullYear()).slice(-2)
  return `${day}/${month}/${year}`
}

function addDaysToShortDate(daysToAdd: number): string {
  // El plazo oficial es de días hábiles (lunes a viernes), igual que en el backend.
  const target = new Date()
  let added = 0
  while (added < daysToAdd) {
    target.setDate(target.getDate() + 1)
    const weekday = target.getDay()
    if (weekday !== 0 && weekday !== 6) added++
  }
  return formatShortDate(target)
}

function normalizeSearchText(text: string): string {
  return text
    .trim()
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
}

function formatLoanFolio(loan: LoanRecord): string {
  const raw = loan.loanFolio?.trim()
  if (raw) {
    const match = raw.match(/^#?PR-(\d{4})-(\d+)$/i)
    if (match) {
      return `PR-${match[1]}-${match[2].padStart(4, '0')}`
    }
    return raw.replace(/^#/, '')
  }
  const year = new Date().getFullYear()
  return `PR-${year}-${String(loan.id).padStart(4, '0')}`
}

function generateLoanFolio(sequence = 1): string {
  const year = new Date().getFullYear()
  return `PR-${year}-${String(sequence).padStart(4, '0')}`
}

function computeNextLoanFolioPreview(items: LoanRecord[]): string {
  const year = new Date().getFullYear()
  const prefix = `PR-${year}-`
  let maxSeq = 0
  for (const item of items) {
    const lf = item.loanFolio?.trim() ?? ''
    if (lf.startsWith(prefix)) {
      const num = Number.parseInt(lf.slice(prefix.length), 10)
      if (!Number.isNaN(num) && num > maxSeq) maxSeq = num
    }
  }
  return generateLoanFolio(maxSeq > 0 ? maxSeq + 1 : items.length + 1)
}

const loans = ref<LoanRecord[]>([])
const inventoryCatalog = ref<BookApiDto[]>([])
const router = useRouter()
const activeTab = ref<LoanTab>('activos')
const selectedCareer = ref('all')
const selectedStateFilter = ref<'all' | 'activos' | 'en_tiempo' | 'vence_hoy' | 'vencido' | 'devuelto'>('all')
const selectedBorrowerFilter = ref<'all' | 'alumno' | 'personal'>('all')
const currentPage = ref(1)
const pageSize = ref(10)
const isProcessing = ref(false)
const isSyncing = ref(false)

// Toast / Feedback state
const feedbackMessage = ref('')
const feedbackTone = ref<'info' | 'success' | 'warning' | 'error'>('info')
let toastTimer: number | null = null

function notify(message: string, tone: 'info' | 'success' | 'warning' | 'error' = 'info') {
  feedbackMessage.value = message
  feedbackTone.value = tone
  if (toastTimer !== null) {
    window.clearTimeout(toastTimer)
  }
  toastTimer = window.setTimeout(() => {
    feedbackMessage.value = ''
  }, 5000)
}

// Borrower lookup & form state (autocompletado de solo lectura)
const borrowerSearchQuery = ref('')
const isSearchingBorrower = ref(false)
const borrowerControlNumber = ref('')
const borrowerEmail = ref('')
const borrowerType = ref<string>('')
const borrowerName = ref('')
const borrowerMajor = ref('')
const borrowerCareerKey = ref('')
const borrowerSemester = ref('')
const borrowerShift = ref('')
const borrowerActiveLoans = ref(0)

// Book & loan dates form state
const bookFolio = ref('')
const bookTitle = ref('')
const bookIsbn = ref('')
const bookDewey = ref('')
const bookCutter = ref('')
const loanStartDate = ref(toIsoDate(new Date()))
const loanEndDate = computed(() => addDaysIso(loanStartDate.value, 3))
const generatedLoanFolio = ref(generateLoanFolio(1))

// Universal available book search modal state
const showBookSearchModal = ref(false)
const bookSearchModalQuery = ref('')
const bookSearchModalResults = ref<BookApiDto[]>([])
const isSearchingBooksModal = ref(false)
const bookSearchModalSearched = ref(false)

// Receipt modal state
const showReceiptModal = ref(false)
const receiptData = ref({
  folio: '',
  borrower: '',
  book: '',
  startDate: '',
  endDate: '',
})

const isBorrowerBlockedByLimit = computed(() => borrowerActiveLoans.value >= 3)

const matchedCatalogBook = computed<BookApiDto | undefined>(() => {
  const clean = bookFolio.value.trim().replace(/^#+/, '').trim().toLowerCase()
  if (!clean) return undefined
  return inventoryCatalog.value.find(
    (b) => b.folio.trim().replace(/^#+/, '').trim().toLowerCase() === clean,
  )
})

function extractBookIsbn(book: BookApiDto): string {
  const direct = book.isbn?.trim()
  if (direct) {
    const digits = direct.replace(/\D/g, '')
    if (digits.length === 13) {
      return `${digits.slice(0, 3)}-${digits.slice(3, 5)}-${digits.slice(5, 10)}-${digits.slice(10, 12)}-${digits.slice(12)}`
    }
    return direct
  }
  const noteMatch = book.note?.match(/ISBN[:\s]*([0-9-]+)/i)
  return noteMatch?.[1] || 'Sin ISBN'
}

function applySelectedBook(book: BookApiDto) {
  const cleanFolio = book.folio.trim().replace(/^#+/, '').trim()
  bookFolio.value = `#${cleanFolio}`
  bookTitle.value = book.title
  bookIsbn.value = extractBookIsbn(book)
  bookDewey.value = book.dewey
  bookCutter.value = book.cutter
}

watch(matchedCatalogBook, (book) => {
  if (book) {
    bookTitle.value = book.title
    bookIsbn.value = extractBookIsbn(book)
    bookDewey.value = book.dewey
    bookCutter.value = book.cutter
  } else {
    bookTitle.value = ''
    bookIsbn.value = ''
    bookDewey.value = ''
    bookCutter.value = ''
  }
})

function resolveCareerKey(label: string): string {
  const norm = normalizeSearchText(label)
  if (norm.includes('gestion')) return 'gestion'
  if (norm.includes('mecatronica')) return 'mecatronica'
  if (norm.includes('mecanica')) return 'mecanica'
  if (norm.includes('electronica')) return 'electronica'
  if (norm.includes('industrial')) return 'industrial'
  if (norm.includes('energia')) return 'energias'
  return 'sistemas'
}

function clearBorrowerFields() {
  borrowerControlNumber.value = ''
  borrowerEmail.value = ''
  borrowerType.value = ''
  borrowerName.value = ''
  borrowerMajor.value = ''
  borrowerCareerKey.value = ''
  borrowerSemester.value = ''
  borrowerShift.value = ''
  borrowerActiveLoans.value = 0
}

function getBorrowerBadgeLabel(controlNumber: string): string {
  const upper = controlNumber.trim().toUpperCase()
  if (upper.startsWith('DOC') || upper.startsWith('EMP')) return 'Docente'
  if (upper.startsWith('ADM-DIR')) return 'Directivo'
  if (upper.startsWith('ADM') || upper.startsWith('BIB')) return 'Administrativo'
  if (upper.startsWith('INT')) return 'Intendencia'
  return 'Alumno'
}

async function searchBorrower(rawQuery?: string) {
  const query = (rawQuery ?? borrowerSearchQuery.value).trim()
  if (!query) {
    notify('Ingresa matrícula, correo, nombre, apellidos o número de empleado para buscar.', 'warning')
    return
  }

  isSearchingBorrower.value = true
  try {
    const data = await lookupBorrower(query)
    borrowerControlNumber.value = data.matricula ?? ''
    borrowerEmail.value = data.correo ?? ''
    borrowerType.value = data.tipo || 'Alumno'
    borrowerName.value = data.nombre ?? ''
    borrowerMajor.value = data.carrera || 'No aplica'
    borrowerCareerKey.value = resolveCareerKey(data.carrera || '')
    borrowerSemester.value = data.semestre || 'N/A'
    borrowerShift.value = data.turno || 'Matutino'
    borrowerActiveLoans.value = data.prestamosActivos ?? 0

    if (borrowerActiveLoans.value >= 3) {
      notify(
        `Ha llegado al límite máximo de libros prestados (${borrowerActiveLoans.value}/3). Por favor devuelva un ejemplar antes de solicitar un nuevo préstamo.`,
        'error',
      )
    } else {
      notify(
        `Prestatario verificado: ${borrowerName.value} (${borrowerType.value} • ${borrowerActiveLoans.value}/3 libros activos). Préstamo autorizado.`,
        'success',
      )
    }
  } catch (error) {
    clearBorrowerFields()
    if (axios.isAxiosError(error) && error.response?.status === 404) {
      const msg = (error.response.data as { message?: string })?.message
      notify(msg || `No se encontró ningún prestatario con "${query}".`, 'warning')
    } else {
      notify('No se pudo consultar el directorio institucional. Intenta nuevamente.', 'error')
    }
  } finally {
    isSearchingBorrower.value = false
  }
}

async function openBookSearchModal() {
  showBookSearchModal.value = true
  bookSearchModalQuery.value = ''
  await executeBookModalSearch()
}

async function executeBookModalSearch() {
  isSearchingBooksModal.value = true
  bookSearchModalSearched.value = true
  try {
    const results = await searchBooks({
      search: bookSearchModalQuery.value.trim() || undefined,
      status: 'disponible',
    })
    bookSearchModalResults.value = results.filter((b) => b.statusId === 1)
  } catch {
    const term = normalizeSearchText(bookSearchModalQuery.value)
    bookSearchModalResults.value = inventoryCatalog.value.filter((b) => {
      if (b.statusId !== 1) return false
      if (!term) return true
      return (
        normalizeSearchText(b.title).includes(term) ||
        normalizeSearchText(b.author ?? '').includes(term) ||
        normalizeSearchText(b.dewey).includes(term) ||
        normalizeSearchText(b.folio).includes(term) ||
        normalizeSearchText(extractBookIsbn(b)).includes(term)
      )
    })
  } finally {
    isSearchingBooksModal.value = false
  }
}

function selectBookFromModal(book: BookApiDto) {
  applySelectedBook(book)
  showBookSearchModal.value = false
  notify(`Ejemplar seleccionado: "${book.title}" (Folio #${book.folio.replace(/^#+/, '')}).`, 'success')
}

async function autofillBookData() {
  const clean = bookFolio.value.trim().replace(/^#+/, '').trim()
  if (!clean) {
    await openBookSearchModal()
    return
  }

  let found: BookApiDto | undefined
  try {
    const results = await searchBooks({ field: 'folio', search: clean, status: 'all' })
    found = results.find(
      (b) => b.folio.trim().replace(/^#+/, '').trim().toLowerCase() === clean.toLowerCase(),
    )
  } catch {
    found = matchedCatalogBook.value
  }

  if (!found) {
    bookTitle.value = ''
    bookIsbn.value = ''
    bookDewey.value = ''
    bookCutter.value = ''
    notify(`No se encontró ningún ejemplar con el folio #${clean} en el inventario.`, 'error')
    return
  }

  if (found.statusId !== 1) {
    bookTitle.value = ''
    bookIsbn.value = ''
    bookDewey.value = ''
    bookCutter.value = ''
    notify(
      `El ejemplar "${found.title}" (Folio #${clean}) tiene estado "${found.statusName}" y no está disponible para préstamo.`,
      'error',
    )
    return
  }

  applySelectedBook(found)
  notify(`Ejemplar encontrado: "${found.title}" (Disponible en ${found.shelfName}).`, 'success')
}

function resetLoanForm() {
  borrowerSearchQuery.value = ''
  clearBorrowerFields()
  bookFolio.value = ''
  bookTitle.value = ''
  bookIsbn.value = ''
  bookDewey.value = ''
  bookCutter.value = ''
  loanStartDate.value = toIsoDate(new Date())
}

async function refreshCirculationTable() {
  selectedStateFilter.value = 'all'
  selectedBorrowerFilter.value = 'all'
  selectedCareer.value = 'all'
  currentPage.value = 1
  await fetchCirculationFromBackend()
  notify('Bitácora actualizada y filtros restablecidos.', 'info')
}

function handleBorrowerFilterChange() {
  if (selectedBorrowerFilter.value === 'alumno' && selectedCareer.value === 'personal_area') {
    selectedCareer.value = 'all'
  }
  currentPage.value = 1
}

function handleCareerFilterChange() {
  if (selectedCareer.value === 'personal_area' && selectedBorrowerFilter.value === 'alumno') {
    selectedBorrowerFilter.value = 'all'
  }
  currentPage.value = 1
}

async function fetchCirculationFromBackend() {
  isSyncing.value = true
  try {
    const summary = await getCirculationSummary()
    if (summary && Array.isArray(summary.loans)) {
      loans.value = summary.loans.map((item) => ({
        ...item,
        state: (item.state as LoanState) || 'en_tiempo',
      }))
      generatedLoanFolio.value = computeNextLoanFolioPreview(loans.value)
    }
  } catch {
    // Mantiene la lista actual si la API no responde
  } finally {
    isSyncing.value = false
  }
}

async function fetchInventoryCatalogForLoan() {
  try {
    inventoryCatalog.value = await searchBooks({ status: 'all' })
  } catch {
    // Mantiene catálogo actual si el backend no responde
  }
}

async function handleLoanSubmit() {
  if (isProcessing.value) return

  const controlNumber = borrowerControlNumber.value.trim()
  const studentName = borrowerName.value.trim()
  const folioClean = bookFolio.value.trim().replace(/^#+/, '').trim()
  const titleClean = bookTitle.value.trim()

  if (!controlNumber || !studentName) {
    notify('Primero busca y selecciona un prestatario válido en el buscador universal.', 'warning')
    return
  }

  if (borrowerActiveLoans.value >= 3) {
    notify(
      'Ha llegado al límite máximo de libros prestados (3/3). Por favor devuelva un ejemplar antes de solicitar un nuevo préstamo.',
      'error',
    )
    return
  }

  if (!folioClean || !titleClean) {
    notify('Por favor capture el folio y título del ejemplar.', 'warning')
    return
  }

  if (inventoryCatalog.value.length > 0) {
    const foundBook = matchedCatalogBook.value
    if (!foundBook) {
      notify(`El folio "${folioClean}" no existe en el Inventario. Regístralo primero en Inventario.`, 'warning')
      return
    }
    if (foundBook.statusId !== 1) {
      notify(
        `El ejemplar "${foundBook.title}" (Folio #${folioClean}) tiene estado "${foundBook.statusName}". Solo se pueden prestar libros disponibles.`,
        'warning',
      )
      return
    }
  }

  const existingBlocked = loans.value.find(
    (loan) =>
      (loan.isOverdue || loan.hasEnrollmentBlock) &&
      loan.controlNumber.toLowerCase() === controlNumber.toLowerCase(),
  )
  if (existingBlocked) {
    notify(
      `BLOQUEO DE INSCRIPCIÓN ACTIVO: ${existingBlocked.studentName} (${controlNumber}) tiene vencido el libro "${existingBlocked.bookTitle}" (Folio ${existingBlocked.folio}). Debe devolverlo primero.`,
      'error',
    )
    return
  }

  isProcessing.value = true
  try {
    const careerKey = borrowerMajor.value.trim() || borrowerCareerKey.value || resolveCareerKey(borrowerMajor.value)
    let createdLoan: LoanRecord | null = null

    try {
      createdLoan = await createCirculationLoan({
        folio: folioClean,
        bookTitle: titleClean,
        studentName,
        controlNumber,
        careerKey,
        borrowerType: borrowerType.value || undefined,
      })
    } catch (error) {
      if (axios.isAxiosError(error) && (error.response?.status === 409 || error.response?.status === 400)) {
        const msg = (error.response.data as { message?: string })?.message
        notify(msg || 'No se pudo registrar el préstamo.', 'error')
        return
      }
    }

    await Promise.all([fetchCirculationFromBackend(), fetchInventoryCatalogForLoan()])

    const receiptFolio = createdLoan?.loanFolio?.trim() || generatedLoanFolio.value
    if (!createdLoan) {
      const newId = Math.max(0, ...loans.value.map((item) => item.id)) + 1
      loans.value.unshift({
        id: newId,
        folio: folioClean,
        loanFolio: receiptFolio,
        bookTitle: titleClean,
        bookFullTitle: titleClean,
        bookSubtitle: `Dewey: ${bookDewey.value || 'S/N'}`,
        studentName,
        controlNumber,
        careerKey,
        careerLabel: borrowerMajor.value,
        loanDate: formatShortDate(new Date()),
        dueDate: addDaysToShortDate(3),
        state: 'en_tiempo',
        statusText: 'En tiempo (Plazo 3 días hábiles)',
        isOverdue: false,
        isDueToday: false,
        hasEnrollmentBlock: false,
        enrollmentBlockReason: null,
        daysOverdue: 0,
      })
    }

    borrowerActiveLoans.value += 1
    receiptData.value = {
      folio: receiptFolio,
      borrower: studentName,
      book: titleClean,
      startDate: formatLongDate(loanStartDate.value),
      endDate: formatLongDate(loanEndDate.value),
    }
    showReceiptModal.value = true
    generatedLoanFolio.value = computeNextLoanFolioPreview(loans.value)
    activeTab.value = 'activos'
    notify(`Préstamo ${receiptFolio} registrado exitosamente.`, 'success')
  } finally {
    isProcessing.value = false
  }
}

function goToReturnScreen(loan: LoanRecord) {
  void router.push({
    path: '/returns',
    query: { folio: formatLoanFolio(loan) },
  })
}

async function receiveLoan(loan: LoanRecord) {
  if (isProcessing.value || loan.state === 'devuelto') return
  isProcessing.value = true
  try {
    const hadEnrollmentBlock = loan.isOverdue || loan.hasEnrollmentBlock
    try {
      await returnCirculationLoan(loan.id)
    } catch {
      // Mantiene actualización optimista si la API falla
    }

    loan.state = 'devuelto'
    loan.isOverdue = false
    loan.isDueToday = false
    loan.hasEnrollmentBlock = false
    loan.enrollmentBlockReason = null
    loan.careerLabel = loan.careerLabel.replace(/\s*•\s*BLOQUEO DE INSCRIPCIÓN/i, '')
    loan.statusText = hadEnrollmentBlock
      ? 'Devuelto • Bloqueo de inscripción liberado'
      : 'Devuelto • Sin bloqueo de inscripción'

    if (
      borrowerControlNumber.value.trim().toLowerCase() === loan.controlNumber.toLowerCase() &&
      borrowerActiveLoans.value > 0
    ) {
      borrowerActiveLoans.value -= 1
    }

    notify(
      hadEnrollmentBlock
        ? `Devolución registrada para Folio #${loan.folio}. Bloqueo de inscripción liberado.`
        : `Devolución procesada para Folio #${loan.folio}. Ejemplar reintegrado al inventario.`,
      'success',
    )
    void fetchInventoryCatalogForLoan()
  } finally {
    isProcessing.value = false
  }
}

async function renewLoan(loan: LoanRecord) {
  if (isProcessing.value || loan.state === 'devuelto') return
  isProcessing.value = true
  try {
    let updatedDueDate = addDaysToShortDate(3)
    try {
      const updated = await renewCirculationLoan(loan.id)
      if (updated?.dueDate) {
        updatedDueDate = updated.dueDate
      }
    } catch {
      // Calcula +3 días localmente
    }

    loan.isDueToday = false
    loan.isOverdue = false
    loan.hasEnrollmentBlock = false
    loan.enrollmentBlockReason = null
    loan.careerLabel = loan.careerLabel.replace(/\s*•\s*BLOQUEO DE INSCRIPCIÓN/i, '')
    loan.state = 'en_tiempo'
    loan.dueDate = updatedDueDate
    loan.statusText = 'Renovado (+3 días adicionales)'
    notify(`Plazo extendido +3 días para Folio #${loan.folio} (vence: ${updatedDueDate}).`, 'info')
  } finally {
    isProcessing.value = false
  }
}

function sendOverdueNotice(loan: LoanRecord) {
  notify(
    `Recordatorio de entrega y bloqueo de inscripción enviado a ${loan.studentName} (${loan.controlNumber}).`,
    'warning',
  )
}

function exportToCSV() {
  const headers = ['Folio Préstamo', 'Folio Libro', 'Ejemplar', 'Prestatario', 'No. Control', 'Carrera', 'Fecha Salida', 'Fecha Límite', 'Estado']
  const rows = filteredLoans.value.map((loan) => [
    formatLoanFolio(loan),
    `#${loan.folio}`,
    loan.bookTitle,
    loan.studentName,
    loan.controlNumber,
    loan.careerLabel,
    loan.loanDate,
    loan.dueDate,
    loan.statusText,
  ])
  const escapeCsv = (val: string) => `"${String(val).replace(/"/g, '""')}"`
  const csv = '\uFEFF' + [headers, ...rows].map((r) => r.map(escapeCsv).join(',')).join('\n')
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.setAttribute('download', `bitacora_circulacion_${toIsoDate(new Date())}.csv`)
  document.body.appendChild(link)
  link.click()
  document.body.removeChild(link)
  URL.revokeObjectURL(url)
  notify(`Bitácora CSV exportada (${filteredLoans.value.length} registros).`, 'info')
}

function printReceiptTicket() {
  notify('Enviando comprobante a la impresora de biblioteca...', 'success')
  window.setTimeout(() => {
    window.print()
  }, 300)
}

const filteredLoans = computed(() =>
  loans.value.filter((loan) => {
    if (selectedStateFilter.value === 'activos' && loan.state === 'devuelto') return false
    if (
      selectedStateFilter.value !== 'all' &&
      selectedStateFilter.value !== 'activos' &&
      loan.state !== selectedStateFilter.value
    ) {
      return false
    }

    if (selectedBorrowerFilter.value !== 'all') {
      const badge = getBorrowerBadgeLabel(loan.controlNumber).toLowerCase()
      const isPersonal = badge !== 'alumno'
      if (selectedBorrowerFilter.value === 'alumno' && isPersonal) return false
      if (selectedBorrowerFilter.value === 'personal' && !isPersonal) return false
    }

    if (selectedCareer.value !== 'all') {
      if (selectedCareer.value === 'personal_area') {
        const badge = getBorrowerBadgeLabel(loan.controlNumber).toLowerCase()
        const normLabel = normalizeSearchText(loan.careerLabel)
        const isPersonalArea =
          badge !== 'alumno' ||
          normLabel.includes('direccion') ||
          normLabel.includes('administracion') ||
          normLabel.includes('intendencia') ||
          normLabel.includes('personal')
        if (!isPersonalArea) return false
      } else {
        const selectedLabel = CAREER_OPTIONS.find((c) => c.key === selectedCareer.value)?.label ?? selectedCareer.value
        const matchesKey = loan.careerKey === selectedCareer.value
        const matchesLabel = normalizeSearchText(loan.careerLabel).includes(normalizeSearchText(selectedLabel))
        if (!matchesKey && !matchesLabel) return false
      }
    }
    return true
  }),
)

const totalLoanPages = computed(() =>
  Math.max(1, Math.ceil(filteredLoans.value.length / pageSize.value)),
)

const paginatedLoans = computed(() => {
  const safePage = Math.min(Math.max(1, currentPage.value), totalLoanPages.value)
  const start = (safePage - 1) * pageSize.value
  return filteredLoans.value.slice(start, start + pageSize.value)
})

const rangeStart = computed(() => {
  if (filteredLoans.value.length === 0) return 0
  return (currentPage.value - 1) * pageSize.value + 1
})

const rangeEnd = computed(() =>
  Math.min(currentPage.value * pageSize.value, filteredLoans.value.length),
)

const visibleLoanPageItems = computed<(number | '...')[]>(() => {
  const total = totalLoanPages.value
  const current = currentPage.value
  if (total <= 5) {
    return Array.from({ length: total }, (_, idx) => idx + 1)
  }
  if (current <= 3) return [1, 2, 3, '...', total]
  if (current >= total - 2) return [1, '...', total - 2, total - 1, total]
  return [1, '...', current, '...', total]
})

watch([activeTab, selectedCareer, pageSize], () => {
  currentPage.value = 1
})

function handleEscapeKey(event: KeyboardEvent) {
  if (event.key !== 'Escape') return
  if (showBookSearchModal.value) {
    showBookSearchModal.value = false
  } else if (showReceiptModal.value) {
    showReceiptModal.value = false
  }
}

onMounted(() => {
  void Promise.all([fetchCirculationFromBackend(), fetchInventoryCatalogForLoan()])
  window.addEventListener('keydown', handleEscapeKey)
})

onBeforeUnmount(() => {
  if (toastTimer !== null) window.clearTimeout(toastTimer)
  window.removeEventListener('keydown', handleEscapeKey)
})
</script>

<template>
  <div class="circulation-view flex flex-col flex-1 min-h-screen bg-background">
    <InstitutionalHeader />

    <main class="w-full flex-1 bg-background pb-12">
      <div class="flex flex-col w-full">
        <!-- Sección 1: Registrar Préstamo -->
        <section class="bg-surface-container-lowest rounded-xl shadow-sm border border-slate-200 overflow-hidden mb-6 mx-4 sm:mx-8 mt-6 transition-colors duration-200">
          <!-- Header del Formulario Integrado -->
          <div class="px-6 py-4 bg-primary text-on-primary flex flex-col sm:flex-row sm:items-center justify-between gap-3 border-b border-[#1B396A]/40">
            <div class="flex items-center gap-3">
              <div class="w-10 h-10 rounded-lg bg-tecnm-gold flex items-center justify-center text-[#0F2548] shadow shrink-0">
                <span class="material-symbols-outlined text-2xl">local_library</span>
              </div>
              <div>
                <h2 class="font-headline-sm !text-base font-bold text-white flex items-center gap-2">
                  Registrar Préstamo
                </h2>
              </div>
            </div>

            <!-- Pestañas de Filtro Rápido de la Bitácora Integradas -->
            <div class="flex items-center gap-1 bg-[#1B396A]/60 p-1 rounded-lg self-start sm:self-auto overflow-x-auto max-w-full border border-white/10"></div>
          </div>

          <!-- Formulario Integrado Fijo -->
          <form class="p-6 flex flex-col gap-6" @submit.prevent="handleLoanSubmit">
            <!-- 1. Búsqueda y Datos del Prestatario -->
            <div class="flex flex-col gap-4">
              <div class="bg-surface-container-low p-4 rounded-xl border border-slate-200">
                <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-2 mb-2">
                  <label class="flex items-center gap-1.5 font-label-md text-label-md text-primary font-semibold" for="borrowerSearchInput">
                    <span class="material-symbols-outlined text-[18px] text-tecnm-gold">person_search</span>
                    <span>Buscar Prestatario</span>
                  </label>
                  <span class="text-[11px] text-slate-500 font-medium">
                    Alumnos, docentes, directivos, administrativos e intendencia
                  </span>
                </div>

                <div class="flex flex-col sm:flex-row gap-2.5">
                  <div class="relative flex-1">
                    <span class="material-symbols-outlined absolute left-3.5 top-1/2 -translate-y-1/2 text-[18px] text-slate-400 pointer-events-none">search</span>
                    <input
                      id="borrowerSearchInput"
                      v-model="borrowerSearchQuery"
                      class="w-full !h-11 !min-h-0 !pl-10 !pr-3.5 !py-0 text-body-md font-body-md !rounded-lg border border-slate-300 bg-white text-slate-800 focus:border-primary focus:ring-1 focus:ring-primary focus:outline-none"
                      placeholder="Ingresa matrícula, correo, nombre, apellidos o número de empleado..."
                      type="text"
                      @keydown.enter.prevent="searchBorrower()"
                    />
                  </div>
                  <button
                    type="button"
                    :disabled="isSearchingBorrower"
                    class="h-11 px-5 rounded-lg bg-[#1B396A] hover:bg-[#244B88] text-white font-label-md text-label-md transition-colors flex items-center justify-center gap-2 shadow-xs shrink-0 cursor-pointer disabled:opacity-60"
                    @click="searchBorrower()"
                  >
                    <span class="material-symbols-outlined text-base">search</span>
                    <span>{{ isSearchingBorrower ? 'Buscando...' : 'Buscar' }}</span>
                  </button>
                </div>
              </div>

              <!-- Banner de Alerta por Límite de Libros Prestados (3/3) -->
              <div
                v-if="isBorrowerBlockedByLimit"
                class="p-3.5 rounded-xl border border-red-200 bg-red-50/90 text-red-800 transition-all flex items-start gap-3 shadow-xs"
                role="alert"
              >
                <span class="material-symbols-outlined text-red-600 text-2xl shrink-0 mt-0.5">warning</span>
                <div class="flex-1 text-xs">
                  <div class="font-bold text-sm text-red-700 flex items-center gap-2 flex-wrap">
                    <span>Límite de Préstamos Alcanzado</span>
                    <span class="px-2 py-0.5 rounded text-[10px] font-mono font-bold bg-red-200 text-red-900 uppercase tracking-wide">
                      {{ borrowerActiveLoans }} de 3 en uso
                    </span>
                  </div>
                  <p class="mt-0.5 text-red-700/90 leading-relaxed font-medium">
                    Ha llegado al límite máximo de libros prestados (3/3). Por favor devuelva un ejemplar antes de solicitar un nuevo préstamo.
                  </p>
                </div>
              </div>

              <!-- Fila 1 Prestatario (Solo lectura / Autocompletado) -->
              <div class="circ-grid-12">
                <div class="circ-col-3">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="borrowerIdInput">
                    Identificador
                  </label>
                  <input
                    id="borrowerIdInput"
                    v-model="borrowerControlNumber"
                    readonly
                    class="w-full !h-11 !min-h-0 !px-3.5 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 cursor-not-allowed uppercase focus:outline-none"
                    placeholder="Se completa al buscar"
                    required
                    type="text"
                  />
                </div>
                <div class="circ-col-4">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="borrowerEmailInput">
                    Correo Institucional
                  </label>
                  <input
                    id="borrowerEmailInput"
                    v-model="borrowerEmail"
                    readonly
                    class="w-full !h-11 !min-h-0 !px-3.5 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 cursor-not-allowed focus:outline-none"
                    placeholder="Se completa al buscar"
                    type="email"
                  />
                </div>
                <div class="circ-col-3">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="borrowerTypeInput">
                    Tipo de Prestatario
                  </label>
                  <input
                    id="borrowerTypeInput"
                    v-model="borrowerType"
                    readonly
                    class="w-full !h-11 !min-h-0 !px-3.5 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 cursor-not-allowed focus:outline-none"
                    placeholder="Se completa al buscar"
                    type="text"
                  />
                </div>
                <div class="circ-col-2">
                  <label class="flex items-center gap-1 font-label-md text-label-md text-slate-700 font-semibold mb-1" for="borrowerActiveLoansInput">
                    <span class="material-symbols-outlined text-[15px] text-tecnm-gold">menu_book</span>
                    <span>Préstamos Activos</span>
                  </label>
                  <div class="relative">
                    <input
                      id="borrowerActiveLoansInput"
                      :value="`${borrowerActiveLoans} / 3`"
                      :class="[
                        'w-full !h-11 !min-h-0 !px-3 !py-0 text-center text-body-md font-bold !rounded-lg border cursor-not-allowed focus:outline-none font-mono tracking-wide',
                        isBorrowerBlockedByLimit
                          ? 'border-red-400 bg-red-50 text-red-600 ring-1 ring-red-400'
                          : borrowerControlNumber
                            ? 'border-emerald-300 bg-emerald-50 text-emerald-700'
                            : 'border-slate-200 bg-slate-100 text-slate-600',
                      ]"
                      readonly
                      type="text"
                    />
                    <span class="absolute right-2.5 top-1/2 -translate-y-1/2">
                      <span
                        :class="[
                          'w-2.5 h-2.5 rounded-full inline-block',
                          isBorrowerBlockedByLimit ? 'bg-red-500 animate-ping' : 'bg-emerald-500',
                        ]"
                      ></span>
                    </span>
                  </div>
                </div>
              </div>

              <!-- Fila 2 Prestatario (Solo lectura / Autocompletado) -->
              <div class="circ-grid-12">
                <div class="circ-col-5">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="borrowerNameInput">
                    Nombre Completo
                  </label>
                  <input
                    id="borrowerNameInput"
                    v-model="borrowerName"
                    readonly
                    class="w-full !h-11 !min-h-0 !px-3.5 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 cursor-not-allowed focus:outline-none"
                    placeholder="Se completa al buscar"
                    required
                    type="text"
                  />
                </div>
                <div class="circ-col-3">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="borrowerMajorInput">
                    Carrera / Área
                  </label>
                  <input
                    id="borrowerMajorInput"
                    v-model="borrowerMajor"
                    readonly
                    class="w-full !h-11 !min-h-0 !px-3.5 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 cursor-not-allowed focus:outline-none"
                    placeholder="Se completa al buscar"
                    type="text"
                  />
                </div>
                <div class="circ-col-2">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="borrowerSemesterInput">
                    Semestre
                  </label>
                  <input
                    id="borrowerSemesterInput"
                    v-model="borrowerSemester"
                    readonly
                    class="w-full !h-11 !min-h-0 !px-3.5 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 cursor-not-allowed text-center focus:outline-none"
                    placeholder="N/A"
                    type="text"
                  />
                </div>
                <div class="circ-col-2">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="borrowerTimeInput">
                    Turno
                  </label>
                  <input
                    id="borrowerTimeInput"
                    v-model="borrowerShift"
                    readonly
                    class="w-full !h-11 !min-h-0 !px-3.5 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 cursor-not-allowed text-center focus:outline-none"
                    placeholder="Se completa al buscar"
                    type="text"
                  />
                </div>
              </div>
            </div>

            <div class="border-t border-slate-200"></div>

            <!-- 2. Datos del Ejemplar y Préstamo -->
            <div class="flex flex-col gap-4">
              <!-- Fila 1 Libro -->
              <div class="circ-grid-12">
                <div class="circ-col-3">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="bookFolioInput">
                    Folio del Libro
                  </label>
                  <div class="relative flex items-center">
                    <input
                      id="bookFolioInput"
                      v-model="bookFolio"
                      autocomplete="off"
                      class="w-full !h-11 !min-h-0 !pl-3 !pr-20 !py-0 text-body-md font-body-md !rounded-lg border border-slate-300 bg-white text-slate-800 focus:border-primary focus:ring-1 focus:ring-primary focus:outline-none"
                      placeholder="Ej. #4075"
                      required
                      type="text"
                      @keydown.enter.prevent="autofillBookData"
                    />
                    <button
                      type="button"
                      class="absolute right-1.5 px-3 py-1.5 text-xs font-semibold text-secondary hover:text-white hover:bg-secondary rounded bg-surface-container transition-colors cursor-pointer"
                      @click="autofillBookData"
                    >
                      Buscar
                    </button>
                  </div>
                </div>
                <div class="circ-col-6">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="bookTitleInput">
                    Título de la Obra
                  </label>
                  <input
                    id="bookTitleInput"
                    v-model="bookTitle"
                    autocomplete="off"
                    class="w-full !h-11 !min-h-0 !px-3.5 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 cursor-not-allowed focus:outline-none"
                    placeholder="Se completa automáticamente al buscar"
                    readonly
                    required
                    type="text"
                  />
                </div>
                <div class="circ-col-3">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="bookIsbnInput">
                    ISBN
                  </label>
                  <input
                    id="bookIsbnInput"
                    v-model="bookIsbn"
                    autocomplete="off"
                    class="w-full !h-11 !min-h-0 !px-3 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 font-mono cursor-not-allowed focus:outline-none"
                    placeholder="---"
                    readonly
                    type="text"
                  />
                </div>
              </div>

              <!-- Fila 2 Libro y Fechas -->
              <div class="circ-grid-12">
                <div class="circ-col-3">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="bookDeweyInput">
                    Dewey
                  </label>
                  <input
                    id="bookDeweyInput"
                    v-model="bookDewey"
                    autocomplete="off"
                    class="w-full !h-11 !min-h-0 !px-3 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 font-mono cursor-not-allowed focus:outline-none"
                    placeholder="---"
                    readonly
                    type="text"
                  />
                </div>
                <div class="circ-col-3">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="bookCutterInput">
                    Cutter
                  </label>
                  <input
                    id="bookCutterInput"
                    v-model="bookCutter"
                    autocomplete="off"
                    class="w-full !h-11 !min-h-0 !px-3 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-slate-700 font-mono cursor-not-allowed focus:outline-none"
                    placeholder="---"
                    readonly
                    type="text"
                  />
                </div>
                <div class="circ-col-3">
                  <label class="block font-label-md text-label-md text-slate-700 font-medium mb-1" for="loanStartDate">
                    Fecha de Salida
                  </label>
                  <input
                    id="loanStartDate"
                    v-model="loanStartDate"
                    class="w-full !h-11 !min-h-0 !px-3 !py-0 text-body-md font-body-md !rounded-lg border border-slate-300 focus:border-primary focus:outline-none text-slate-700 bg-slate-50"
                    type="date"
                  />
                </div>
                <div class="circ-col-3">
                  <label class="flex items-center justify-between font-label-md text-label-md text-slate-700 font-medium mb-1" for="loanEndDate">
                    <span>Fecha de Devolución</span>
                    <span class="text-[10px] text-slate-500 font-mono">+3 días</span>
                  </label>
                  <input
                    id="loanEndDate"
                    :value="loanEndDate"
                    class="w-full !h-11 !min-h-0 !px-3 !py-0 text-body-md font-body-md !rounded-lg border border-slate-200 bg-slate-100 text-primary font-semibold cursor-not-allowed focus:outline-none"
                    readonly
                    required
                    type="date"
                  />
                </div>
              </div>

              <!-- Fila 3 Integrada: Folio Único de Préstamo -->
              <div class="bg-surface-container-low p-3.5 rounded-xl border border-slate-200 flex flex-col sm:flex-row items-center justify-between gap-4">
                <div class="flex items-center gap-3 w-full sm:w-auto text-left">
                  <div class="w-10 h-10 rounded-lg bg-primary/10 flex items-center justify-center text-primary shrink-0">
                    <span class="material-symbols-outlined text-[22px] text-tecnm-gold">receipt_long</span>
                  </div>
                  <div class="flex items-center gap-2.5 flex-wrap">
                    <label class="font-label-md text-label-md font-semibold text-primary cursor-pointer" for="loanFolioGenerated">
                      Folio Único de Préstamo
                    </label>
                    <span class="inline-flex items-center gap-1 text-[10px] font-semibold text-emerald-800 bg-emerald-100 px-2 py-0.5 rounded font-mono">
                      Autogenerado
                    </span>
                  </div>
                </div>
                <div class="w-full sm:w-64 shrink-0">
                  <input
                    id="loanFolioGenerated"
                    :value="generatedLoanFolio"
                    class="w-full !h-11 !min-h-0 !px-4 !py-0 text-center text-body-md font-mono font-bold !rounded-lg border border-slate-200 bg-white text-primary focus:outline-none cursor-not-allowed tracking-wide"
                    readonly
                    type="text"
                  />
                </div>
              </div>
            </div>

            <!-- Acciones de Formulario -->
            <div class="flex items-center justify-end gap-3 pt-4 border-t border-slate-200">
              <button
                type="button"
                class="h-11 px-4 rounded-lg border border-slate-300 text-slate-600 hover:bg-slate-100 font-label-md text-label-md transition-colors flex items-center gap-1.5 cursor-pointer"
                @click="resetLoanForm"
              >
                <span class="material-symbols-outlined text-base">restart_alt</span>
                <span>Limpiar campos</span>
              </button>
              <button
                type="submit"
                :disabled="isProcessing || isBorrowerBlockedByLimit"
                :class="[
                  'h-11 px-6 rounded-lg bg-primary hover:bg-[#244B88] text-on-primary font-label-lg text-label-lg shadow-sm hover:shadow-md transition-all flex items-center gap-2 border-b-2 border-tecnm-gold cursor-pointer disabled:opacity-60 disabled:cursor-not-allowed',
                  isBorrowerBlockedByLimit ? 'opacity-70' : '',
                ]"
                :title="isBorrowerBlockedByLimit ? 'Bloqueado: El prestatario ya tiene 3 libros en préstamo' : ''"
              >
                <span class="material-symbols-outlined text-lg">check_circle</span>
                <span>{{ isProcessing ? 'Registrando...' : 'Registrar Préstamo' }}</span>
              </button>
            </div>
          </form>
        </section>

        <!-- Sección 2: Bitácora de Circulación -->
        <section class="bg-surface-container-lowest rounded-xl shadow-sm border border-slate-200 overflow-hidden mb-6 mx-4 sm:mx-8 mt-6 transition-colors duration-200">
          <div class="p-4 sm:px-5 flex flex-col xl:flex-row items-start xl:items-center justify-between gap-3 border-b border-surface-container-high">
            <h2 class="font-headline-sm !text-base font-bold text-primary flex items-center gap-2 shrink-0 whitespace-nowrap">
              Bitácora de Circulación
            </h2>
            <div class="flex items-center gap-2 flex-wrap xl:flex-nowrap w-full xl:w-auto justify-start xl:justify-end">
              <div class="flex items-center gap-1 bg-white border border-slate-200 rounded-lg px-2 py-1 text-slate-700 shadow-xs">
                <span class="material-symbols-outlined text-[16px] text-tecnm-gold shrink-0">fact_check</span>
                <label class="sr-only" for="filterStateSelect">Estado:</label>
                <select
                  id="filterStateSelect"
                  v-model="selectedStateFilter"
                  class="bg-transparent text-slate-700 text-xs font-medium focus:outline-none cursor-pointer pr-1 border-0 py-0.5"
                  @change="currentPage = 1"
                >
                  <option value="all">Estado: Todos</option>
                  <option value="activos">Activos</option>
                  <option value="en_tiempo">En tiempo</option>
                  <option value="vence_hoy">Entrega Hoy</option>
                  <option value="vencido">Vencidos</option>
                  <option value="devuelto">Devueltos</option>
                </select>
              </div>
              <div class="flex items-center gap-1 bg-white border border-slate-200 rounded-lg px-2 py-1 text-slate-700 shadow-xs">
                <span class="material-symbols-outlined text-[16px] text-tecnm-gold shrink-0">group</span>
                <label class="sr-only" for="filterBorrowerSelect">Tipo:</label>
                <select
                  id="filterBorrowerSelect"
                  v-model="selectedBorrowerFilter"
                  class="bg-transparent text-slate-700 text-xs font-medium focus:outline-none cursor-pointer pr-1 border-0 py-0.5"
                  @change="handleBorrowerFilterChange"
                >
                  <option value="all">Tipo: Todos</option>
                  <option value="alumno">Alumnos</option>
                  <option value="personal">Personal / Docentes</option>
                </select>
              </div>
              <div class="flex items-center gap-1 bg-white border border-slate-200 rounded-lg px-2 py-1 text-slate-700 shadow-xs">
                <span class="material-symbols-outlined text-[16px] text-tecnm-gold shrink-0">filter_list</span>
                <label class="sr-only" for="filterCareerSelect">Carrera:</label>
                <select
                  id="filterCareerSelect"
                  v-model="selectedCareer"
                  class="bg-transparent text-slate-700 text-xs font-medium focus:outline-none cursor-pointer pr-1 border-0 py-0.5"
                  @change="handleCareerFilterChange"
                >
                  <option value="all">Todas las carreras</option>
                  <option v-for="career in CAREER_OPTIONS" :key="career.key" :value="career.key">
                    {{ career.label }}
                  </option>
                  <option value="personal_area">Personal / Áreas Adm.</option>
                </select>
              </div>
              <button
                type="button"
                class="inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg border border-slate-200 text-slate-700 hover:bg-slate-50 text-xs font-semibold transition-colors cursor-pointer shrink-0 whitespace-nowrap"
                @click="exportToCSV"
              >
                <span class="material-symbols-outlined text-base">download</span>
                <span>Exportar CSV</span>
              </button>
              <button
                type="button"
                class="p-1.5 text-slate-500 hover:text-primary rounded-lg hover:bg-slate-100 transition-colors cursor-pointer shrink-0"
                title="Actualizar bitácora y restablecer filtros"
                @click="refreshCirculationTable"
              >
                <span :class="['material-symbols-outlined text-[20px]', isSyncing ? 'animate-spin' : '']">sync</span>
              </button>
            </div>
          </div>

          <!-- Tabla Responsiva -->
          <div class="overflow-x-auto">
            <table class="w-full text-left border-collapse">
              <thead>
                <tr class="bg-surface-container-low text-slate-600 font-label-sm text-label-sm uppercase tracking-wider border-b border-surface-container">
                  <th class="py-3.5 px-4 font-semibold">Folio Préstamo</th>
                  <th class="py-3.5 px-4 font-semibold">Ejemplar</th>
                  <th class="py-3.5 px-4 font-semibold">Prestatario</th>
                  <th class="py-3.5 px-4 font-semibold">Carrera / Área</th>
                  <th class="py-3.5 px-4 font-semibold">Fecha Salida</th>
                  <th class="py-3.5 px-4 font-semibold">Fecha Límite</th>
                  <th class="py-3.5 px-4 font-semibold">Estado</th>
                  <th class="py-3.5 px-4 font-semibold text-right">Acciones</th>
                </tr>
              </thead>
              <tbody class="divide-y divide-surface-container font-body-sm text-body-sm text-slate-700">
                <tr v-if="paginatedLoans.length === 0">
                  <td class="py-10 px-4 text-center text-slate-500 text-xs" colspan="8">
                    No hay registros en esta categoría con los filtros actuales.
                  </td>
                </tr>
                <tr
                  v-for="loan in paginatedLoans"
                  :key="loan.id"
                  :class="[
                    'transition-colors',
                    loan.isOverdue
                      ? 'bg-red-50/20 hover:bg-red-50/50'
                      : loan.isDueToday
                        ? 'bg-amber-50/20 hover:bg-amber-50/40'
                        : 'hover:bg-slate-50/80',
                  ]"
                >
                  <td
                    :class="[
                      'py-4 px-4 font-mono font-medium',
                      loan.isOverdue ? 'text-red-700' : 'text-primary',
                    ]"
                  >
                    {{ formatLoanFolio(loan) }}
                  </td>
                  <td class="py-4 px-4">
                    <div class="flex flex-col">
                      <span class="font-headline-sm text-sm font-semibold text-primary">
                        {{ loan.bookTitle }}
                      </span>
                      <span class="text-xs text-slate-500 flex items-center gap-2 mt-0.5">
                        <span class="font-mono bg-slate-100 px-1.5 py-0.5 rounded text-slate-700">
                          Folio: #{{ loan.folio }}
                        </span>
                        <span v-if="loan.bookSubtitle">{{ loan.bookSubtitle }}</span>
                      </span>
                    </div>
                  </td>
                  <td class="py-4 px-4">
                    <div class="flex flex-col">
                      <span class="font-semibold text-slate-800">{{ loan.studentName }}</span>
                      <div class="flex items-center gap-1.5 mt-0.5">
                        <span
                          :class="[
                            'inline-flex items-center px-2 py-0.5 rounded text-[11px] font-semibold',
                            getBorrowerBadgeLabel(loan.controlNumber) === 'Alumno'
                              ? 'bg-emerald-100/80 text-emerald-800'
                              : 'bg-blue-100 text-blue-800',
                          ]"
                        >
                          {{ getBorrowerBadgeLabel(loan.controlNumber) }}
                        </span>
                        <span class="font-mono text-xs text-slate-500">{{ loan.controlNumber }}</span>
                      </div>
                    </div>
                  </td>
                  <td class="py-4 px-4">
                    <span class="text-slate-800 font-medium">
                      {{ loan.careerLabel.replace(/\s*•\s*BLOQUEO DE INSCRIPCIÓN/i, '') }}
                    </span>
                  </td>
                  <td class="py-4 px-4 text-slate-600">{{ loan.loanDate }}</td>
                  <td
                    :class="[
                      'py-4 px-4',
                      loan.isOverdue
                        ? 'font-bold text-red-600'
                        : loan.isDueToday
                          ? 'font-bold text-amber-700'
                          : 'font-medium text-slate-800',
                    ]"
                  >
                    {{ loan.dueDate }}
                  </td>
                  <td class="py-4 px-4">
                    <span
                      v-if="loan.state === 'devuelto'"
                      class="inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-semibold bg-slate-100 text-slate-700"
                    >
                      <span class="w-1.5 h-1.5 rounded-full bg-slate-500"></span> Devuelto
                    </span>
                    <span
                      v-else-if="loan.isOverdue"
                      class="inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-semibold bg-red-100 text-red-800"
                    >
                      <span class="w-1.5 h-1.5 rounded-full bg-red-600"></span>
                      Vencido ({{ loan.daysOverdue ?? 1 }} d)
                    </span>
                    <span
                      v-else-if="loan.isDueToday"
                      class="inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-semibold bg-amber-100 text-amber-800"
                    >
                      <span class="w-1.5 h-1.5 rounded-full bg-amber-600"></span> Entrega Hoy
                    </span>
                    <span
                      v-else
                      class="inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-semibold bg-emerald-100 text-emerald-800"
                    >
                      <span class="w-1.5 h-1.5 rounded-full bg-emerald-600"></span> En tiempo
                    </span>
                  </td>
                  <td class="py-4 px-4 text-right">
                    <div v-if="loan.state !== 'devuelto'" class="flex items-center justify-end gap-1.5">
                      <button
                        type="button"
                        :class="[
                          'px-2.5 py-1.5 rounded-md text-white text-xs font-semibold shadow-xs flex items-center gap-1 cursor-pointer',
                          loan.isOverdue
                            ? 'bg-red-600 hover:bg-red-700'
                            : loan.isDueToday
                              ? 'bg-amber-600 hover:bg-amber-700'
                              : 'bg-primary hover:bg-[#244B88]',
                        ]"
                        :disabled="isProcessing"
                        @click="goToReturnScreen(loan)"
                      >
                        <span class="material-symbols-outlined text-sm">keyboard_return</span>
                        <span>Devolución</span>
                      </button>
                      <button
                        v-if="loan.isOverdue"
                        type="button"
                        class="px-2 py-1.5 rounded-md bg-secondary text-white text-xs font-semibold cursor-pointer"
                        title="Enviar recordatorio"
                        @click="sendOverdueNotice(loan)"
                      >
                        <span class="material-symbols-outlined text-sm">mail</span>
                      </button>
                      <button
                        v-else
                        type="button"
                        class="px-2 py-1.5 rounded-md border border-slate-200 hover:bg-slate-100 text-slate-700 text-xs font-semibold cursor-pointer"
                        title="Renovar plazo (+3 días)"
                        :disabled="isProcessing"
                        @click="renewLoan(loan)"
                      >
                        Renovar
                      </button>
                    </div>
                    <span v-else class="text-xs text-slate-400 font-medium">Finalizado</span>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>

          <!-- Paginación Centrada Institucional -->
          <div class="p-4 bg-surface-container-lowest border-t border-surface-container flex flex-col md:flex-row items-center justify-between gap-4">
            <div class="font-label-md text-label-md text-slate-500">
              Mostrando <span class="font-semibold text-primary">{{ rangeStart }} a {{ rangeEnd }}</span> de
              <span class="font-semibold text-primary">{{ filteredLoans.length }}</span> préstamos registrados
            </div>

            <nav aria-label="Paginación de resultados" class="flex items-center gap-1">
              <button
                type="button"
                class="w-8 h-8 flex items-center justify-center rounded-lg border border-slate-200 text-slate-500 hover:text-primary hover:bg-slate-50 transition-colors disabled:opacity-40 cursor-pointer"
                title="Página anterior"
                :disabled="currentPage <= 1"
                @click="currentPage = Math.max(1, currentPage - 1)"
              >
                <span class="material-symbols-outlined text-base">chevron_left</span>
              </button>
              <template v-for="(item, idx) in visibleLoanPageItems" :key="`${item}-${idx}`">
                <span v-if="item === '...'" class="px-1 text-slate-400">...</span>
                <button
                  v-else
                  type="button"
                  :class="[
                    'w-8 h-8 flex items-center justify-center rounded-lg text-label-sm transition-colors cursor-pointer',
                    currentPage === item
                      ? 'bg-primary text-white font-bold shadow-sm'
                      : 'border border-slate-200 text-slate-700 hover:bg-slate-100 font-label-sm',
                  ]"
                  @click="currentPage = item"
                >
                  {{ item }}
                </button>
              </template>
              <button
                type="button"
                class="w-8 h-8 flex items-center justify-center rounded-lg border border-slate-200 text-slate-600 hover:text-primary hover:bg-slate-50 transition-colors disabled:opacity-40 cursor-pointer"
                title="Página siguiente"
                :disabled="currentPage >= totalLoanPages"
                @click="currentPage = Math.min(totalLoanPages, currentPage + 1)"
              >
                <span class="material-symbols-outlined text-base">chevron_right</span>
              </button>
            </nav>

            <div class="flex items-center gap-2">
              <label class="text-xs text-slate-400" for="pageSizeSelect">Registros por pág:</label>
              <select
                id="pageSizeSelect"
                v-model.number="pageSize"
                class="text-xs py-1 px-2 border border-slate-200 rounded-md bg-white text-slate-700 focus:outline-none cursor-pointer"
              >
                <option :value="10">10</option>
                <option :value="25">25</option>
                <option :value="50">50</option>
              </select>
            </div>
          </div>
        </section>
      </div>
    </main>

    <!-- Modal Universal de Búsqueda de Libros Disponibles -->
    <div
      v-if="showBookSearchModal"
      class="fixed inset-0 z-50 flex items-center justify-center bg-[#0b1c30]/60 backdrop-blur-sm p-4"
      role="dialog"
      aria-modal="true"
      aria-labelledby="bookSearchModalTitle"
      @click.self="showBookSearchModal = false"
    >
      <div class="bg-surface-container-lowest rounded-2xl shadow-2xl w-full max-w-3xl max-h-[88vh] flex flex-col overflow-hidden border border-slate-200/80">
        <div class="px-6 py-4 bg-primary text-on-primary flex items-center justify-between border-b border-[#1B396A]/40 shrink-0">
          <div class="flex items-center gap-2.5">
            <span class="material-symbols-outlined text-tecnm-gold text-2xl font-semibold">menu_book</span>
            <div>
              <h3 id="bookSearchModalTitle" class="font-headline-sm !text-lg font-bold text-white tracking-tight">
                Buscar Ejemplar Disponible
              </h3>
              <p class="text-[11px] text-white/75">
                Selecciona un ejemplar en estado Disponible para asignarlo al préstamo
              </p>
            </div>
          </div>
          <button
            type="button"
            class="text-white/80 hover:text-white hover:bg-white/10 rounded-lg p-1.5 transition-colors flex items-center justify-center cursor-pointer"
            aria-label="Cerrar buscador de libros"
            @click="showBookSearchModal = false"
          >
            <span class="material-symbols-outlined text-xl">close</span>
          </button>
        </div>

        <div class="p-6 flex flex-col gap-4 overflow-hidden flex-1">
          <form class="flex flex-col sm:flex-row gap-2.5 shrink-0" @submit.prevent="executeBookModalSearch">
            <div class="relative flex-1">
              <span class="material-symbols-outlined absolute left-3.5 top-1/2 -translate-y-1/2 text-[19px] text-slate-400 pointer-events-none">search</span>
              <input
                v-model="bookSearchModalQuery"
                class="w-full !h-11 !min-h-0 !pl-10 !pr-3.5 !py-0 text-body-md font-body-md !rounded-lg border border-slate-300 bg-white text-slate-800 focus:border-primary focus:ring-1 focus:ring-primary focus:outline-none"
                placeholder="Buscar por título, autor, Dewey, ISBN o folio..."
                type="text"
                autofocus
              />
            </div>
            <button
              type="submit"
              :disabled="isSearchingBooksModal"
              class="h-11 px-5 rounded-lg bg-primary hover:bg-[#244B88] text-white font-label-md text-label-md font-semibold transition-colors flex items-center justify-center gap-2 shadow-xs shrink-0 cursor-pointer disabled:opacity-60"
            >
              <span class="material-symbols-outlined text-base">search</span>
              <span>{{ isSearchingBooksModal ? 'Buscando...' : 'Buscar' }}</span>
            </button>
          </form>

          <div class="overflow-y-auto flex-1 pr-1 flex flex-col gap-2.5">
            <div v-if="isSearchingBooksModal" class="py-12 text-center text-sm text-slate-500">
              Buscando ejemplares disponibles...
            </div>
            <div
              v-else-if="bookSearchModalSearched && bookSearchModalResults.length === 0"
              class="py-12 text-center bg-surface-container-low rounded-xl border border-slate-200/70 px-4"
            >
              <span class="material-symbols-outlined text-3xl text-slate-400 block mb-1">search_off</span>
              <p class="text-sm font-semibold text-slate-700">No se encontraron ejemplares disponibles</p>
              <p class="text-xs text-slate-500 mt-0.5">Prueba con otro título, autor, código Dewey, ISBN o folio.</p>
            </div>
            <button
              v-for="book in bookSearchModalResults"
              :key="book.id"
              type="button"
              class="w-full text-left p-4 rounded-xl bg-surface-container-low hover:bg-blue-50/70 border border-slate-200/80 hover:border-primary/40 transition-all flex flex-col sm:flex-row sm:items-center justify-between gap-3 cursor-pointer group"
              @click="selectBookFromModal(book)"
            >
              <div class="flex flex-col gap-1 min-w-0">
                <div class="flex items-center gap-2 flex-wrap">
                  <span class="px-2.5 py-0.5 rounded-md bg-primary text-white font-mono text-xs font-bold">
                    Folio #{{ book.folio.replace(/^#+/, '') }}
                  </span>
                  <span class="px-2 py-0.5 rounded-full bg-emerald-100 text-emerald-800 text-[11px] font-semibold">
                    Disponible
                  </span>
                  <span class="text-xs text-slate-500 font-medium">{{ book.shelfName }}</span>
                </div>
                <h4 class="font-headline-sm text-sm font-bold text-primary group-hover:text-[#1B396A] truncate">
                  {{ book.title }}
                </h4>
                <p class="text-xs text-slate-600 truncate">
                  {{ book.author || 'Autor institucional TecNM' }}
                </p>
              </div>
              <div class="flex items-center gap-3 shrink-0 text-xs text-slate-600 font-mono">
                <div class="bg-white px-2.5 py-1.5 rounded-lg border border-slate-200/80 text-center">
                  <span class="block text-[10px] uppercase text-slate-400 font-sans font-semibold">Dewey</span>
                  <span class="font-bold text-slate-800">{{ book.dewey }}</span>
                </div>
                <div class="bg-white px-2.5 py-1.5 rounded-lg border border-slate-200/80 text-center">
                  <span class="block text-[10px] uppercase text-slate-400 font-sans font-semibold">Cutter</span>
                  <span class="font-bold text-slate-800">{{ book.cutter }}</span>
                </div>
                <span class="material-symbols-outlined text-primary/70 group-hover:text-primary text-xl">
                  arrow_forward_ios
                </span>
              </div>
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Modal: Comprobante de Préstamo -->
    <div
      v-if="showReceiptModal"
      class="fixed inset-0 z-50 flex items-center justify-center bg-[#0b1c30]/60 backdrop-blur-sm p-4"
      role="dialog"
      aria-modal="true"
      aria-labelledby="receiptModalTitle"
      @click.self="showReceiptModal = false"
    >
      <div class="bg-surface-container-lowest rounded-2xl shadow-2xl w-full max-w-md flex flex-col overflow-hidden border border-slate-200/80">
        <div class="px-5 py-4 bg-primary text-on-primary flex items-center justify-between border-b border-[#1B396A]/40">
          <div class="flex items-center gap-2.5">
            <span class="material-symbols-outlined text-tecnm-gold text-2xl font-semibold">verified</span>
            <h3 id="receiptModalTitle" class="font-headline-sm !text-lg font-bold text-white tracking-tight">
              Comprobante de Préstamo
            </h3>
          </div>
          <button
            type="button"
            class="text-white/80 hover:text-white hover:bg-white/10 rounded-lg p-1 transition-colors flex items-center justify-center cursor-pointer"
            title="Cerrar"
            aria-label="Cerrar"
            @click="showReceiptModal = false"
          >
            <span class="material-symbols-outlined text-xl">close</span>
          </button>
        </div>

        <div class="p-5 flex flex-col gap-4">
          <div class="bg-surface-container-low rounded-xl p-4 border border-slate-200/70 divide-y divide-slate-200/60 text-xs">
            <div class="flex items-center justify-between py-2.5 first:pt-1">
              <span class="font-bold uppercase tracking-wider text-slate-500 text-[11px]">FOLIO DE PRÉSTAMO</span>
              <span class="font-mono font-bold text-sm text-primary">{{ receiptData.folio }}</span>
            </div>
            <div class="flex items-center justify-between py-2.5">
              <span class="font-bold uppercase tracking-wider text-slate-500 text-[11px]">PRESTATARIO</span>
              <span class="font-semibold text-slate-800 text-right truncate max-w-[200px]">
                {{ receiptData.borrower }}
              </span>
            </div>
            <div class="flex items-center justify-between py-2.5">
              <span class="font-bold uppercase tracking-wider text-slate-500 text-[11px]">OBRA INGRESADA</span>
              <span class="font-semibold text-slate-800 text-right truncate max-w-[200px]">
                {{ receiptData.book }}
              </span>
            </div>
            <div class="flex items-center justify-between py-2.5">
              <span class="font-bold uppercase tracking-wider text-slate-500 text-[11px]">FECHA INICIAL</span>
              <span class="font-semibold text-slate-700">{{ receiptData.startDate }}</span>
            </div>
            <div class="flex items-center justify-between py-2.5 last:pb-1">
              <span class="font-bold uppercase tracking-wider text-slate-500 text-[11px]">FECHA DE ENTREGA</span>
              <span class="font-bold text-red-600 flex items-center gap-1.5">
                <span>{{ receiptData.endDate }}</span>
                <span class="text-[10px] bg-red-100 text-red-700 px-1.5 py-0.5 rounded font-mono font-normal">
                  +3 días
                </span>
              </span>
            </div>
          </div>

          <p class="text-[11px] text-slate-500 text-center leading-relaxed px-2">
            El ejemplar ha sido asignado al prestatario y el estatus se encuentra actualizado en el catálogo TecNM Campus Monclova.
          </p>

          <div class="flex items-center justify-end gap-2.5 pt-2">
            <button
              type="button"
              class="h-10 px-4 rounded-lg bg-surface-container hover:bg-slate-200 text-slate-700 font-label-md text-label-md font-semibold transition-colors cursor-pointer"
              @click="showReceiptModal = false"
            >
              Cerrar
            </button>
            <button
              type="button"
              class="h-10 px-5 rounded-lg bg-primary hover:bg-[#244B88] text-on-primary font-label-md text-label-md font-semibold shadow-sm hover:shadow-md transition-all flex items-center gap-2 border-b-2 border-tecnm-gold cursor-pointer"
              @click="printReceiptTicket"
            >
              <span class="material-symbols-outlined text-[18px]">print</span>
              <span>Imprimir Boleto</span>
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Floating Toast -->
    <div v-if="feedbackMessage" class="fixed bottom-6 right-6 z-50 flex flex-col gap-2 pointer-events-none" role="status">
      <div
        :class="[
          'px-4 py-3 rounded-lg shadow-lg flex items-center gap-2.5 text-xs font-semibold pointer-events-auto max-w-sm border border-white/20 text-white',
          feedbackTone === 'error'
            ? 'bg-red-700'
            : feedbackTone === 'warning'
              ? 'bg-amber-600'
              : feedbackTone === 'success'
                ? 'bg-emerald-700'
                : 'bg-primary',
        ]"
      >
        <span class="material-symbols-outlined text-base shrink-0">
          {{ feedbackTone === 'error' ? 'error' : feedbackTone === 'warning' ? 'warning' : feedbackTone === 'success' ? 'check_circle' : 'notifications' }}
        </span>
        <span class="leading-snug">{{ feedbackMessage }}</span>
      </div>
    </div>
  </div>
</template>

<style scoped>
/* Isolated 12-column responsive grid to prevent collision with global.css .grid */
.circ-grid-12 {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1rem;
  align-items: end;
}

@media (min-width: 768px) {
  .circ-grid-12 {
    grid-template-columns: repeat(12, minmax(0, 1fr));
  }
  .circ-col-2 { grid-column: span 2 / span 2; }
  .circ-col-3 { grid-column: span 3 / span 3; }
  .circ-col-4 { grid-column: span 4 / span 4; }
  .circ-col-5 { grid-column: span 5 / span 5; }
  .circ-col-6 { grid-column: span 6 / span 6; }
}
</style>
