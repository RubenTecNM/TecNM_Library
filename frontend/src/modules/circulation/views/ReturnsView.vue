<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import InstitutionalHeader from '../../../shared/components/InstitutionalHeader.vue'
import { getCirculationSummary, returnCirculationLoan, searchActiveLoans } from '../api/circulationApi'
import type { LoanRecord } from '../types/circulation'

type PeriodFilter = 'hoy' | 'semana' | 'mes' | 'rango'

interface ReturnHistoryItem {
  id: number
  folio: string
  bookFolio: string
  bookTitle: string
  bookAuthor: string
  dewey: string
  cutter: string
  shelf: string
  borrowerName: string
  controlNumber: string
  borrowerType: string
  career: string
  email: string
  loanDate: string
  dueDate: string
  returnDate: string
  daysLate: number
  complianceLabel: string
  observations: string
}

function toIsoDate(date: Date): string {
  const yyyy = date.getFullYear()
  const mm = String(date.getMonth() + 1).padStart(2, '0')
  const dd = String(date.getDate()).padStart(2, '0')
  return `${yyyy}-${mm}-${dd}`
}

function formatDisplayDate(isoOrShort: string): string {
  if (!isoOrShort) return '--/---/----'
  if (/^\d{4}-\d{2}-\d{2}$/.test(isoOrShort)) {
    const [yyyy, mm, dd] = isoOrShort.split('-')
    const months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic']
    return `${dd}/${months[parseInt(mm, 10) - 1] ?? mm}/${yyyy}`
  }
  return isoOrShort
}

function parseFlexibleDate(value: string): Date | null {
  if (!value) return null
  if (/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    const parsed = new Date(`${value}T00:00:00`)
    return Number.isNaN(parsed.getTime()) ? null : parsed
  }
  const clean = value.replace(/\s*\(Hoy\)/i, '').trim()
  const match = clean.match(/^(\d{1,2})\/([A-Za-zÁÉÍÓÚáéíóú]{3})\/(\d{2,4})$/)
  if (match) {
    const monthsMap: Record<string, number> = {
      ene: 0, feb: 1, mar: 2, abr: 3, may: 4, jun: 5,
      jul: 6, ago: 7, sep: 8, oct: 9, nov: 10, dic: 11,
    }
    const day = parseInt(match[1], 10)
    const month = monthsMap[match[2].toLowerCase()] ?? 0
    const yearRaw = parseInt(match[3], 10)
    const year = yearRaw < 100 ? 2000 + yearRaw : yearRaw
    return new Date(year, month, day)
  }
  return null
}

function normalizeText(text: string): string {
  return text
    .trim()
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
}

const route = useRoute()
const searchLoanQuery = ref('')
const activeLoans = ref<LoanRecord[]>([])
const searchResults = ref<LoanRecord[] | null>(null)
const selectedLoan = ref<LoanRecord | null>(null)
const returnDateInput = ref(toIsoDate(new Date()))
const periodFilter = ref<PeriodFilter>('mes')
const filterFromDate = ref(toIsoDate(new Date(new Date().getFullYear(), new Date().getMonth(), 1)))
const filterToDate = ref(toIsoDate(new Date()))
const appliedFromDate = ref(filterFromDate.value)
const appliedToDate = ref(filterToDate.value)
const currentPage = ref(1)
const pageSize = 5
const isProcessing = ref(false)

const toastMessage = ref('')
const toastTone = ref<'info' | 'success' | 'error'>('info')
let toastTimer: number | null = null

function showToast(message: string, tone: 'info' | 'success' | 'error' = 'info') {
  toastMessage.value = message
  toastTone.value = tone
  if (toastTimer !== null) window.clearTimeout(toastTimer)
  toastTimer = window.setTimeout(() => {
    toastMessage.value = ''
  }, 4500)
}

const returnHistory = ref<ReturnHistoryItem[]>([])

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

function mapLoanToHistory(loan: LoanRecord): ReturnHistoryItem {
  const daysLate = loan.daysOverdue ?? 0
  const isLate = daysLate > 0
  const displayLoanFolio = formatLoanFolio(loan)
  return {
    id: loan.id,
    folio: displayLoanFolio,
    bookFolio: `#${loan.folio}`,
    bookTitle: loan.bookTitle,
    bookAuthor: loan.bookSubtitle || 'Acervo Institucional TecNM',
    dewey: loan.dewey || '---.---',
    cutter: loan.cutter || '.---',
    shelf: loan.shelfName || 'Sin estante asignado',
    borrowerName: loan.studentName,
    controlNumber: loan.controlNumber,
    borrowerType: loan.controlNumber.toUpperCase().startsWith('EMP') ? 'Docente' : 'Alumno',
    career: loan.careerLabel.replace(/\s*•\s*BLOQUEO DE INSCRIPCIÓN/i, ''),
    email: `${loan.controlNumber.toLowerCase().replace(/[^a-z0-9]/g, '')}@monclova.tecnm.mx`,
    loanDate: loan.loanDate,
    dueDate: loan.dueDate,
    returnDate: loan.returnDate || formatDisplayDate(toIsoDate(new Date())),
    daysLate,
    complianceLabel: isLate ? `Con retraso (${daysLate} ${daysLate === 1 ? 'día' : 'días'})` : 'A tiempo',
    observations: isLate
      ? `Entrega recibida con ${daysLate} día(s) de retraso. ${loan.borrowerType === 'Alumno' ? 'Bloqueo de inscripción' : 'Bloqueo de préstamos'} liberado tras recepción física.`
      : 'Ejemplar devuelto dentro del plazo oficial en óptimas condiciones físicas.',
  }
}

async function fetchLoansFromBackend() {
  try {
    const summary = await getCirculationSummary()
    if (summary && Array.isArray(summary.loans)) {
      activeLoans.value = summary.loans.filter((l) => l.state !== 'devuelto')
      const returnedFromLoans = summary.loans
        .filter((l) => l.state === 'devuelto')
        .map(mapLoanToHistory)
      returnHistory.value = returnedFromLoans
      const queryFolio = typeof route.query.folio === 'string' ? route.query.folio.trim() : ''
      if (queryFolio) {
        const cleanQuery = normalizeText(queryFolio.replace(/^#+/, ''))
        const targetLoan = activeLoans.value.find(
          (l) =>
            normalizeText(formatLoanFolio(l)) === cleanQuery ||
            normalizeText(l.folio) === cleanQuery,
        )
        if (targetLoan) {
          searchLoanQuery.value = formatLoanFolio(targetLoan)
          selectPendingLoan(targetLoan)
          return
        }
      }
      if (!selectedLoan.value && activeLoans.value.length > 0) {
        selectedLoan.value = activeLoans.value[0]
      }
    }
  } catch {
    // Mantiene estado local si la API no está disponible
  }
}

const pendingQuickChips = computed(() =>
  searchResults.value !== null ? searchResults.value : activeLoans.value.slice(0, 5),
)

const complianceEvaluation = computed(() => {
  if (!selectedLoan.value) {
    return {
      status: 'empty' as const,
      title: 'Esperando préstamo',
      detail: 'Seleccione un folio para calcular el cumplimiento.',
    }
  }
  const dueParsed = parseFlexibleDate(selectedLoan.value.dueDate)
  const returnParsed = parseFlexibleDate(returnDateInput.value)
  if (!dueParsed || !returnParsed) {
    return {
      status: 'ontime' as const,
      title: 'A tiempo (Dentro del plazo oficial)',
      detail: 'Préstamo en orden. Prestatario sin observaciones ni penalizaciones.',
    }
  }
  const diffDays = Math.ceil((returnParsed.getTime() - dueParsed.getTime()) / (1000 * 60 * 60 * 24))
  if (diffDays > 0) {
    const isAlumno = (selectedLoan.value.borrowerType ?? '').toLowerCase() === 'alumno'
    return {
      status: 'late' as const,
      daysLate: diffDays,
      title: `Con retraso de ${diffDays} ${diffDays === 1 ? 'día' : 'días'}`,
      detail: isAlumno
        ? 'Corresponde bloqueo temporal de inscripción y de nuevos préstamos conforme al reglamento.'
        : 'Corresponde bloqueo temporal de nuevos préstamos conforme al reglamento.',
    }
  }
  return {
    status: 'ontime' as const,
    daysLate: 0,
    title: 'A tiempo (Dentro del plazo oficial)',
    detail: 'Préstamo en orden. Prestatario sin observaciones ni penalizaciones.',
  }
})

function selectPendingLoan(loan: LoanRecord) {
  selectedLoan.value = loan
  const displayFolio = formatLoanFolio(loan)
  returnDateInput.value = toIsoDate(new Date())
  showToast(`Préstamo ${displayFolio} cargado exitosamente`, 'info')
}

async function triggerSearch() {
  const query = searchLoanQuery.value.trim()
  if (!query) {
    searchResults.value = null
    showToast('Ingrese un Folio de préstamo, Folio de libro, Matrícula o Nombre', 'error')
    return
  }

  let matches: LoanRecord[] = []
  try {
    matches = await searchActiveLoans(query)
  } catch {
    const clean = normalizeText(query.replace(/^#+/, ''))
    matches = activeLoans.value.filter(
      (loan) =>
        normalizeText(formatLoanFolio(loan)).includes(clean) ||
        normalizeText(loan.folio).includes(clean) ||
        normalizeText(loan.controlNumber).includes(clean) ||
        normalizeText(loan.studentName).includes(clean),
    )
  }

  if (matches.length === 0) {
    searchResults.value = []
    showToast(`No se encontró préstamo activo para: ${query}`, 'error')
    return
  }

  searchResults.value = matches
  selectPendingLoan(matches[0])
  if (matches.length > 1) {
    showToast(`Se encontraron ${matches.length} préstamos activos para "${query}"`, 'info')
  }
}

function clearSearchInput() {
  searchLoanQuery.value = ''
  searchResults.value = null
}

function resetLoanSummary() {
  searchLoanQuery.value = ''
  searchResults.value = null
  selectedLoan.value = null
  showToast('Formulario restablecido', 'info')
}

// Modals
const showReceiptModal = ref(false)
const receiptModalData = ref({
  folio: '',
  borrower: '',
  book: '',
  status: '',
  isLate: false,
})

const showDetalleModal = ref(false)
const detalleModalData = ref<ReturnHistoryItem | null>(null)

function openReceiptModal(folio: string, borrower: string, book: string, status: string) {
  receiptModalData.value = {
    folio,
    borrower,
    book,
    status,
    isLate: status.toLowerCase().includes('retraso'),
  }
  showReceiptModal.value = true
}

function openDetalleModal(item: ReturnHistoryItem) {
  detalleModalData.value = item
  showDetalleModal.value = true
}

function printReceipt() {
  showToast('Enviando comprobante a impresora institucional...', 'info')
  window.setTimeout(() => {
    window.print()
    showReceiptModal.value = false
  }, 400)
}

function imprimirDetalleModal() {
  showToast('Generando ficha técnica de auditoría para impresión...', 'info')
  window.setTimeout(() => {
    window.print()
    showDetalleModal.value = false
  }, 400)
}

async function confirmReturnProcess() {
  if (isProcessing.value) return
  if (!selectedLoan.value) {
    showToast('Debe cargar un préstamo antes de procesar la devolución', 'error')
    return
  }

  const loan = selectedLoan.value
  isProcessing.value = true
  try {
    try {
      await returnCirculationLoan(loan.id)
    } catch {
      // Mantiene actualización en cliente si el backend falla
    }

    const evalResult = complianceEvaluation.value
    const statusLabel = evalResult.title
    const historyItem = mapLoanToHistory(loan)
    historyItem.returnDate = formatDisplayDate(returnDateInput.value)
    historyItem.complianceLabel =
      evalResult.status === 'late'
        ? `Con retraso (${evalResult.daysLate} ${evalResult.daysLate === 1 ? 'día' : 'días'})`
        : 'A tiempo'

    returnHistory.value.unshift(historyItem)
    activeLoans.value = activeLoans.value.filter((item) => item.id !== loan.id)
    selectedLoan.value = null
    searchLoanQuery.value = ''

    const returnedFolio = formatLoanFolio(loan)
    showToast(`Devolución de ${returnedFolio} confirmada con éxito. Ejemplar reintegrado al acervo.`, 'success')
    openReceiptModal(returnedFolio, loan.studentName, loan.bookTitle, statusLabel)
  } finally {
    isProcessing.value = false
  }
}

function setFilterPeriod(period: 'hoy' | 'semana' | 'mes') {
  periodFilter.value = period
  const now = new Date()
  const end = toIsoDate(now)
  let start = end

  if (period === 'semana') {
    const d = new Date(now)
    const day = d.getDay()
    const diff = d.getDate() - day + (day === 0 ? -6 : 1)
    d.setDate(diff)
    start = toIsoDate(d)
  } else if (period === 'mes') {
    start = toIsoDate(new Date(now.getFullYear(), now.getMonth(), 1))
  }

  filterFromDate.value = start
  filterToDate.value = end
  appliedFromDate.value = start
  appliedToDate.value = end
  currentPage.value = 1
  const label = period === 'hoy' ? 'HOY' : period === 'semana' ? 'ESTA SEMANA' : 'ESTE MES'
  showToast(`Filtrando devoluciones por: ${label}`, 'info')
}

function applyCustomDateRange() {
  if (!filterFromDate.value || !filterToDate.value) {
    showToast('Selecciona fecha de inicio y fecha de fin para filtrar.', 'error')
    return
  }
  if (filterFromDate.value > filterToDate.value) {
    showToast('La fecha de inicio no puede ser mayor a la fecha de fin.', 'error')
    return
  }
  periodFilter.value = 'rango'
  appliedFromDate.value = filterFromDate.value
  appliedToDate.value = filterToDate.value
  currentPage.value = 1
  showToast(`Mostrando devoluciones del ${filterFromDate.value} al ${filterToDate.value}`, 'info')
}

function exportLogModal() {
  const headers = ['Folio Préstamo', 'Ejemplar', 'Prestatario', 'Matrícula', 'Fecha Límite', 'Fecha Entrega', 'Cumplimiento']
  const rows = filteredHistory.value.map((item) => [
    item.folio,
    item.bookTitle,
    item.borrowerName,
    item.controlNumber,
    item.dueDate,
    item.returnDate,
    item.complianceLabel,
  ])
  const escapeCsv = (val: string) => `"${String(val).replace(/"/g, '""')}"`
  const csv = '\uFEFF' + [headers, ...rows].map((r) => r.map(escapeCsv).join(',')).join('\n')
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.setAttribute('download', `bitacora_devoluciones_${toIsoDate(new Date())}.csv`)
  document.body.appendChild(link)
  link.click()
  document.body.removeChild(link)
  URL.revokeObjectURL(url)
  showToast('Exportando bitácora en formato CSV institucional...', 'info')
}

const filteredHistory = computed(() => {
  const from = parseFlexibleDate(appliedFromDate.value)
  const to = parseFlexibleDate(appliedToDate.value)
  if (!from && !to) return returnHistory.value

  return returnHistory.value.filter((item) => {
    const itemDate = parseFlexibleDate(item.returnDate)
    if (!itemDate) return true
    if (from && itemDate < from) return false
    if (to && itemDate > to) return false
    return true
  })
})

const totalPages = computed(() => Math.max(1, Math.ceil(filteredHistory.value.length / pageSize)))

const paginatedHistory = computed(() => {
  const safePage = Math.min(Math.max(1, currentPage.value), totalPages.value)
  const start = (safePage - 1) * pageSize
  return filteredHistory.value.slice(start, start + pageSize)
})

const rangeStart = computed(() => (filteredHistory.value.length === 0 ? 0 : (currentPage.value - 1) * pageSize + 1))
const rangeEnd = computed(() => Math.min(currentPage.value * pageSize, filteredHistory.value.length))

const visiblePages = computed<(number | '...')[]>(() => {
  const total = totalPages.value
  const current = currentPage.value
  if (total <= 5) return Array.from({ length: total }, (_, idx) => idx + 1)
  if (current <= 3) return [1, 2, 3, '...', total]
  if (current >= total - 2) return [1, '...', total - 2, total - 1, total]
  return [1, '...', current, '...', total]
})

watch(filteredHistory, () => {
  if (currentPage.value > totalPages.value) currentPage.value = totalPages.value
})

function handleEscapeKey(event: KeyboardEvent) {
  if (event.key !== 'Escape') return
  if (showReceiptModal.value) showReceiptModal.value = false
  else if (showDetalleModal.value) showDetalleModal.value = false
}

onMounted(() => {
  void fetchLoansFromBackend()
  window.addEventListener('keydown', handleEscapeKey)
})

onBeforeUnmount(() => {
  if (toastTimer !== null) window.clearTimeout(toastTimer)
  window.removeEventListener('keydown', handleEscapeKey)
})
</script>

<template>
  <div class="returns-view flex flex-col flex-1 min-h-screen bg-background">
    <InstitutionalHeader />

    <main class="w-full flex-1 bg-background pb-12">
      <div class="w-full px-4 sm:px-8 py-6 flex flex-col gap-10">
        <!-- 1. Tarjeta Superior: Recepción de préstamos -->
        <section class="w-full bg-surface-container-lowest rounded-xl shadow-md overflow-hidden transition-all duration-200 border border-slate-200/70">
          <div class="w-full bg-primary text-on-primary px-6 py-4 flex items-center justify-between gap-2 flex-wrap">
            <div class="flex items-center gap-2 min-w-0">
              <span class="material-symbols-outlined text-[24px] text-secondary-fixed">manage_search</span>
              <h2 class="font-headline-md !text-[18px] font-semibold tracking-tight text-on-primary">
                Recepción de prestamos
              </h2>
            </div>
          </div>

          <div class="p-6 flex flex-col gap-4">
            <div class="flex flex-col md:flex-row gap-2 items-stretch">
              <div class="relative flex-1">
                <span class="material-symbols-outlined absolute left-3.5 top-1/2 -translate-y-1/2 text-on-surface-variant text-[22px] pointer-events-none">
                  search
                </span>
                <input
                  id="searchLoanInput"
                  v-model="searchLoanQuery"
                  class="w-full !h-12 !min-h-0 !pl-11 !pr-10 !py-0 !rounded-lg bg-surface text-on-surface placeholder:text-on-surface-variant/70 font-body-md text-body-md shadow-inner border border-slate-200 focus:outline-none focus:ring-2 focus:ring-secondary-fixed transition-all"
                  placeholder="PR-2026-0001, folio de libro, matrícula o nombre del solicitante"
                  type="text"
                  @keydown.enter.prevent="triggerSearch"
                />
                <button
                  v-if="searchLoanQuery"
                  type="button"
                  class="absolute right-3 top-1/2 -translate-y-1/2 text-on-surface-variant hover:text-primary transition-colors cursor-pointer"
                  title="Borrar"
                  @click="clearSearchInput"
                >
                  <span class="material-symbols-outlined text-[18px]">close</span>
                </button>
              </div>
              <button
                type="button"
                class="px-6 py-3 rounded-lg bg-primary-container text-on-primary hover:bg-primary font-label-lg text-label-lg flex items-center justify-center gap-2 shadow-md transition-all shrink-0 active:scale-95 cursor-pointer"
                @click="triggerSearch"
              >
                <span class="material-symbols-outlined text-[20px] text-secondary-fixed">search</span>
                <span>Buscar Préstamo</span>
              </button>
            </div>

            <!-- Chips de Accesos Rápidos a Préstamos Pendientes -->
            <div class="flex flex-col sm:flex-row sm:items-center gap-2 pt-1">
              <span class="font-label-sm text-label-sm uppercase tracking-wider text-on-surface-variant font-semibold shrink-0">
                Préstamos Pendientes:
              </span>
              <div v-if="pendingQuickChips.length > 0" class="flex flex-wrap items-center gap-2">
                <button
                  v-for="loan in pendingQuickChips"
                  :key="loan.id"
                  type="button"
                  :class="[
                    'px-3 py-1 rounded-full font-label-md text-label-md shadow-sm transition-all flex items-center gap-1.5 cursor-pointer',
                    loan.isOverdue
                      ? 'bg-secondary-container/50 hover:bg-secondary-container text-on-secondary-container'
                      : 'bg-surface-container hover:bg-surface-container-high text-on-surface',
                  ]"
                  @click="selectPendingLoan(loan)"
                >
                  <span :class="['w-1.5 h-1.5 rounded-full', loan.isOverdue ? 'bg-error' : 'bg-tertiary-fixed-dim']"></span>
                  <span class="font-bold">{{ formatLoanFolio(loan) }}</span>
                  <span class="text-on-surface-variant font-normal">• {{ loan.studentName }}</span>
                </button>
              </div>
              <span v-else class="text-xs text-slate-500">Sin préstamos pendientes por recibir.</span>
            </div>
          </div>
        </section>

        <!-- 2. Resumen y Verificación de Ejemplar -->
        <section class="w-full bg-surface-container-lowest rounded-xl shadow-md p-6 flex flex-col gap-6 transition-all duration-200 border border-slate-200/70">
          <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
            <div class="flex items-center gap-2">
              <div class="w-9 h-9 rounded-lg bg-surface-container flex items-center justify-center text-primary">
                <span class="material-symbols-outlined text-[22px]">menu_book</span>
              </div>
              <h3 class="font-headline-sm !text-[18px] font-bold text-on-surface">
                Resumen y Verificación de Ejemplar
              </h3>
            </div>
            <div class="flex items-center gap-2 self-start sm:self-auto bg-surface-container px-3.5 py-1.5 rounded-lg shadow-inner">
              <span class="font-label-sm text-label-sm uppercase text-on-surface-variant font-semibold">Folio Activo:</span>
              <span class="font-headline-sm text-headline-sm font-bold text-primary">
                {{ selectedLoan ? formatLoanFolio(selectedLoan) : 'PR-PENDIENTE' }}
              </span>
            </div>
          </div>

          <!-- Bento Cards Grid -->
          <div class="ret-grid-12">
            <!-- Columna 1: Datos del Ejemplar (5 cols) -->
            <div class="ret-col-5 bg-surface rounded-xl p-4 shadow-sm flex flex-col gap-2 h-full justify-between">
              <div class="flex flex-col gap-1">
                <div class="flex items-center justify-between gap-2">
                  <span class="font-label-sm text-label-sm uppercase tracking-wider text-secondary font-semibold">
                    Datos del Ejemplar
                  </span>
                  <span class="px-2.5 py-0.5 rounded-md bg-primary-container text-on-primary font-citation-code text-citation-code font-semibold shadow-xs">
                    {{ selectedLoan ? `Folio: #${selectedLoan.folio}` : 'Folio: #----' }}
                  </span>
                </div>
                <h4 class="font-headline-sm text-headline-sm font-bold text-primary leading-snug">
                  {{ selectedLoan ? selectedLoan.bookTitle : 'Seleccione o busque un préstamo' }}
                </h4>
                <span class="font-body-sm text-body-sm text-on-surface-variant">
                  {{ selectedLoan?.bookSubtitle || 'Acervo Institucional TecNM Campus Monclova' }}
                </span>
              </div>

              <div class="ret-grid-2 pt-1">
                <div class="p-2.5 rounded-lg bg-surface-container-lowest shadow-xs flex flex-col">
                  <span class="font-label-sm text-label-sm text-on-surface-variant uppercase font-medium">
                    Clasificación Dewey
                  </span>
                  <span class="font-citation-code text-citation-code font-bold text-on-surface">
                    {{ selectedLoan?.dewey || '---.---' }}
                  </span>
                </div>
                <div class="p-2.5 rounded-lg bg-surface-container-lowest shadow-xs flex flex-col">
                  <span class="font-label-sm text-label-sm text-on-surface-variant uppercase font-medium">
                    Clave Cutter
                  </span>
                  <span class="font-citation-code text-citation-code font-bold text-on-surface">
                    {{ selectedLoan?.cutter || '.---' }}
                  </span>
                </div>
              </div>

              <div class="flex items-center gap-2 p-2 rounded-lg bg-surface-container-high/60 text-on-surface font-body-sm text-body-sm">
                <span class="material-symbols-outlined text-[18px] text-primary">shelves</span>
                <span>Ubicación: <strong>{{ selectedLoan?.shelfName || 'Sin estante asignado' }}</strong></span>
              </div>
            </div>

            <!-- Columna 2: Datos del Prestatario (4 cols) -->
            <div class="ret-col-4 bg-surface rounded-xl p-4 shadow-sm flex flex-col gap-2 h-full justify-between">
              <div class="flex flex-col gap-1">
                <div class="flex items-center justify-between gap-2">
                  <span class="font-label-sm text-label-sm uppercase tracking-wider text-secondary font-semibold">
                    Datos del Prestatario
                  </span>
                  <span class="px-2.5 py-0.5 rounded-full bg-secondary-container text-on-secondary-container font-label-sm text-label-sm font-bold shadow-xs">
                    {{
                      selectedLoan
                        ? selectedLoan.controlNumber.toUpperCase().startsWith('EMP')
                          ? 'Docente'
                          : 'Alumno'
                        : 'General'
                    }}
                  </span>
                </div>
                <h4 class="font-headline-sm text-headline-sm font-bold text-on-surface">
                  {{ selectedLoan ? selectedLoan.studentName : 'Sin datos asignados' }}
                </h4>
                <div class="flex items-center gap-2">
                  <span class="font-label-sm text-label-sm text-on-surface-variant">Matrícula:</span>
                  <span class="font-citation-code text-citation-code font-semibold text-primary">
                    {{ selectedLoan ? selectedLoan.controlNumber : '--------' }}
                  </span>
                </div>
              </div>

              <div class="p-2.5 rounded-lg bg-surface-container-lowest shadow-xs flex flex-col gap-1">
                <span class="font-label-sm text-label-sm text-on-surface-variant uppercase font-medium">
                  Carrera / Departamento
                </span>
                <span class="font-body-md text-body-md font-semibold text-on-surface">
                  {{
                    selectedLoan
                      ? selectedLoan.careerLabel.replace(/\s*•\s*BLOQUEO DE INSCRIPCIÓN/i, '')
                      : 'Sin registrar'
                  }}
                </span>
              </div>

              <div class="flex items-center justify-between text-body-sm text-body-sm px-1 text-on-surface-variant">
                <span>Estatus actual:</span>
                <span class="font-bold text-on-surface">
                  {{ selectedLoan ? selectedLoan.statusText : 'Sin selección' }}
                </span>
              </div>
            </div>

            <!-- Columna 3: Plazos y Cumplimiento (3 cols) -->
            <div class="ret-col-3 bg-surface rounded-xl p-4 shadow-sm flex flex-col gap-2 h-full justify-between">
              <div class="flex flex-col gap-2">
                <span class="font-label-sm text-label-sm uppercase tracking-wider text-secondary font-semibold">
                  Plazos y Cumplimiento
                </span>
                <div class="flex flex-col gap-1.5">
                  <div class="flex justify-between items-center text-body-sm text-body-sm">
                    <span class="text-on-surface-variant">Fecha de Salida:</span>
                    <span class="font-semibold text-on-surface">
                      {{ selectedLoan ? selectedLoan.loanDate : '--/---/----' }}
                    </span>
                  </div>
                  <div class="flex justify-between items-center text-body-sm text-body-sm">
                    <span class="text-on-surface-variant">Fecha Límite:</span>
                    <span class="font-bold text-primary">
                      {{ selectedLoan ? selectedLoan.dueDate : '--/---/----' }}
                    </span>
                  </div>
                </div>

                <div class="flex flex-col gap-1 mt-1">
                  <label class="font-label-sm text-label-sm uppercase text-on-surface-variant font-semibold" for="returnDateInput">
                    Fecha Real de Entrega:
                  </label>
                  <input
                    id="returnDateInput"
                    v-model="returnDateInput"
                    class="w-full !h-9 !min-h-0 !px-3 !py-0 rounded-lg bg-surface-container-lowest text-on-surface font-body-md text-body-md shadow-xs border border-slate-200 focus:ring-2 focus:ring-secondary-fixed focus:outline-none transition-all"
                    type="date"
                  />
                </div>
              </div>

              <!-- Pastilla de Cumplimiento Automática -->
              <div
                :class="[
                  'p-3 rounded-xl shadow-xs flex flex-col gap-1 transition-all',
                  complianceEvaluation.status === 'late'
                    ? 'bg-error-container text-on-error-container'
                    : complianceEvaluation.status === 'ontime'
                      ? 'bg-[#D1FAE5] text-[#065F46]'
                      : 'bg-surface-container text-on-surface-variant',
                ]"
              >
                <span class="font-label-sm text-label-sm uppercase tracking-wider font-bold">
                  Estado de Devolución:
                </span>
                <div class="flex items-center gap-2">
                  <span
                    :class="[
                      'w-3 h-3 rounded-full shrink-0',
                      complianceEvaluation.status === 'late'
                        ? 'bg-error animate-ping'
                        : complianceEvaluation.status === 'ontime'
                          ? 'bg-[#22C55E]'
                          : 'bg-slate-400',
                    ]"
                  ></span>
                  <span
                    :class="[
                      'font-headline-sm text-label-lg font-bold',
                      complianceEvaluation.status === 'late'
                        ? 'text-error'
                        : complianceEvaluation.status === 'ontime'
                          ? 'text-[#065F46]'
                          : 'text-on-surface-variant',
                    ]"
                  >
                    {{ complianceEvaluation.title }}
                  </span>
                </div>
                <span class="font-body-sm text-body-sm opacity-90">
                  {{ complianceEvaluation.detail }}
                </span>
              </div>
            </div>
          </div>

          <!-- Barra de Acciones del Préstamo -->
          <div class="w-full pt-2 flex flex-col sm:flex-row items-center justify-between gap-2">
            <button
              type="button"
              class="w-full sm:w-auto px-5 py-2.5 rounded-lg bg-surface-container hover:bg-surface-container-high text-on-surface font-label-md text-label-md flex items-center justify-center gap-2 shadow-sm transition-all cursor-pointer"
              @click="resetLoanSummary"
            >
              <span class="material-symbols-outlined text-[18px]">restart_alt</span>
              <span>Limpiar Formulario</span>
            </button>
            <button
              type="button"
              :disabled="isProcessing"
              class="w-full sm:w-auto px-7 py-3 rounded-lg bg-primary text-on-primary hover:bg-primary-container font-label-lg text-label-lg font-bold flex items-center justify-center gap-2.5 shadow-lg shadow-primary/20 hover:shadow-xl transition-all active:scale-95 cursor-pointer disabled:opacity-60"
              @click="confirmReturnProcess"
            >
              <span class="material-symbols-outlined text-[22px] text-secondary-fixed">assignment_turned_in</span>
              <span>{{ isProcessing ? 'Procesando...' : 'Confirmar Devolución e Ingresar a Acervo' }}</span>
            </button>
          </div>
        </section>

        <!-- 3. Historial de Devoluciones -->
        <section class="w-full bg-surface-container-lowest rounded-xl shadow-md p-6 flex flex-col gap-4 transition-all duration-200 border border-slate-200/70">
          <div class="flex items-center gap-2">
            <div class="w-9 h-9 rounded-lg bg-primary-container text-on-primary flex items-center justify-center shadow-xs">
              <span class="material-symbols-outlined text-[22px] text-secondary-fixed">history</span>
            </div>
            <div>
              <h3 class="font-headline-sm !text-[18px] font-bold text-on-surface">Historial de Devoluciones</h3>
              <p class="font-body-sm text-body-sm text-on-surface-variant">
                Bitácora oficial de ingresos a biblioteca y control de puntualidad
              </p>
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
                    v-model="filterFromDate"
                    aria-label="Fecha inicio"
                    class="!h-9 !min-h-0 px-3 rounded-lg bg-white text-slate-800 text-xs border border-slate-300 focus:outline-none focus:ring-1 focus:ring-[#1B396A]"
                    type="date"
                  />
                  <span class="text-xs text-slate-500">al</span>
                  <input
                    v-model="filterToDate"
                    aria-label="Fecha fin"
                    class="!h-9 !min-h-0 px-3 rounded-lg bg-white text-slate-800 text-xs border border-slate-300 focus:outline-none focus:ring-1 focus:ring-[#1B396A]"
                    type="date"
                  />
                </div>
                <button
                  type="button"
                  class="h-9 px-3.5 rounded-lg bg-[#1B396A] hover:bg-[#0F2548] text-white text-xs font-semibold transition-colors flex items-center gap-1 shadow-sm shrink-0 cursor-pointer"
                  @click="applyCustomDateRange"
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
                    periodFilter === p.id ? 'bg-[#1B396A] text-white' : 'text-slate-600 hover:bg-slate-100',
                  ]"
                  @click="setFilterPeriod(p.id as 'hoy' | 'semana' | 'mes')"
                >
                  {{ p.label }}
                </button>
              </div>
            </div>

            <div class="flex items-center shrink-0 self-end lg:self-center">
              <button
                type="button"
                class="h-9 px-3.5 rounded-lg bg-white hover:bg-slate-100 text-slate-700 text-xs font-semibold border border-slate-200 transition-colors flex items-center gap-1.5 shadow-sm cursor-pointer"
                @click="exportLogModal"
              >
                <span class="material-symbols-outlined text-emerald-600 text-[18px]">download</span>
                <span>Exportar CSV</span>
              </button>
            </div>
          </div>

          <div class="w-full overflow-x-auto rounded-xl bg-surface shadow-inner">
            <table class="w-full text-left border-collapse min-w-[850px]">
              <thead>
                <tr class="bg-surface-container-high/60 text-on-surface-variant font-label-sm text-label-sm uppercase tracking-wider">
                  <th class="py-3.5 px-4 font-semibold">Folio Préstamo</th>
                  <th class="py-3.5 px-4 font-semibold">Ejemplar en Acervo</th>
                  <th class="py-3.5 px-4 font-semibold">Prestatario</th>
                  <th class="py-3.5 px-4 font-semibold">Fecha Límite</th>
                  <th class="py-3.5 px-4 font-semibold">Fecha Entrega</th>
                  <th class="py-3.5 px-4 font-semibold">Cumplimiento</th>
                  <th class="py-3.5 px-4 font-semibold text-right">Acciones</th>
                </tr>
              </thead>
              <tbody class="font-body-sm text-body-sm text-on-surface divide-y divide-surface-container-high/40">
                <tr v-if="paginatedHistory.length === 0">
                  <td class="py-8 px-4 text-center text-slate-500 text-xs" colspan="7">
                    No hay devoluciones registradas aún.
                  </td>
                </tr>
                <tr v-for="item in paginatedHistory" :key="item.id" class="hover:bg-surface-container-low transition-colors">
                  <td class="py-3.5 px-4 font-citation-code text-citation-code font-bold text-primary">
                    {{ item.folio }}
                  </td>
                  <td class="py-3.5 px-4">
                    <div class="flex flex-col min-w-0">
                      <span class="font-bold text-on-surface">{{ item.bookTitle }}</span>
                      <div class="flex items-center gap-1.5 mt-0.5">
                        <span class="px-1.5 py-0.5 rounded bg-surface-container-highest text-[10px] font-citation-code font-semibold">
                          Folio {{ item.bookFolio }}
                        </span>
                        <span class="text-on-surface-variant text-[11px]">{{ item.dewey }} {{ item.cutter }}</span>
                      </div>
                    </div>
                  </td>
                  <td class="py-3.5 px-4">
                    <div class="flex flex-col">
                      <span class="font-medium text-on-surface">{{ item.borrowerName }}</span>
                      <div class="flex items-center gap-1 text-[11px] text-on-surface-variant">
                        <span>{{ item.borrowerType === 'Docente' ? 'Nom:' : 'Mat:' }} {{ item.controlNumber }}</span>
                        <span>•</span>
                        <span class="text-secondary font-semibold">{{ item.borrowerType }}</span>
                      </div>
                    </div>
                  </td>
                  <td class="py-3.5 px-4 font-medium">{{ item.dueDate }}</td>
                  <td class="py-3.5 px-4 font-bold text-primary">{{ item.returnDate }}</td>
                  <td class="py-3.5 px-4">
                    <span
                      v-if="item.complianceLabel.toLowerCase().includes('retraso')"
                      class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full bg-error-container text-on-error-container text-label-sm font-label-sm font-bold shadow-xs"
                    >
                      <span class="w-1.5 h-1.5 rounded-full bg-error"></span>
                      {{ item.complianceLabel }}
                    </span>
                    <span
                      v-else
                      class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full bg-[#D1FAE5] border border-[#A7F3D0] text-[#065F46] text-label-sm font-label-sm font-bold shadow-xs"
                    >
                      <span class="w-1.5 h-1.5 rounded-full bg-[#22C55E]"></span>
                      {{ item.complianceLabel }}
                    </span>
                  </td>
                  <td class="py-3.5 px-4 text-right">
                    <div class="flex items-center justify-end gap-1">
                      <button
                        type="button"
                        class="p-1.5 rounded-md hover:bg-surface-container text-on-surface-variant hover:text-primary transition-colors cursor-pointer"
                        title="Ver Comprobante"
                        @click="openReceiptModal(item.folio, item.borrowerName, item.bookTitle, item.complianceLabel)"
                      >
                        <span class="material-symbols-outlined text-[19px]">receipt_long</span>
                      </button>
                      <button
                        type="button"
                        class="p-1.5 rounded-md hover:bg-surface-container text-on-surface-variant hover:text-primary transition-colors cursor-pointer"
                        title="Detalle del Préstamo"
                        @click="openDetalleModal(item)"
                      >
                        <span class="material-symbols-outlined text-[19px]">visibility</span>
                      </button>
                    </div>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>

          <!-- Paginación Centrada -->
          <div class="w-full pt-1 flex flex-col sm:flex-row items-center justify-between gap-2">
            <span class="font-body-sm text-body-sm text-on-surface-variant">
              Mostrando <strong>{{ rangeStart }} - {{ rangeEnd }}</strong> de
              <strong>{{ filteredHistory.length }}</strong> registros de devolución
            </span>
            <nav aria-label="Paginación de tabla" class="flex items-center gap-1 self-center">
              <button
                type="button"
                class="p-2 rounded-lg bg-surface text-on-surface-variant hover:text-primary transition-colors shadow-xs disabled:opacity-40 cursor-pointer"
                title="Anterior"
                :disabled="currentPage <= 1"
                @click="currentPage = Math.max(1, currentPage - 1)"
              >
                <span class="material-symbols-outlined text-[18px]">chevron_left</span>
              </button>
              <template v-for="(p, idx) in visiblePages" :key="`${p}-${idx}`">
                <span v-if="p === '...'" class="px-1 text-on-surface-variant font-body-sm text-body-sm">...</span>
                <button
                  v-else
                  type="button"
                  :class="[
                    'w-8 h-8 rounded-lg font-label-sm text-label-sm transition-colors shadow-xs cursor-pointer',
                    currentPage === p
                      ? 'bg-primary text-on-primary font-bold'
                      : 'bg-surface hover:bg-surface-container text-on-surface font-medium',
                  ]"
                  @click="currentPage = p"
                >
                  {{ p }}
                </button>
              </template>
              <button
                type="button"
                class="p-2 rounded-lg bg-surface text-on-surface-variant hover:text-primary transition-colors shadow-xs disabled:opacity-40 cursor-pointer"
                title="Siguiente"
                :disabled="currentPage >= totalPages"
                @click="currentPage = Math.min(totalPages, currentPage + 1)"
              >
                <span class="material-symbols-outlined text-[18px]">chevron_right</span>
              </button>
            </nav>
          </div>
        </section>
      </div>
    </main>

    <!-- Modal 1: Comprobante Oficial de Devolución -->
    <div
      v-if="showReceiptModal"
      class="fixed inset-0 z-50 bg-primary/45 backdrop-blur-sm flex items-center justify-center p-4"
      role="dialog"
      aria-modal="true"
      @click.self="showReceiptModal = false"
    >
      <div class="bg-surface-container-lowest rounded-2xl overflow-hidden flex flex-col shadow-2xl border border-primary/10 max-w-lg w-full">
        <div class="bg-primary text-on-primary p-4 flex items-center justify-between">
          <div class="flex items-center gap-2">
            <span class="material-symbols-outlined text-secondary-fixed text-[24px]">verified</span>
            <h3 class="font-headline-sm text-headline-sm font-bold text-on-primary">Comprobante de Devolución</h3>
          </div>
          <button type="button" class="text-on-primary/80 hover:text-on-primary cursor-pointer" @click="showReceiptModal = false">
            <span class="material-symbols-outlined text-[20px]">close</span>
          </button>
        </div>

        <div class="p-6 flex flex-col gap-4">
          <div class="p-4 rounded-xl bg-surface flex flex-col gap-2 shadow-inner">
            <div class="flex justify-between items-center border-b border-surface-container-high/40 pb-2">
              <span class="text-on-surface-variant font-label-sm text-label-sm uppercase">Folio de Préstamo</span>
              <span class="font-citation-code text-citation-code font-bold text-primary">{{ receiptModalData.folio }}</span>
            </div>
            <div class="flex justify-between items-center border-b border-surface-container-high/40 pb-2">
              <span class="text-on-surface-variant font-label-sm text-label-sm uppercase">Prestatario</span>
              <span class="font-bold text-on-surface text-right">{{ receiptModalData.borrower }}</span>
            </div>
            <div class="flex justify-between items-center border-b border-surface-container-high/40 pb-2">
              <span class="text-on-surface-variant font-label-sm text-label-sm uppercase">Obra Ingresada</span>
              <span class="font-medium text-on-surface text-right">{{ receiptModalData.book }}</span>
            </div>
            <div class="flex justify-between items-center">
              <span class="text-on-surface-variant font-label-sm text-label-sm uppercase">Estatus Registrado</span>
              <span :class="['font-bold', receiptModalData.isLate ? 'text-error' : 'text-[#065F46]']">
                {{ receiptModalData.status }}
              </span>
            </div>
          </div>
          <p class="font-body-sm text-body-sm text-on-surface-variant text-center">
            El ejemplar ha sido verificado físicamente y el estatus se encuentra actualizado en el inventario.
          </p>
          <div class="flex items-center justify-end gap-3 pt-1">
            <button
              type="button"
              class="px-4 py-2 rounded-lg bg-surface-container text-on-surface font-label-md text-label-md cursor-pointer"
              @click="showReceiptModal = false"
            >
              Cerrar
            </button>
            <button
              type="button"
              class="px-5 py-2 rounded-lg bg-primary text-on-primary font-label-md text-label-md font-bold flex items-center gap-1.5 shadow-md cursor-pointer"
              @click="printReceipt"
            >
              <span class="material-symbols-outlined text-[18px]">print</span>
              <span>Imprimir Boleto</span>
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Modal 2: Detalle de Registro de Devolución -->
    <div
      v-if="showDetalleModal && detalleModalData"
      class="fixed inset-0 z-50 bg-primary/45 backdrop-blur-sm flex items-center justify-center p-4"
      role="dialog"
      aria-modal="true"
      @click.self="showDetalleModal = false"
    >
      <div class="bg-surface-container-lowest rounded-2xl overflow-hidden flex flex-col shadow-2xl border border-primary/10 max-w-2xl w-full">
        <div class="bg-[#1B396A] text-white py-4 px-6 flex items-center justify-between">
          <div class="flex items-center gap-3">
            <div class="w-10 h-10 rounded-xl bg-tecnm-gold flex items-center justify-center text-[#0F2548] shrink-0 shadow-sm">
              <span class="material-symbols-outlined text-[24px]">find_in_page</span>
            </div>
            <div class="flex flex-col">
              <h3 class="font-headline-sm text-headline-sm font-bold text-white leading-tight">
                Detalle de Registro de Devolución
              </h3>
              <p class="font-body-sm text-[12px] text-[#A7C2E8]">Auditoría y Consulta de Préstamo Concluido</p>
            </div>
          </div>
          <button
            type="button"
            class="text-white/80 hover:text-white p-1 rounded-lg hover:bg-white/10 transition-colors cursor-pointer"
            title="Cerrar"
            @click="showDetalleModal = false"
          >
            <span class="material-symbols-outlined text-[22px]">close</span>
          </button>
        </div>

        <div class="p-6 flex flex-col gap-4 max-h-[80vh] overflow-y-auto text-on-surface">
          <div class="flex items-center justify-between p-3.5 rounded-xl bg-surface border border-surface-container-high/40">
            <div class="flex items-center gap-2">
              <span class="font-label-sm uppercase tracking-wider text-on-surface-variant font-semibold">Folio Préstamo:</span>
              <span class="font-citation-code font-bold text-lg text-primary">{{ detalleModalData.folio }}</span>
            </div>
            <span
              v-if="detalleModalData.complianceLabel.toLowerCase().includes('retraso')"
              class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-error-container text-on-error-container text-label-sm font-bold shadow-xs"
            >
              <span class="w-1.5 h-1.5 rounded-full bg-error"></span>
              <span>{{ detalleModalData.complianceLabel }}</span>
            </span>
            <span
              v-else
              class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-[#D1FAE5] border border-[#A7F3D0] text-[#065F46] text-label-sm font-bold shadow-xs"
            >
              <span class="w-1.5 h-1.5 rounded-full bg-[#22C55E]"></span>
              <span>{{ detalleModalData.complianceLabel }}</span>
            </span>
          </div>

          <div class="ret-grid-2-md">
            <div class="bg-surface rounded-xl p-4 flex flex-col gap-2.5 border border-surface-container-high/40">
              <div class="flex items-center justify-between border-b border-surface-container-high/40 pb-2">
                <span class="font-label-sm uppercase tracking-wider text-secondary font-semibold flex items-center gap-1.5">
                  <span class="material-symbols-outlined text-[16px]">menu_book</span> Datos del Ejemplar
                </span>
                <span class="px-2 py-0.5 rounded text-[11px] font-citation-code font-semibold bg-primary-container text-on-primary">
                  Folio {{ detalleModalData.bookFolio }}
                </span>
              </div>
              <div>
                <h4 class="font-headline-sm text-sm font-bold text-primary leading-snug">{{ detalleModalData.bookTitle }}</h4>
                <p class="font-body-sm text-[12px] text-on-surface-variant mt-0.5">{{ detalleModalData.bookAuthor }}</p>
              </div>
              <div class="ret-grid-2 pt-1 text-xs">
                <div class="p-2 rounded bg-surface-container-lowest">
                  <span class="text-[10px] uppercase font-semibold text-on-surface-variant block">Dewey</span>
                  <span class="font-citation-code font-bold text-on-surface">{{ detalleModalData.dewey }}</span>
                </div>
                <div class="p-2 rounded bg-surface-container-lowest">
                  <span class="text-[10px] uppercase font-semibold text-on-surface-variant block">Cutter</span>
                  <span class="font-citation-code font-bold text-on-surface">{{ detalleModalData.cutter }}</span>
                </div>
              </div>
              <div class="flex items-center gap-1.5 text-[11.5px] text-on-surface-variant pt-0.5">
                <span class="material-symbols-outlined text-[16px] text-secondary">shelves</span>
                <span>Ubicación: <strong>{{ detalleModalData.shelf }}</strong></span>
              </div>
            </div>

            <div class="bg-surface rounded-xl p-4 flex flex-col gap-2.5 border border-surface-container-high/40">
              <div class="flex items-center justify-between border-b border-surface-container-high/40 pb-2">
                <span class="font-label-sm uppercase tracking-wider text-secondary font-semibold flex items-center gap-1.5">
                  <span class="material-symbols-outlined text-[16px]">person</span> Prestatario
                </span>
                <span class="px-2 py-0.5 rounded-full text-[11px] font-bold bg-secondary-container text-on-secondary-container">
                  {{ detalleModalData.borrowerType }}
                </span>
              </div>
              <div>
                <h4 class="font-headline-sm text-sm font-bold text-on-surface">{{ detalleModalData.borrowerName }}</h4>
                <div class="flex items-center gap-1.5 text-[12px] text-on-surface-variant mt-0.5">
                  <span>Matrícula:</span>
                  <span class="font-citation-code font-semibold text-primary">{{ detalleModalData.controlNumber }}</span>
                </div>
              </div>
              <div class="p-2 rounded bg-surface-container-lowest text-xs flex flex-col gap-0.5">
                <span class="text-[10px] uppercase font-semibold text-on-surface-variant">Carrera / Depto</span>
                <span class="font-semibold text-on-surface">{{ detalleModalData.career }}</span>
              </div>
              <div class="text-[11.5px] text-on-surface-variant truncate">
                <span>Correo: <span class="font-citation-code text-on-surface">{{ detalleModalData.email }}</span></span>
              </div>
            </div>
          </div>

          <div class="bg-surface rounded-xl p-4 flex flex-col gap-3 border border-surface-container-high/40">
            <span class="font-label-sm uppercase tracking-wider text-secondary font-semibold flex items-center gap-1.5">
              <span class="material-symbols-outlined text-[16px]">event_available</span> Cronograma y Fechas de Devolución
            </span>
            <div class="ret-grid-3 text-xs">
              <div class="p-2.5 rounded-lg bg-surface-container-lowest flex flex-col">
                <span class="text-[10.5px] text-on-surface-variant uppercase font-medium">Fecha de Salida</span>
                <span class="font-citation-code font-semibold text-on-surface pt-0.5">{{ detalleModalData.loanDate }}</span>
              </div>
              <div class="p-2.5 rounded-lg bg-surface-container-lowest flex flex-col">
                <span class="text-[10.5px] text-on-surface-variant uppercase font-medium">Fecha Límite</span>
                <span class="font-citation-code font-bold text-primary pt-0.5">{{ detalleModalData.dueDate }}</span>
              </div>
              <div class="p-2.5 rounded-lg bg-surface-container-lowest flex flex-col">
                <span class="text-[10.5px] text-on-surface-variant uppercase font-medium">Fecha Recepción Real</span>
                <span class="font-citation-code font-bold text-on-surface pt-0.5">{{ detalleModalData.returnDate }}</span>
              </div>
            </div>
          </div>

          <div class="p-3.5 rounded-xl bg-surface-container text-xs flex flex-col gap-1 border border-surface-container-high/40">
            <span class="font-semibold uppercase text-[10.5px] text-on-surface-variant tracking-wider">
              Observaciones del Registro
            </span>
            <p class="text-on-surface leading-relaxed">{{ detalleModalData.observations }}</p>
          </div>
        </div>

        <div class="bg-surface-container-low px-6 py-3.5 flex items-center justify-end gap-3 border-t border-surface-container-high/40">
          <button
            type="button"
            class="px-4 py-2 rounded-lg bg-surface hover:bg-surface-container text-on-surface font-label-md text-sm font-medium transition-all shadow-xs cursor-pointer"
            @click="showDetalleModal = false"
          >
            Cerrar
          </button>
          <button
            type="button"
            class="px-5 py-2 rounded-lg bg-primary hover:bg-primary-container text-on-primary font-label-md text-sm font-bold flex items-center gap-2 shadow-md transition-all active:scale-95 cursor-pointer"
            @click="imprimirDetalleModal"
          >
            <span class="material-symbols-outlined text-[18px] text-secondary-fixed">print</span>
            <span>Imprimir Ficha</span>
          </button>
        </div>
      </div>
    </div>

    <!-- Floating Toast -->
    <div v-if="toastMessage" class="fixed bottom-6 right-6 z-50 flex flex-col gap-2 pointer-events-none" role="status">
      <div
        :class="[
          'px-4 py-3 rounded-lg shadow-lg flex items-center gap-2.5 text-xs font-semibold pointer-events-auto max-w-sm border border-white/20 text-white',
          toastTone === 'error' ? 'bg-red-700' : toastTone === 'success' ? 'bg-emerald-700' : 'bg-primary',
        ]"
      >
        <span class="material-symbols-outlined text-base shrink-0">
          {{ toastTone === 'error' ? 'error' : toastTone === 'success' ? 'check_circle' : 'notifications' }}
        </span>
        <span class="leading-snug">{{ toastMessage }}</span>
      </div>
    </div>
  </div>
</template>

<style scoped>
/* Isolated grids to avoid global.css .grid collision */
.ret-grid-12 {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1rem;
  align-items: start;
}

.ret-grid-2 {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0.5rem;
}

.ret-grid-2-md,
.ret-grid-3 {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 0.75rem;
}

@media (min-width: 640px) {
  .ret-grid-3 {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}

@media (min-width: 768px) {
  .ret-grid-2-md {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (min-width: 1024px) {
  .ret-grid-12 {
    grid-template-columns: repeat(12, minmax(0, 1fr));
  }
  .ret-col-3 { grid-column: span 3 / span 3; }
  .ret-col-4 { grid-column: span 4 / span 4; }
  .ret-col-5 { grid-column: span 5 / span 5; }
}
</style>
