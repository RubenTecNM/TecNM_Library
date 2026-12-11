<script setup lang="ts">
import axios from 'axios'
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useAuth } from '../../../shared/composables/useAuth'
import {
  createBook,
  createShelf,
  createTopic,
  deleteShelf,
  getInventoryMetrics,
  createPublisher,
  getNextAvailableFolio,
  getPublishers,
  getShelfRacks,
  getShelves,
  getTopics,
  searchBooks,
  updateBook,
  updateBookStatus,
  updateShelf,
} from '../api/inventoryApi'
import type {
  BookApiDto,
  BookItem,
  BookStatusKey,
  InventorySearchField,
  InventorySortKey,
  MetricsSummary,
  StatusMeta,
} from '../types/inventory'

const { isReader } = useAuth()

const STATUS_META: Record<BookStatusKey, StatusMeta> = {
  disponible: {
    id: 1,
    key: 'disponible',
    label: 'Disponible',
    cardLabel: 'Disponible',
    statusClass: 'bg-[#D1FAE5] text-[#15803D] border-[#15803D]/30',
    dotClass: 'bg-[#15803D]',
    pillBgClass: 'bg-[#D1FAE5] hover:bg-[#a7f3d0] text-[#15803D] border border-[#15803D]/30',
    badgeBgClass: 'bg-[#15803D]/15',
  },
  prestado: {
    id: 2,
    key: 'prestado',
    label: 'Prestado',
    cardLabel: 'Prestado',
    statusClass: 'bg-[#DBEAFE] text-[#1D4ED8] border-[#1D4ED8]/30',
    dotClass: 'bg-[#1D4ED8]',
    pillBgClass: 'bg-[#DBEAFE] hover:bg-[#bfdbfe] text-[#1D4ED8] border border-[#1D4ED8]/30',
    badgeBgClass: 'bg-[#1D4ED8]/15',
  },
  reparacion: {
    id: 3,
    key: 'reparacion',
    label: 'En reparación',
    cardLabel: 'En reparación',
    statusClass: 'bg-[#FEF3C7] text-[#D97706] border-[#D97706]/30',
    dotClass: 'bg-[#D97706]',
    pillBgClass: 'bg-[#FEF3C7] hover:bg-[#fde68a] text-[#D97706] border border-[#D97706]/30',
    badgeBgClass: 'bg-[#D97706]/15',
  },
  baja: {
    id: 4,
    key: 'baja',
    label: 'En proceso de baja',
    cardLabel: 'Proceso de baja',
    statusClass: 'bg-[#FEE2E2] text-[#DC2626] border-[#DC2626]/30',
    dotClass: 'bg-[#DC2626]',
    pillBgClass: 'bg-[#FEE2E2] hover:bg-[#fecaca] text-[#DC2626] border border-[#DC2626]/30',
    badgeBgClass: 'bg-[#DC2626]/15',
  },
  catalogo: {
    id: 5,
    key: 'catalogo',
    label: 'En catálogo',
    cardLabel: 'En catálogo',
    statusClass: 'bg-[#EDE9FE] text-[#7C3AED] border-[#7C3AED]/30',
    dotClass: 'bg-[#7C3AED]',
    pillBgClass: 'bg-[#EDE9FE] hover:bg-[#ddd6fe] text-[#7C3AED] border border-[#7C3AED]/30',
    badgeBgClass: 'bg-[#7C3AED]/15',
  },
}

const STATUS_BY_ID: Record<number, BookStatusKey> = {
  1: 'disponible',
  2: 'prestado',
  3: 'reparacion',
  4: 'baja',
  5: 'catalogo',
}

const DEFAULT_COVER_STYLES = [
  {
    coverIcon: 'functions',
    coverGradient: 'from-[#0c264d] via-[#001f47] to-[#04142d]',
    coverBorderColor: 'border-l-[#d2a858]',
    coverTagColor: 'text-[#f5d99b]',
    coverSubtitleColor: 'text-[#e0e8f8]',
    coverBarColor: 'bg-[#C5A059]',
    deweyBadgeClass: 'text-primary bg-blue-50 border-blue-100',
  },
  {
    coverIcon: 'precision_manufacturing',
    coverGradient: 'from-[#003b35] via-[#042421] to-[#011413]',
    coverBorderColor: 'border-l-[#C5A059]',
    coverTagColor: 'text-[#6bd8cb]',
    coverSubtitleColor: 'text-[#a9ede4]',
    coverBarColor: 'bg-[#89f5e7]',
    deweyBadgeClass: 'text-primary bg-blue-50 border-blue-100',
  },
  {
    coverIcon: 'local_fire_department',
    coverGradient: 'from-[#3b1900] via-[#241100] to-[#120800]',
    coverBorderColor: 'border-l-[#e6aa3e]',
    coverTagColor: 'text-amber-300',
    coverSubtitleColor: 'text-[#fcd8a2]',
    coverBarColor: 'bg-amber-400',
    deweyBadgeClass: 'text-primary bg-amber-50 border-amber-200',
  },
  {
    coverIcon: 'terminal',
    coverGradient: 'from-[#121e3d] via-[#091326] to-[#040812]',
    coverBorderColor: 'border-l-[#C5A059]',
    coverTagColor: 'text-[#a8c3f8]',
    coverSubtitleColor: 'text-[#cadbff]',
    coverBarColor: 'bg-blue-400',
    deweyBadgeClass: 'text-primary bg-purple-50 border-purple-200',
  },
  {
    coverIcon: 'memory',
    coverGradient: 'from-[#101b3b] via-[#091024] to-[#02050f]',
    coverBorderColor: 'border-l-[#C5A059]',
    coverTagColor: 'text-[#f5d99b]',
    coverSubtitleColor: 'text-[#d6e3ff]',
    coverBarColor: 'bg-[#C5A059]',
    deweyBadgeClass: 'text-primary bg-amber-50 border-amber-200',
  },
  {
    coverIcon: 'mode_heat',
    coverGradient: 'from-[#421b00] via-[#240e00] to-[#120700]',
    coverBorderColor: 'border-l-[#e6a540]',
    coverTagColor: 'text-[#ffd387]',
    coverSubtitleColor: 'text-[#fed699]',
    coverBarColor: 'bg-amber-400',
    deweyBadgeClass: 'text-rose-800 bg-rose-50 border-rose-200',
  },
  {
    coverIcon: 'blur_on',
    coverGradient: 'from-[#021f47] via-[#01142e] to-[#000a17]',
    coverBorderColor: 'border-l-[#C5A059]',
    coverTagColor: 'text-[#f5d99b]',
    coverSubtitleColor: 'text-[#d6e3ff]',
    coverBarColor: 'bg-[#C5A059]',
    deweyBadgeClass: 'text-primary bg-blue-50 border-blue-100',
  },
  {
    coverIcon: 'trending_up',
    coverGradient: 'from-[#3b2a05] via-[#241a02] to-[#120d00]',
    coverBorderColor: 'border-l-[#d2a858]',
    coverTagColor: 'text-[#f5d99b]',
    coverSubtitleColor: 'text-[#f2e1bd]',
    coverBarColor: 'bg-[#C5A059]',
    deweyBadgeClass: 'text-primary bg-amber-50 border-amber-200',
  },
]

const sampleBooks = [
  {
    id: 1,
    title: 'Cálculo de una Variable y Trascendentes Tempranas',
    author: 'James Stewart, Daniel K. Clegg, Saleem Watson',
    shelf: '1.1.1',
    shelfId: 1,
    dewey: 'QA303.2',
    cutter: '.S74 2023',
    note: '8va Edición • Volumen 1 • Cengage Learning',
    folio: '5000',
    available: '6 de 8 copias libres',
    barWidth: 75,
    code: 'QA303.2',
    shortTitle: 'CÁLCULO',
    coverSubtitle: 'Trascendentes',
    coverAuthor: 'J. Stewart',
    coverEdition: '8ª Ed.',
    status: 'disponible',
    recommendation:
      'Obra inventariada para el tronco común en Ciencias Básicas del TecNM Campus Monclova. Ejemplar auditado en el ciclo semestral vigente sin extravíos.',
    topics: ['Cálculo Diferencial e Integral'],
    ...DEFAULT_COVER_STYLES[0],
  },
  {
    id: 2,
    title: 'Mecatrónica: Control Electrónico',
    author: 'William Bolton',
    shelf: '8.2.3',
    shelfId: 2,
    dewey: 'TJ223',
    cutter: '.B65',
    note: '6ta Edición • Control Industrial',
    folio: '5001',
    available: 'En préstamo (1 ejemplar)',
    barWidth: 25,
    code: 'TJ223',
    shortTitle: 'MECATRÓNICA',
    coverSubtitle: 'Control Industrial',
    coverAuthor: 'W. Bolton',
    coverEdition: '6ª Ed.',
    status: 'prestado',
    recommendation:
      'Préstamo activo a estudiante de Ingeniería Mecatrónica. Vencimiento estipulado en mostrador del Edificio A.',
    topics: ['Mecatrónica'],
    ...DEFAULT_COVER_STYLES[1],
  },
  {
    id: 3,
    title: 'Introducción a la Metalurgia Física',
    author: 'Sidney H. Avner',
    shelf: '2.1.4',
    shelfId: 3,
    dewey: 'TN665',
    cutter: '.A86',
    note: 'Edición Especial • Siderurgia',
    folio: '5002',
    available: '3 de 4 copias libres',
    barWidth: 75,
    code: 'TN665',
    shortTitle: 'SIDERURGIA',
    coverSubtitle: 'Metalurgia Acero',
    coverAuthor: 'Avner & Peña',
    coverEdition: 'Ed. Mcv',
    status: 'disponible',
    recommendation:
      'Colección regional insignia del acervo de Monclova. Material de consulta para residencias e industria siderúrgica.',
    topics: ['Siderurgia'],
    ...DEFAULT_COVER_STYLES[2],
  },
  {
    id: 4,
    title: 'Estructuras de Datos y Algoritmos',
    author: 'Mark Allen Weiss',
    shelf: '5.3.2',
    shelfId: 4,
    dewey: 'QA76.73',
    cutter: '.W45',
    note: '4ta Edición 2024 • Software',
    folio: '5003',
    available: 'En revisión de catalogación',
    barWidth: 100,
    code: 'QA76.73',
    shortTitle: 'ESTRUCTURAS',
    coverSubtitle: 'Python & C++',
    coverAuthor: 'M. Weiss',
    coverEdition: 'Pearson',
    status: 'catalogo',
    recommendation:
      'Nuevo título ingresado en catálogo para Ingeniería en Sistemas Computacionales e Informática ITSM.',
    topics: ['Algoritmos y Estructuras de Datos'],
    ...DEFAULT_COVER_STYLES[3],
  },
  {
    id: 5,
    title: 'Análisis de Circuitos en Ingeniería',
    author: 'William H. Hayt',
    shelf: '3.1.2',
    shelfId: 5,
    dewey: 'TK454',
    cutter: '.H39',
    note: '9na Edición • Redes y Señales',
    folio: '5004',
    available: 'En taller de encuadernación',
    barWidth: 40,
    code: 'TK454',
    shortTitle: 'CIRCUITOS',
    coverSubtitle: 'Ingeniería Eléctrica',
    coverAuthor: 'Hayt et al.',
    coverEdition: '9ª Ed.',
    status: 'reparacion',
    recommendation:
      'Ejemplar transferido al taller de encuadernación por desprendimiento de lomo. Entrega estimada en 3 días hábiles.',
    topics: ['Ingeniería Eléctrica'],
    ...DEFAULT_COVER_STYLES[4],
  },
  {
    id: 6,
    title: 'Termodinámica Técnica',
    author: 'Yunus A. Çengel',
    shelf: '7.2.1',
    shelfId: 6,
    dewey: 'TJ265',
    cutter: '.C46',
    note: '9na Edición • Enfoque Industrial',
    folio: '5005',
    available: '0 disponibles (Baja definitiva)',
    barWidth: 10,
    code: 'TJ265',
    shortTitle: 'TERMODINÁMICA',
    coverSubtitle: 'Ingenierías',
    coverAuthor: 'Çengel',
    coverEdition: 'McGraw-Hill',
    status: 'baja',
    recommendation:
      'Propuesta de baja técnica por deterioro físico total. Pendiente acta de Comité de Adquisiciones y Descarte.',
    topics: ['Termodinámica'],
    ...DEFAULT_COVER_STYLES[5],
  },
  {
    id: 7,
    title: 'Física Universitaria Moderna',
    author: 'Hugh D. Young',
    shelf: '1.2.4',
    shelfId: 1,
    dewey: 'QC21.3',
    cutter: '.Y68',
    note: '14va Edición • Volúmenes 1 y 2',
    folio: '5006',
    available: '8 de 10 copias libres',
    barWidth: 80,
    code: 'QC21.3',
    shortTitle: 'FÍSICA',
    coverSubtitle: 'Universitaria',
    coverAuthor: 'Young',
    coverEdition: '14ª Ed.',
    status: 'disponible',
    recommendation:
      'Volumen con alta rotación en sala general de estudio. Sellos y firmas verificados.',
    topics: ['Física'],
    ...DEFAULT_COVER_STYLES[6],
  },
  {
    id: 8,
    title: 'Evaluación de Proyectos',
    author: 'Gabriel Baca Urbina',
    shelf: '4.1.3',
    shelfId: 6,
    dewey: 'HD69.P75',
    cutter: '.B33',
    note: '7ma Edición • Formulación y Evaluación',
    folio: '5007',
    available: '3 de 4 copias libres',
    barWidth: 75,
    code: 'HD69.P75',
    shortTitle: 'PROYECTOS',
    coverSubtitle: 'Inversión & Planta',
    coverAuthor: 'G. Baca',
    coverEdition: '7ª Ed.',
    status: 'disponible',
    recommendation:
      'Libro de texto base para residencias profesionales y materias de formulación de proyectos en Gestión Empresarial e Industrial.',
    topics: ['Administración y Gestión de Proyectos'],
    ...DEFAULT_COVER_STYLES[7],
  },
  {
    id: 9,
    title: 'Inteligencia Artificial: Un Enfoque Moderno',
    author: 'Stuart Russell & Peter Norvig',
    shelf: '3.2.1',
    shelfId: 3,
    dewey: 'QA76.87',
    cutter: '.R87',
    note: '3ra Edición • Pearson Educación',
    folio: '5008',
    available: '4 de 5 copias libres',
    barWidth: 80,
    code: 'QA76.87',
    shortTitle: 'I. ARTIFICIAL',
    coverSubtitle: 'Enfoque Moderno',
    coverAuthor: 'Russell & Norvig',
    coverEdition: '3ª Ed.',
    status: 'disponible',
    recommendation:
      'Texto de referencia para Inteligencia Artificial, Aprendizaje Automático y Sistemas Inteligentes en Ingeniería Informática y Sistemas.',
    topics: ['Inteligencia Artificial y Aprendizaje Automático'],
    coverIcon: 'smart_toy',
    coverGradient: 'from-[#003b35] via-[#042421] to-[#011413]',
    coverBorderColor: 'border-l-[#d2a858]',
    coverTagColor: 'text-[#89f5e7]',
    coverSubtitleColor: 'text-[#eed394]',
    coverBarColor: 'bg-[#89f5e7]',
    deweyBadgeClass: 'text-primary bg-blue-50 border-blue-100',
  },
  {
    id: 10,
    title: 'Química General y Orgánica',
    author: 'Raymond Chang',
    shelf: '6.1.2',
    shelfId: 5,
    dewey: 'QD31.3',
    cutter: '.C43',
    note: '11va Edición • McGraw-Hill',
    folio: '5009',
    available: 'En préstamo (1 ejemplar)',
    barWidth: 25,
    code: 'QD31.3',
    shortTitle: 'QUÍMICA',
    coverSubtitle: 'General y Orgánica',
    coverAuthor: 'R. Chang',
    coverEdition: '11ª Ed.',
    status: 'prestado',
    recommendation:
      'Bibliografía fundamental para Química de tronco común en ingenierías del TecNM Campus Monclova.',
    topics: ['Química'],
    coverIcon: 'science',
    coverGradient: 'from-[#0c264d] via-[#001f47] to-[#04142d]',
    coverBorderColor: 'border-l-[#C5A059]',
    coverTagColor: 'text-[#ecd49c]',
    coverSubtitleColor: 'text-[#cadbff]',
    coverBarColor: 'bg-[#C5A059]',
    deweyBadgeClass: 'text-primary bg-blue-50 border-blue-100',
  },
  {
    id: 11,
    title: 'Investigación de Operaciones',
    author: 'Hamdy A. Taha',
    shelf: '4.3.2',
    shelfId: 6,
    dewey: 'T57.6',
    cutter: '.T34',
    note: '9na Edición • Optimización e Industria',
    folio: '5010',
    available: '5 de 6 copias libres',
    barWidth: 83,
    code: 'T57.6',
    shortTitle: 'OPERACIONES',
    coverSubtitle: 'Investigación & Mod.',
    coverAuthor: 'H. A. Taha',
    coverEdition: '9ª Ed.',
    status: 'disponible',
    recommendation:
      'Obra base para programación lineal, modelos de redes y optimización en Ingeniería Industrial y Gestión Empresarial.',
    topics: ['Investigación de Operaciones'],
    coverIcon: 'analytics',
    coverGradient: 'from-[#3b2a05] via-[#241a02] to-[#120d00]',
    coverBorderColor: 'border-l-[#d2a858]',
    coverTagColor: 'text-[#f5d99b]',
    coverSubtitleColor: 'text-[#f2e1bd]',
    coverBarColor: 'bg-[#C5A059]',
    deweyBadgeClass: 'text-primary bg-amber-50 border-amber-200',
  },
  {
    id: 12,
    title: 'Sistemas Digitales: Principios y Aplicaciones',
    author: 'Ronald J. Tocci, Neal S. Widmer',
    shelf: '2.4.1',
    shelfId: 4,
    dewey: 'TK7868',
    cutter: '.T63',
    note: '10ma Edición • Lógica Digital y Circuitos',
    folio: '5011',
    available: 'En revisión de catalogación',
    barWidth: 100,
    code: 'TK7868',
    shortTitle: 'SISTEMAS DIG.',
    coverSubtitle: 'Lógica y Microproc.',
    coverAuthor: 'R. J. Tocci',
    coverEdition: '10ª Ed.',
    status: 'catalogo',
    recommendation:
      'Ejemplar reciente en revisión catalográfica para Electrónica, Mecatrónica y Sistemas Computacionales.',
    topics: ['Sistemas Digitales'],
    coverIcon: 'memory',
    coverGradient: 'from-[#121e3d] via-[#091326] to-[#040812]',
    coverBorderColor: 'border-l-[#C5A059]',
    coverTagColor: 'text-[#a8c3f8]',
    coverSubtitleColor: 'text-[#cadbff]',
    coverBarColor: 'bg-blue-400',
    deweyBadgeClass: 'text-primary bg-purple-50 border-purple-200',
  },
]

// Datos de respaldo sin API: la nota histórica mezclaba edición y editorial;
// se separan a los campos propios para que el resto de la vista no cambie.
function parseNoteCatalogParts(note: string): { edition: string; publisher: string } {
  const segments = note.split('•').map((s) => s.trim()).filter(Boolean)
  const editionIndex = segments.findIndex((s) => /edici/i.test(s))
  const edition = editionIndex >= 0 ? segments[editionIndex] : 'Sin edición registrada'
  const publisherTokens = ['cengage', 'pearson', 'mcgraw', 'editorial', 'ediciones', 'editores', 'trillas', 'porrúa', 'porrua']
  const publisher =
    segments
      .slice(editionIndex + 1)
      .find((s) => publisherTokens.some((token) => s.toLowerCase().includes(token))) ??
    'Sin editorial registrada'
  return { edition, publisher }
}

const initialBooks: BookItem[] = sampleBooks.map((book) => {
  const parts = parseNoteCatalogParts(book.note)
  return { ...book, edition: parts.edition, publisher: parts.publisher, publisherId: 0 } as BookItem
})

const SEARCH_DEBOUNCE_MS = 220

const books = ref<BookItem[]>([])
const searchKeyword = ref('')
const searchField = ref<InventorySearchField>('all')
const selectedStatus = ref<'all' | BookStatusKey>('all')
const sortBy = ref<InventorySortKey>('dewey')
const layoutMode = ref<'grid' | 'list'>('grid')
const currentPage = ref(1)
const isSubmitting = ref(false)
const isSearching = ref(false)
const searchError = ref('')
const usingApiData = ref(false)

let searchDebounceTimer: ReturnType<typeof setTimeout> | null = null
let activeSearchController: AbortController | null = null
let latestSearchRequestId = 0

const baseMetrics = ref<MetricsSummary>({
  totalBooks: 0,
  availableCount: 0,
  borrowedCount: 0,
  repairCount: 0,
  discardCount: 0,
  catalogCount: 0,
})

// Modals state
const activeBookId = ref<number>(1)
const showFichaModal = ref(false)
const showEditarFichaModal = ref(false)
const showCambiarEstadoModal = ref(false)
const showBajaModal = ref(false)
const showNewBookModal = ref(false)
const showEstanteModal = ref(false)
const showTemasModal = ref(false)
const shelfRacks = ref<{ rackNumber: number; columns: number; levels: number; positions: number }[]>([])
const editingRackNumber = ref<number | null>(null)
const feedbackMessage = ref('')

const estanteCodigo = ref('')
const estanteError = ref('')
const regEstanteSelect = ref<number>(1)
const regColumnaSelect = ref<number>(1)
const regNivelSelect = ref<number>(1)
const temaNombre = ref('')
const temaError = ref('')
const showEditorialModal = ref(false)
const editorialNombre = ref('')
const editorialError = ref('')
const statusError = ref('')
const editError = ref('')
const newBookError = ref('')
const bajaMotivo = ref('')

const DEFAULT_SHELVES: string[] = Array.from({ length: 8 }, (_, rIdx) =>
  Array.from({ length: 3 }, (__, cIdx) =>
    Array.from({ length: 5 }, (___, lIdx) => `${rIdx + 1}.${cIdx + 1}.${lIdx + 1}`),
  ),
).flat(2)

function cleanShelfCode(value: string): string {
  return value.trim().replace(/^Estante\s+/i, '').trim()
}

function parseShelfCoordinates(code: string): [number, number, number] | null {
  const clean = cleanShelfCode(code)
  const parts = clean.split('.').map((p) => p.trim())
  if (parts.length !== 3) return null
  const r = Number.parseInt(parts[0], 10)
  const c = Number.parseInt(parts[1], 10)
  const l = Number.parseInt(parts[2], 10)
  if (Number.isNaN(r) || Number.isNaN(c) || Number.isNaN(l)) return null
  if (!/^\d+$/.test(parts[0]) || !/^\d+$/.test(parts[1]) || !/^\d+$/.test(parts[2])) return null
  return [r, c, l]
}

function compareShelves(a: string, b: string): number {
  const ca = parseShelfCoordinates(a)
  const cb = parseShelfCoordinates(b)
  if (ca && cb) {
    if (ca[0] !== cb[0]) return ca[0] - cb[0]
    if (ca[1] !== cb[1]) return ca[1] - cb[1]
    return ca[2] - cb[2]
  }
  if (ca) return -1
  if (cb) return 1
  return a.localeCompare(b, 'es-MX', { numeric: true })
}

const availableShelves = ref<string[]>([...DEFAULT_SHELVES].sort(compareShelves))

const nextConsecutiveShelfCode = computed<string>(() => {
  const parsed = availableShelves.value
    .map((s) => parseShelfCoordinates(s))
    .filter((coords): coords is [number, number, number] => coords !== null)
  if (parsed.length === 0) return '1.1.1'
  parsed.sort((a, b) => a[0] - b[0] || a[1] - b[1] || a[2] - b[2])
  const [rack, col, level] = parsed[parsed.length - 1]
  if (level < 5) return `${rack}.${col}.${level + 1}`
  if (col < 3) return `${rack}.${col + 1}.1`
  return `${rack + 1}.1.1`
})

async function fetchShelves() {
  try {
    const apiShelves = await getShelves()
    const fromApi = new Set<string>()
    for (const item of apiShelves) {
      const code = cleanShelfCode(item?.name ?? '')
      if (code) {
        fromApi.add(code)
      }
    }
    availableShelves.value = Array.from(fromApi).sort(compareShelves)
  } catch {
    // Mantiene la lista local ordenada si el backend no responde
  }
}

const DEFAULT_TOPICS = [
  'Ingeniería de Software',
  'Bases de Datos',
  'Redes de Computadoras',
  'Algoritmos y Estructuras de Datos',
  'Literatura',
  'Derecho y Legislación',
  'Economía y Finanzas',
  'Energía y Electricidad',
  'Enciclopedias y Diccionarios',
  'Ingeniería Mecánica y Manufactura',
  'Psicología y Desarrollo',
]

const availableTopics = ref<string[]>([...DEFAULT_TOPICS])
const recentTopicChips = ref<string[]>([])
const apiTopicCatalog = ref<{ id: number; name: string }[]>([])

async function fetchTopics() {
  try {
    const apiTopics = await getTopics()
    apiTopicCatalog.value = apiTopics
    const recent: string[] = []
    const seenRecent = new Set<string>()
    for (const item of [...apiTopics].sort((a, b) => b.id - a.id)) {
      const name = item?.name?.trim()
      if (!name) continue
      const key = normalizeOfflineText(name)
      if (!seenRecent.has(key)) {
        seenRecent.add(key)
        recent.push(name)
        if (recent.length === 4) break
      }
    }
    recentTopicChips.value = recent

    const apiNames = Array.from(
      new Set(
        apiTopics
          .map((item) => item?.name?.trim() ?? '')
          .filter((name) => Boolean(name)),
      ),
    )
    availableTopics.value = apiNames.sort((a, b) => a.localeCompare(b, 'es-MX'))
  } catch {
    // Mantiene la lista local de temas si el backend no responde
  }
}

const apiPublisherCatalog = ref<{ id: number; name: string }[]>([])

async function fetchPublishers() {
  try {
    const apiPublishers = await getPublishers()
    apiPublisherCatalog.value = apiPublishers
      .map((item) => ({ id: Number(item.id), name: item?.name?.trim() ?? '' }))
      .filter((item) => item.name && Number.isFinite(item.id))
      .sort((a, b) => a.name.localeCompare(b.name, 'es-MX'))
  } catch {
    // Mantiene el catálogo local si el backend no responde
  }
}

async function resolvePublisherId(publisherName: string): Promise<number | null> {
  const clean = publisherName.trim()
  if (!clean) return null
  if (apiPublisherCatalog.value.length === 0) {
    await fetchPublishers()
  }
  const normalizedTarget = normalizeOfflineText(clean)
  const match = apiPublisherCatalog.value.find(
    (p) => normalizeOfflineText(p.name) === normalizedTarget,
  )
  if (match) return match.id
  try {
    const created = await createPublisher(clean)
    const createdId = Number(created?.id)
    if (Number.isFinite(createdId) && createdId > 0) {
      await fetchPublishers()
      return createdId
    }
  } catch {
    // Sin API se envía el nombre y el backend lo resuelve al guardar
  }
  return null
}

const directStatusSelection = ref<BookStatusKey>('disponible')

const editForm = ref({
  folio: '',
  status: 'disponible' as BookStatusKey,
  title: '',
  author: '',
  edition: '',
  publisher: '',
  note: '',
  dewey: '',
  cutter: '',
  shelf: '',
  topic: '',
  recommendation: '',
})

function normalizeFolioValue(value: string): string {
  return value.trim().replace(/^#+/, '').trim()
}

function computeNextLocalConsecutiveFolio(): string {
  const usedNumbers = new Set<number>()
  for (const book of books.value) {
    const cleaned = normalizeFolioValue(book.folio)
    const num = Number.parseInt(cleaned, 10)
    if (!Number.isNaN(num) && num >= 5000) {
      usedNumbers.add(num)
    }
  }
  let candidate = 5000
  while (usedNumbers.has(candidate)) {
    candidate += 1
  }
  return String(candidate)
}

function folioAlreadyExists(folioCandidate: string, excludeBookId?: number): boolean {
  const cleanCandidate = normalizeFolioValue(folioCandidate).toLowerCase()
  if (!cleanCandidate) return false
  return books.value.some(
    (b) => b.id !== excludeBookId && normalizeFolioValue(b.folio).toLowerCase() === cleanCandidate,
  )
}

const createEmptyNewBookForm = (suggestedFolio?: string) => ({
  folio: suggestedFolio ?? computeNextLocalConsecutiveFolio(),
  isbn: '',
  title: '',
  author: '',
  estantePart: '',
  columnaPart: '',
  nivelPart: '',
  shelf: '1.1.1',
  dewey: '',
  cutter: '',
  topic: '',
  selectedTopics: [] as string[],
  edition: '',
  publisher: '',
  publisherSearch: '',
  note: '',
  status: 'disponible' as BookStatusKey,
})

const filteredTopicChips = computed(() => {
  const term = normalizeOfflineText(newBookForm.value.topic)
  if (!term) {
    return recentTopicChips.value
  }
  const pool = Array.from(new Set([...recentTopicChips.value, ...availableTopics.value]))
  return pool.filter((t) => normalizeOfflineText(t).includes(term)).slice(0, 8)
})

function toggleTopicChip(tema: string) {
  const normalized = normalizeOfflineText(tema)
  const index = newBookForm.value.selectedTopics.findIndex(
    (t) => normalizeOfflineText(t) === normalized,
  )
  if (index >= 0) {
    newBookForm.value.selectedTopics.splice(index, 1)
  } else {
    newBookForm.value.selectedTopics.push(tema)
  }
  newBookForm.value.topic = ''
  newBookError.value = ''
}

function removeSelectedTopic(tema: string) {
  const normalized = normalizeOfflineText(tema)
  newBookForm.value.selectedTopics = newBookForm.value.selectedTopics.filter(
    (t) => normalizeOfflineText(t) !== normalized,
  )
}

function addTypedTopic() {
  const typed = newBookForm.value.topic.trim()
  if (!typed) return
  toggleTopicChip(typed)
}

// Editorial con el mismo patrón de chips que Tema: buscador + sugerencias
// del catálogo; al elegir queda una sola pastilla (quitable). Si se teclea
// un nombre nuevo y se presiona Enter, se usa como editorial nueva.
const filteredPublisherChips = computed(() => {
  const catalog = apiPublisherCatalog.value.map((p) => p.name)
  const term = normalizeOfflineText(newBookForm.value.publisherSearch)
  if (!term) return catalog.slice(0, 8)
  return catalog.filter((n) => normalizeOfflineText(n).includes(term)).slice(0, 8)
})

function selectPublisherChip(name: string) {
  newBookForm.value.publisher = name
  newBookForm.value.publisherSearch = ''
  newBookError.value = ''
}

function removeSelectedPublisher() {
  newBookForm.value.publisher = ''
}

function addTypedPublisher() {
  const typed = newBookForm.value.publisherSearch.trim()
  if (!typed) return
  const match = apiPublisherCatalog.value.find(
    (p) => normalizeOfflineText(p.name) === normalizeOfflineText(typed),
  )
  selectPublisherChip(match?.name ?? typed)
}

const newBookForm = ref(createEmptyNewBookForm())

const activeBook = computed<BookItem | undefined>(() =>
  books.value.find((book) => book.id === activeBookId.value),
)

const displayMetrics = computed<MetricsSummary>(() => baseMetrics.value)

function normalizeOfflineText(value: string): string {
  return value
    .trim()
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
}

const filteredBooks = computed(() => {
  const rawQuery = searchKeyword.value.trim()
  const normalizedQuery = normalizeOfflineText(rawQuery)
  const normalizedFolioQuery = normalizeOfflineText(normalizeFolioValue(rawQuery))
  const tokens = normalizedQuery.split(/\s+/).filter(Boolean)

  const list = books.value.filter((book) => {
    const matchesStatus = selectedStatus.value === 'all' || book.status === selectedStatus.value
    if (!matchesStatus) return false
    if (tokens.length === 0) return true

    const normTitle = normalizeOfflineText(book.title)
    const normDewey = normalizeOfflineText(book.dewey)
    const normFolio = normalizeOfflineText(normalizeFolioValue(book.folio))
    const normAuthor = normalizeOfflineText(book.author)
    const normEdition = normalizeOfflineText(book.edition)
    const normPublisher = normalizeOfflineText(book.publisher)
    const normNote = normalizeOfflineText(book.note)
    const normCutter = normalizeOfflineText(book.cutter)
    const normShelf = normalizeOfflineText(book.shelf)
    const normTopics = normalizeOfflineText(book.topics.join(' '))

    if (searchField.value === 'title') {
      return tokens.every((token) => normTitle.includes(token))
    }
    if (searchField.value === 'dewey') {
      return normDewey.includes(normalizedQuery)
    }
    if (searchField.value === 'folio') {
      return Boolean(normalizedFolioQuery) && normFolio.includes(normalizedFolioQuery)
    }
    if (searchField.value === 'publisher' || searchField.value === 'editorial') {
      return tokens.every((token) => normPublisher.includes(token))
    }
    if (searchField.value === 'edition' || searchField.value === 'edicion') {
      return tokens.every((token) => normEdition.includes(token))
    }

    return tokens.every(
      (token) =>
        normTitle.includes(token) ||
        normDewey.includes(token) ||
        normFolio.includes(token.replace(/^#+/, '')) ||
        normAuthor.includes(token) ||
        normEdition.includes(token) ||
        normPublisher.includes(token) ||
        normNote.includes(token) ||
        normCutter.includes(token) ||
        normShelf.includes(token) ||
        normTopics.includes(token),
    )
  })

  const sorted = [...list]
  if (sortBy.value === 'status') {
    sorted.sort((a, b) => STATUS_META[a.status].id - STATUS_META[b.status].id || a.title.localeCompare(b.title))
  } else if (sortBy.value === 'barcode') {
    sorted.sort((a, b) => {
      const na = Number.parseInt(normalizeFolioValue(a.folio), 10)
      const nb = Number.parseInt(normalizeFolioValue(b.folio), 10)
      if (!Number.isNaN(na) && !Number.isNaN(nb)) return na - nb
      return a.folio.localeCompare(b.folio)
    })
  } else if (sortBy.value === 'relevance') {
    sorted.sort((a, b) => a.title.localeCompare(b.title))
  } else if (sortBy.value === 'dewey') {
    sorted.sort((a, b) => a.dewey.localeCompare(b.dewey))
  }
  return sorted
})

const ITEMS_PER_PAGE = 12

const totalPages = computed(() =>
  Math.max(1, Math.ceil(filteredBooks.value.length / ITEMS_PER_PAGE)),
)

const visiblePageItems = computed<(number | '...')[]>(() => {
  const total = totalPages.value
  const current = currentPage.value
  if (total <= 6) {
    return Array.from({ length: total }, (_, index) => index + 1)
  }
  if (current <= 5 || current === total) {
    return [1, 2, 3, 4, 5, '...', total]
  }
  return [1, 2, 3, 4, '...', current, '...', total]
})

const paginatedBooks = computed(() => {
  const safePage = Math.min(Math.max(1, currentPage.value), totalPages.value)
  const start = (safePage - 1) * ITEMS_PER_PAGE
  return filteredBooks.value.slice(start, start + ITEMS_PER_PAGE)
})

watch(filteredBooks, () => {
  if (currentPage.value > totalPages.value) {
    currentPage.value = totalPages.value
  }
})

function toggleStatusFilter(status: 'all' | BookStatusKey) {
  selectedStatus.value = selectedStatus.value === status ? 'all' : status
}

function availabilityByStatus(status: BookStatusKey): { text: string; width: number } {
  switch (status) {
    case 'disponible':
      return { text: 'Disponible para consulta', width: 80 }
    case 'prestado':
      return { text: 'En préstamo activo', width: 25 }
    case 'reparacion':
      return { text: 'En taller de encuadernación', width: 40 }
    case 'baja':
      return { text: '0 disponibles (Baja)', width: 10 }
    case 'catalogo':
      return { text: 'En revisión de catalogación', width: 100 }
  }
}

function buildShortTitle(title: string): string {
  const words = title.trim().split(/\s+/).filter(Boolean)
  const significant = words.find((word) => word.length > 3) ?? words[0] ?? 'OBRA'
  return significant.replace(/[^a-zA-ZáéíóúÁÉÍÓÚñÑ0-9]/g, '').slice(0, 13).toUpperCase() || 'OBRA'
}

function mapApiBook(item: BookApiDto, idx: number): BookItem {
  const style = DEFAULT_COVER_STYLES[idx % DEFAULT_COVER_STYLES.length]
  const statusId = Number(item.statusId ?? 1)
  const status = STATUS_BY_ID[statusId] ?? 'disponible'
  const title = item.title || 'Sin título'
  const author = item.author || 'Autor institucional'
  const shelfRaw = item.shelfName || 'General'
  const shelfClean = shelfRaw.replace(/^Estante\s+/i, '')
  const dewey = item.dewey || '000'
  const fallbackAvailability = availabilityByStatus(status)
  const topics = Array.isArray(item.topics) ? item.topics : []

  return {
    id: Number(item.id ?? idx + 1),
    title,
    author,
    edition: item.edition || parseNoteCatalogParts(item.note || '').edition,
    publisher: item.publisherName || parseNoteCatalogParts(item.note || '').publisher,
    publisherId: Number(item.publisherId ?? 0),
    note: item.note || 'Acervo institucional TecNM Monclova',
    folio: normalizeFolioValue(item.folio || `${5000 + idx}`),
    dewey,
    cutter: item.cutter || '',
    shelf: shelfClean,
    shelfId: Number(item.shelfId ?? 1),
    status,
    available: item.availableText || fallbackAvailability.text,
    barWidth: Number(item.availabilityPercent ?? fallbackAvailability.width),
    code: dewey,
    shortTitle: buildShortTitle(title),
    coverSubtitle: shelfClean.slice(0, 18),
    coverAuthor: author.split(/[•,]/)[0]?.trim().slice(0, 14) || 'TecNM',
    coverEdition: item.edition || parseNoteCatalogParts(item.note || '').edition,
    recommendation:
      topics.length > 0
        ? `Temas asociados: ${topics.join(', ')}. Ejemplar registrado en la base de datos del Sistema de Biblioteca TecNM Campus Monclova.`
        : 'Ejemplar registrado en la base de datos del Sistema de Biblioteca TecNM Campus Monclova.',
    topics,
    ...style,
  }
}

async function fetchMetrics() {
  try {
    const metrics = await getInventoryMetrics()
    baseMetrics.value = {
      totalBooks: Number(metrics.totalBooks ?? 0),
      availableCount: Number(metrics.availableCount ?? 0),
      borrowedCount: Number(metrics.borrowedCount ?? 0),
      repairCount: Number(metrics.repairCount ?? 0),
      discardCount: Number(metrics.discardCount ?? 0),
      catalogCount: Number(metrics.catalogCount ?? 0),
    }
  } catch {
    // Mantiene métricas base cuando el backend no está accesible
  }
}

async function executeBackendSearch() {
  const requestId = ++latestSearchRequestId

  activeSearchController?.abort()
  const controller = new AbortController()
  activeSearchController = controller

  isSearching.value = true
  searchError.value = ''

  try {
    const results = await searchBooks(
      {
        search: searchKeyword.value,
        field: searchField.value,
        status: selectedStatus.value,
        sortBy: sortBy.value,
      },
      controller.signal,
    )

    if (requestId !== latestSearchRequestId) {
      return
    }

    books.value = results.map((item, idx) => mapApiBook(item, idx))
    usingApiData.value = true
    currentPage.value = 1

    if (books.value.length > 0 && !books.value.some((book) => book.id === activeBookId.value)) {
      activeBookId.value = books.value[0].id
    }
  } catch (error) {
    if (axios.isCancel(error) || (error as { name?: string })?.name === 'AbortError') {
      return
    }

    if (requestId !== latestSearchRequestId) {
      return
    }

    searchError.value = 'No se pudo consultar el inventario en el servidor. Intenta de nuevo.'
  } finally {
    if (requestId === latestSearchRequestId) {
      isSearching.value = false
    }
  }
}

function scheduleRealtimeSearch() {
  if (searchDebounceTimer !== null) {
    clearTimeout(searchDebounceTimer)
  }
  searchDebounceTimer = setTimeout(() => {
    searchDebounceTimer = null
    void executeBackendSearch()
  }, SEARCH_DEBOUNCE_MS)
}

function runImmediateSearch() {
  if (searchDebounceTimer !== null) {
    clearTimeout(searchDebounceTimer)
    searchDebounceTimer = null
  }
  void executeBackendSearch()
}

function setStatusFilter(status: 'all' | BookStatusKey) {
  selectedStatus.value = status
}

function clearSearch() {
  if (!searchKeyword.value) {
    return
  }
  searchKeyword.value = ''
}

function resetFilters() {
  const hadChanges = searchKeyword.value !== '' || selectedStatus.value !== 'all'
  searchKeyword.value = ''
  selectedStatus.value = 'all'
  if (!hadChanges) {
    runImmediateSearch()
  }
}

function openFichaModal(id: number) {
  activeBookId.value = id
  showFichaModal.value = true
}

function closeFichaModal() {
  showFichaModal.value = false
}

function openCambiarEstadoModal() {
  if (!activeBook.value) return
  statusError.value = ''
  if (activeBook.value.status === 'prestado') {
    feedbackMessage.value =
      'Este ejemplar tiene un préstamo activo. Para liberarlo o cambiar su estado, primero registra su devolución en Circulación y Préstamos.'
    return
  }
  // Un ejemplar en proceso de baja puede reactivarse: por defecto se propone Disponible.
  directStatusSelection.value =
    activeBook.value.status === 'baja' ? 'disponible' : activeBook.value.status
  showCambiarEstadoModal.value = true
}

function closeCambiarEstadoModal() {
  statusError.value = ''
  showCambiarEstadoModal.value = false
}

async function applyDirectStatusChange() {
  if (isSubmitting.value || !activeBook.value) return
  statusError.value = ''
  if (activeBook.value.status === 'prestado') {
    statusError.value =
      'Este ejemplar se encuentra en un préstamo activo. Primero registra su devolución en Circulación y Préstamos.'
    return
  }
  if (directStatusSelection.value === 'prestado') {
    statusError.value =
      'No se puede pasar a "Prestado" manualmente desde Inventario. Registra el préstamo a un solicitante en Circulación y Préstamos.'
    return
  }
  if (activeBook.value.status === 'disponible' && directStatusSelection.value === 'catalogo') {
    statusError.value =
      'Un ejemplar disponible no puede pasar a "En catálogo". Ese estatus es para ejemplares recién llegados.'
    return
  }
  if (activeBook.value.status === 'baja' && directStatusSelection.value === 'catalogo') {
    statusError.value =
      'Un ejemplar en proceso de baja solo puede reactivarse a Disponible o En reparación.'
    return
  }
  if (directStatusSelection.value === 'baja') {
    statusError.value =
      'Para dar de baja un ejemplar utiliza el botón "Dar de Baja" indicando el motivo del dictamen.'
    return
  }
  isSubmitting.value = true
  try {
    const newStatus = directStatusSelection.value
    const statusId = STATUS_META[newStatus].id

    try {
      await updateBookStatus(activeBook.value.id, {
        statusId,
        note: activeBook.value.note,
      })
      void fetchMetrics()
    } catch (error) {
      if (axios.isAxiosError(error) && (error.response?.status === 409 || error.response?.status === 400)) {
        const msg = (error.response.data as { message?: string })?.message
        statusError.value = msg || 'No se pudo cambiar el estado del ejemplar.'
        return
      }
    }

    const updatedAvailability = availabilityByStatus(newStatus)
    activeBook.value.status = newStatus
    activeBook.value.available = updatedAvailability.text
    activeBook.value.barWidth = updatedAvailability.width
    feedbackMessage.value = `Estado del ejemplar (Folio ${activeBook.value.folio}) actualizado a "${STATUS_META[newStatus].label}".`
    showCambiarEstadoModal.value = false
  } finally {
    isSubmitting.value = false
  }
}

function openBajaModal() {
  if (!activeBook.value) return
  if (activeBook.value.status === 'prestado') {
    feedbackMessage.value =
      'No se puede dar de baja un ejemplar que está en préstamo activo. Primero registra su devolución en Circulación y Préstamos.'
    return
  }
  bajaMotivo.value = ''
  showBajaModal.value = true
}

function closeBajaModal() {
  showBajaModal.value = false
}

async function confirmBajaEjemplar() {
  if (isSubmitting.value || !activeBook.value) return
  const motivo = bajaMotivo.value.trim()
  if (!motivo) return

  const book = activeBook.value
  isSubmitting.value = true
  try {
    const newStatus: BookStatusKey = 'baja'
    const statusId = STATUS_META[newStatus].id
    const updatedNote = book.note
      ? `${book.note} • Motivo de baja: ${motivo}`
      : `Motivo de baja: ${motivo}`

    try {
      await updateBookStatus(book.id, {
        statusId,
        note: updatedNote,
      })
      await fetchMetrics()
    } catch {
      // Actualiza métricas locales si la API no está conectada
      if (!usingApiData.value && book.status !== 'baja') {
        if (book.status === 'disponible') baseMetrics.value.availableCount = Math.max(0, baseMetrics.value.availableCount - 1)
        if (book.status === 'prestado') baseMetrics.value.borrowedCount = Math.max(0, baseMetrics.value.borrowedCount - 1)
        if (book.status === 'reparacion') baseMetrics.value.repairCount = Math.max(0, baseMetrics.value.repairCount - 1)
        if (book.status === 'catalogo') baseMetrics.value.catalogCount = Math.max(0, baseMetrics.value.catalogCount - 1)
        baseMetrics.value.discardCount += 1
      }
    }

    const updatedAvailability = availabilityByStatus(newStatus)
    book.status = newStatus
    book.note = updatedNote
    book.available = updatedAvailability.text
    book.barWidth = updatedAvailability.width
    book.recommendation = `Dictamen de baja registrado. Motivo: ${motivo}.`
    feedbackMessage.value = `Ejemplar "${book.title}" (Folio ${book.folio}) dado de baja por: ${motivo}.`
    showBajaModal.value = false
  } finally {
    isSubmitting.value = false
  }
}

function openEditarFichaModal() {
  if (!activeBook.value) return
  editError.value = ''
  const currentTopic =
    activeBook.value.topics.map((t) => t.trim()).filter(Boolean).join(', ') ||
    availableTopics.value[0] ||
    'Ingeniería de Software'
  if (currentTopic && !availableTopics.value.includes(currentTopic)) {
    availableTopics.value = [...availableTopics.value, currentTopic].sort((a, b) => a.localeCompare(b, 'es-MX'))
  }
  const currentShelf = cleanShelfCode(activeBook.value.shelf || availableShelves.value[0] || '1.1.1')
  if (currentShelf && !availableShelves.value.includes(currentShelf)) {
    availableShelves.value = [...availableShelves.value, currentShelf].sort(compareShelves)
  }
  editForm.value = {
    folio: activeBook.value.folio,
    status: activeBook.value.status,
    title: activeBook.value.title,
    author: activeBook.value.author,
    edition: activeBook.value.edition,
    publisher: activeBook.value.publisher,
    note: activeBook.value.note,
    dewey: activeBook.value.dewey,
    cutter: activeBook.value.cutter,
    shelf: currentShelf,
    topic: currentTopic,
    recommendation: activeBook.value.recommendation,
  }
  showEditarFichaModal.value = true
}

function closeEditarFichaModal() {
  showEditarFichaModal.value = false
}

async function saveFichaEdits() {
  if (isSubmitting.value || !activeBook.value) return
  isSubmitting.value = true
  try {
    const previousStatus = activeBook.value.status
    const nextStatus = editForm.value.status
    const cleanedFolio = normalizeFolioValue(editForm.value.folio)
    const parsedTopics = editForm.value.topic
      .split(',')
      .map((t) => t.trim())
      .filter(Boolean)

    if (cleanedFolio && folioAlreadyExists(cleanedFolio, activeBook.value.id)) {
      searchError.value = `El folio ${cleanedFolio} ya existe en el inventario. No se permiten folios duplicados.`
      return
    }

    const editEdition = editForm.value.edition.trim()
    const editPublisher = editForm.value.publisher.trim()
    if (!editEdition) {
      editError.value = 'La edición es obligatoria.'
      return
    }
    if (!editPublisher) {
      editError.value = 'La editorial es obligatoria.'
      return
    }

    try {
      const editPublisherId = await resolvePublisherId(editPublisher)
      await updateBook(activeBook.value.id, {
        title: editForm.value.title.trim(),
        author: editForm.value.author.trim(),
        edition: editEdition,
        publisherId: editPublisherId ?? undefined,
        publisherName: editPublisher,
        note: editForm.value.note.trim(),
        folio: cleanedFolio || normalizeFolioValue(activeBook.value.folio),
        dewey: editForm.value.dewey.trim(),
        cutter: editForm.value.cutter.trim(),
        statusId: STATUS_META[nextStatus].id,
        shelfName: editForm.value.shelf.trim(),
        topics: parsedTopics,
      })
      void fetchMetrics()
    } catch (error) {
      if (axios.isAxiosError(error) && (error.response?.status === 409 || error.response?.status === 400)) {
        const msg = (error.response.data as { message?: string })?.message
        editError.value = msg || 'No se pudo actualizar la ficha del ejemplar.'
        return
      }
    }

    activeBook.value.title = editForm.value.title.trim()
    activeBook.value.author = editForm.value.author.trim()
    activeBook.value.edition = editForm.value.edition.trim()
    activeBook.value.publisher = editForm.value.publisher.trim()
    activeBook.value.note = editForm.value.note.trim()
    activeBook.value.dewey = editForm.value.dewey.trim()
    activeBook.value.cutter = editForm.value.cutter.trim()
    activeBook.value.shelf = editForm.value.shelf.trim()
    activeBook.value.topics = parsedTopics
    activeBook.value.status = nextStatus
    activeBook.value.recommendation =
      editForm.value.recommendation.trim() ||
      (parsedTopics.length > 0
        ? `Temas asociados: ${parsedTopics.join(', ')}. Ejemplar registrado en la base de datos del Sistema de Biblioteca TecNM Campus Monclova.`
        : activeBook.value.recommendation)
    activeBook.value.code = activeBook.value.dewey
    activeBook.value.shortTitle = buildShortTitle(activeBook.value.title)

    if (previousStatus !== nextStatus) {
      const updatedAvailability = availabilityByStatus(nextStatus)
      activeBook.value.available = updatedAvailability.text
      activeBook.value.barWidth = updatedAvailability.width
    }

    feedbackMessage.value = `Ficha del ejemplar (Folio ${activeBook.value.folio}) actualizada correctamente.`
    showEditarFichaModal.value = false
  } finally {
    isSubmitting.value = false
  }
}

async function assignUniqueNextFolio() {
  let suggested = computeNextLocalConsecutiveFolio()
  try {
    const apiNext = await getNextAvailableFolio()
    if (apiNext?.nextFolio) {
      const candidate = normalizeFolioValue(apiNext.nextFolio)
      if (!folioAlreadyExists(candidate)) {
        suggested = candidate
      }
    }
  } catch {
    // Usa el siguiente consecutivo disponible local >= 5000
  }
  newBookForm.value = createEmptyNewBookForm(suggested)
}

function openNewBookModal() {
  newBookError.value = ''
  newBookForm.value = createEmptyNewBookForm()
  showNewBookModal.value = true
  void assignUniqueNextFolio()
}

function closeNewBookModal() {
  newBookError.value = ''
  showNewBookModal.value = false
}

function formatIsbn13(raw: string): string {
  const digits = raw.replace(/\D/g, '').slice(0, 13)
  const parts: string[] = []
  if (digits.length > 0) parts.push(digits.slice(0, 3))
  if (digits.length > 3) parts.push(digits.slice(3, 5))
  if (digits.length > 5) parts.push(digits.slice(5, 10))
  if (digits.length > 10) parts.push(digits.slice(10, 12))
  if (digits.length > 12) parts.push(digits.slice(12, 13))
  return parts.join('-')
}

function onIsbnKeydown(event: KeyboardEvent) {
  if (event.ctrlKey || event.metaKey || event.altKey) return
  const allowedKeys = ['Backspace', 'Delete', 'Tab', 'ArrowLeft', 'ArrowRight', 'Home', 'End', 'Enter']
  if (allowedKeys.includes(event.key)) return
  if (!/^\d$/.test(event.key)) {
    event.preventDefault()
    return
  }
  const input = event.target as HTMLInputElement
  const hasSelection = (input.selectionStart ?? 0) !== (input.selectionEnd ?? 0)
  const currentDigits = newBookForm.value.isbn.replace(/\D/g, '')
  if (currentDigits.length >= 13 && !hasSelection) {
    event.preventDefault()
  }
}

function onIsbnInput(event: Event) {
  const input = event.target as HTMLInputElement
  const formatted = formatIsbn13(input.value)
  newBookForm.value.isbn = formatted
  if (input.value !== formatted) {
    input.value = formatted
  }
  newBookError.value = ''
}

function onDeweyInput(event: Event) {
  const input = event.target as HTMLInputElement
  const cleaned = input.value.replace(/[^a-zA-Z0-9]/g, '').slice(0, 10)
  newBookForm.value.dewey = cleaned
  if (input.value !== cleaned) {
    input.value = cleaned
  }
  newBookError.value = ''
}

function onCutterInput(event: Event) {
  const input = event.target as HTMLInputElement
  const cleaned = input.value.replace(/[^a-zA-Z0-9]/g, '').slice(0, 10)
  newBookForm.value.cutter = cleaned
  if (input.value !== cleaned) {
    input.value = cleaned
  }
  newBookError.value = ''
}

async function resolveTopicId(topicName: string): Promise<number | null> {
  if (apiTopicCatalog.value.length === 0) {
    try {
      apiTopicCatalog.value = await getTopics()
    } catch {
      // Mantiene el catálogo actual si el backend no responde
    }
  }
  const normalizedTarget = normalizeOfflineText(topicName)
  if (!normalizedTarget) return null
  const match = apiTopicCatalog.value.find(
    (t) => normalizeOfflineText(t.name) === normalizedTarget,
  )
  return match?.id ?? null
}

async function saveNewBook(keepOpen = false) {
  if (isSubmitting.value) return
  newBookError.value = ''

  const title = newBookForm.value.title.trim()
  const author = newBookForm.value.author.trim()
  if (!title || !author) return

  const edition = newBookForm.value.edition.trim()
  if (!edition) {
    newBookError.value = 'La edición es obligatoria (ej. 8va Edición).'
    return
  }

  const publisherName = newBookForm.value.publisher.trim()
  if (!publisherName) {
    newBookError.value = 'La editorial es obligatoria. Selecciona una de las sugerencias o escribe una nueva y presiona Enter.'
    return
  }

  const isbnDigits = newBookForm.value.isbn.replace(/\D/g, '')
  if (isbnDigits.length !== 13) {
    newBookError.value = 'El ISBN debe contener exactamente 13 dígitos numéricos.'
    return
  }

  const estanteStr = String(newBookForm.value.estantePart ?? '').trim()
  const columnaStr = String(newBookForm.value.columnaPart ?? '').trim()
  const nivelStr = String(newBookForm.value.nivelPart ?? '').trim()
  if (!estanteStr || !columnaStr || !nivelStr) {
    newBookError.value = 'La posición seleccionada no existe'
    return
  }

  const shelf = `${estanteStr}.${columnaStr}.${nivelStr}`
  const shelfExists = availableShelves.value.some((s) => cleanShelfCode(s) === shelf)
  if (!shelfExists) {
    newBookError.value = 'La posición seleccionada no existe'
    return
  }

  const dewey = newBookForm.value.dewey.replace(/[^a-zA-Z0-9]/g, '').slice(0, 10)
  const cutter = newBookForm.value.cutter.replace(/[^a-zA-Z0-9]/g, '').slice(0, 10)
  if (!dewey || !cutter) {
    newBookError.value = 'La Clasificación Dewey y la Clave Cutter son obligatorias (máximo 10 caracteres alfanuméricos).'
    return
  }

  // Un libro puede tener uno o varios temas: se combinan los chips
  // seleccionados con lo tecleado, sin repetir (comparación normalizada).
  const requestedTopics: string[] = []
  const seenTopicKeys = new Set<string>()
  for (const name of [...newBookForm.value.selectedTopics, newBookForm.value.topic]) {
    const clean = name.trim()
    const key = normalizeOfflineText(clean)
    if (!clean || !key || seenTopicKeys.has(key)) continue
    seenTopicKeys.add(key)
    requestedTopics.push(clean)
  }

  if (requestedTopics.length === 0) {
    newBookError.value = 'El tema es obligatorio. Selecciona uno o más temas del catálogo.'
    return
  }

  const topicIds: number[] = []
  for (const topicName of requestedTopics) {
    const resolvedId = await resolveTopicId(topicName)
    if (resolvedId === null) {
      newBookError.value = `El tema "${topicName}" no existe en el catálogo. Selecciona uno de la lista.`
      return
    }
    if (!topicIds.includes(resolvedId)) topicIds.push(resolvedId)
  }
  const topicId = topicIds[0]

  isSubmitting.value = true
  searchError.value = ''
  try {
    const status = newBookForm.value.status
    const statusId = STATUS_META[status].id
    let folio = normalizeFolioValue(newBookForm.value.folio) || computeNextLocalConsecutiveFolio()

    // Validar que el folio sea >= 5000 y que NO exista ya en el sistema antes de asignarlo
    const numericFolio = Number.parseInt(folio, 10)
    if (Number.isNaN(numericFolio) || numericFolio < 5000 || folioAlreadyExists(folio)) {
      folio = computeNextLocalConsecutiveFolio()
    }

    const parsedTopics = requestedTopics
    const isbnFormatted = formatIsbn13(isbnDigits)
    const rawNote = newBookForm.value.note.trim()
    const note =
      rawNote && isbnFormatted
        ? `${rawNote} • ISBN: ${isbnFormatted}`
        : rawNote || `ISBN: ${isbnFormatted}`
    const availability = availabilityByStatus(status)
    const style = DEFAULT_COVER_STYLES[books.value.length % DEFAULT_COVER_STYLES.length]

    const estanteNumber = Number.parseInt(estanteStr, 10)
    const columnNumber = Number.parseInt(columnaStr, 10)
    const levelNumber = Number.parseInt(nivelStr, 10)
    const initialStatus: 'Disponible' | 'En Catálogo' = status === 'catalogo' ? 'En Catálogo' : 'Disponible'

    let createdId = Math.max(0, ...books.value.map((b) => b.id)) + 1
    let createdShelfId = 1

    try {
      const publisherId = await resolvePublisherId(publisherName)
      const created = await createBook({
        title,
        author,
        edition,
        publisherId: publisherId ?? undefined,
        publisherName,
        note,
        folio,
        isbn: isbnDigits,
        dewey,
        cutter,
        initialStatus,
        estanteNumber,
        columnNumber,
        levelNumber,
        topicId,
        topicIds,
        statusId,
        shelfName: shelf,
        topics: parsedTopics,
      })
      if (created?.id) {
        createdId = Number(created.id)
      }
      if (created?.folio) {
        folio = normalizeFolioValue(created.folio)
      }
      if (created?.shelfId) {
        createdShelfId = Number(created.shelfId)
      }
      void fetchMetrics()
    } catch (error) {
      if (axios.isAxiosError(error) && (error.response?.status === 400 || error.response?.status === 409)) {
        const data = error.response.data as { message?: string; errors?: Record<string, string[]> } | undefined
        const validationMsg = data?.errors
          ? Object.values(data.errors).flat().find(Boolean)
          : undefined
        newBookError.value = data?.message || validationMsg || 'No se pudo registrar el ejemplar.'
        return
      }
      newBookError.value = 'No se pudo registrar el ejemplar en el servidor. Intenta de nuevo.'
      return
    }

    const createdBook: BookItem = {
      id: createdId,
      title,
      author,
      edition,
      publisher: publisherName,
      publisherId: 0,
      note,
      folio,
      dewey,
      cutter,
      shelf,
      shelfId: createdShelfId,
      status,
      available: availability.text,
      barWidth: availability.width,
      code: dewey,
      shortTitle: buildShortTitle(title),
      coverSubtitle: shelf,
      coverAuthor: author.split(/[•,]/)[0]?.trim().slice(0, 14) || 'TecNM',
      coverEdition: edition,
      recommendation:
        parsedTopics.length > 0
          ? `Temas asociados: ${parsedTopics.join(', ')}. Ejemplar incorporado recientemente al acervo físico del TecNM Campus Monclova.`
          : 'Ejemplar incorporado recientemente al acervo físico del TecNM Campus Monclova.',
      topics: parsedTopics,
      ...style,
    }

    books.value.unshift(createdBook)
    feedbackMessage.value = `Ejemplar "${title}" registrado con Folio consecutivo ${folio}.`
    if (!usingApiData.value) {
      baseMetrics.value.totalBooks += 1
    }

    if (keepOpen) {
      await assignUniqueNextFolio()
    } else {
      showNewBookModal.value = false
    }
  } finally {
    isSubmitting.value = false
  }
}

const maxRackNumber = computed(() => shelfRacks.value.reduce((m, r) => Math.max(m, r.rackNumber), 0))

async function fetchShelfRacks() {
  try {
    shelfRacks.value = await getShelfRacks()
  } catch {
    shelfRacks.value = []
  }
}

function getShelfRack(rackNumber: number) {
  return shelfRacks.value.find((r) => r.rackNumber === rackNumber)
}

function shelfHasBooks(rackNumber: number): boolean {
  const prefix = `${rackNumber}.`
  return books.value.some((book) => cleanShelfCode(book.shelf || '').startsWith(prefix))
}

function shelfHasBooksInRemovedPositions(rackNumber: number, columns: number, levels: number): boolean {
  return books.value.some((book) => {
    const coords = parseShelfCoordinates(book.shelf || '')
    if (!coords) return false
    const [r, c, l] = coords
    return r === rackNumber && (c > columns || l > levels)
  })
}

function openEstanteModal(rack?: { rackNumber: number; columns: number; levels: number }) {
  estanteError.value = ''
  if (rack) {
    editingRackNumber.value = rack.rackNumber
    regEstanteSelect.value = rack.rackNumber
    regColumnaSelect.value = rack.columns
    regNivelSelect.value = rack.levels
  } else {
    editingRackNumber.value = null
    regEstanteSelect.value = (maxRackNumber.value || 0) + 1
    regColumnaSelect.value = 3
    regNivelSelect.value = 5
  }
  showEstanteModal.value = true
}

function closeEstanteModal() {
  estanteError.value = ''
  editingRackNumber.value = null
  showEstanteModal.value = false
}

function startEditShelfMode() {
  estanteError.value = ''
  const rack = getShelfRack(maxRackNumber.value) ?? shelfRacks.value[0]
  if (!rack) {
    estanteError.value = 'No hay estantes registrados para editar.'
    return
  }
  editingRackNumber.value = rack.rackNumber
  regEstanteSelect.value = rack.rackNumber
  regColumnaSelect.value = rack.columns
  regNivelSelect.value = rack.levels
}

function startCreateShelfMode() {
  estanteError.value = ''
  editingRackNumber.value = null
  regEstanteSelect.value = (maxRackNumber.value || 0) + 1
  regColumnaSelect.value = 3
  regNivelSelect.value = 5
}

function onEditRackSelected() {
  estanteError.value = ''
  const rack = getShelfRack(Number(regEstanteSelect.value))
  if (!rack) return
  editingRackNumber.value = rack.rackNumber
  regColumnaSelect.value = rack.columns
  regNivelSelect.value = rack.levels
}

async function saveNewEstante() {
  if (isSubmitting.value) return
  estanteError.value = ''

  const rack = Number(regEstanteSelect.value)
  const cols = Number(regColumnaSelect.value)
  const levels = Number(regNivelSelect.value)
  if (!Number.isInteger(rack) || rack < 1 || !Number.isInteger(cols) || cols < 1 || !Number.isInteger(levels) || levels < 1) {
    estanteError.value = 'Ingresa números enteros mayores a 0 para estante, columnas y niveles.'
    return
  }

  if (editingRackNumber.value !== null && shelfHasBooksInRemovedPositions(editingRackNumber.value, cols, levels)) {
    estanteError.value = `No se puede reducir el estante ${editingRackNumber.value} porque hay libros en las posiciones que se quitarían. Reubica los libros antes de guardar.`
    return
  }

  isSubmitting.value = true
  try {
    if (editingRackNumber.value !== null) {
      await updateShelf(editingRackNumber.value, cols, levels)
      feedbackMessage.value = `Estante ${editingRackNumber.value} actualizado (${cols} columnas x ${levels} niveles).`
    } else {
      await createShelf(rack, cols, levels)
      feedbackMessage.value = `Estante ${rack} registrado (${cols} columnas x ${levels} niveles).`
    }
    await Promise.all([fetchShelves(), fetchShelfRacks()])
    showEstanteModal.value = false
  } catch (error) {
    if (axios.isAxiosError(error)) {
      const msg = (error.response?.data as { message?: string })?.message
      estanteError.value = msg || 'No se pudo guardar el estante.'
      return
    }
    estanteError.value = 'No se pudo guardar el estante.'
  } finally {
    isSubmitting.value = false
  }
}

async function confirmDeleteShelf(rackNumber: number) {
  if (isSubmitting.value) return
  if (rackNumber !== maxRackNumber.value) {
    estanteError.value = 'Solo se puede eliminar el último estante registrado.'
    return
  }
  if (shelfHasBooks(rackNumber)) {
    estanteError.value = `No se puede eliminar el estante ${rackNumber} porque tiene libros asignados. Reubica o retira los libros antes de eliminarlo.`
    return
  }
  const ok = window.confirm(`¿Eliminar el estante ${rackNumber}? Esta acción no se puede deshacer.`)
  if (!ok) return
  isSubmitting.value = true
  try {
    await deleteShelf(rackNumber)
    feedbackMessage.value = `Estante ${rackNumber} eliminado correctamente.`
    await Promise.all([fetchShelves(), fetchShelfRacks()])
    closeEstanteModal()
  } catch (error) {
    if (axios.isAxiosError(error)) {
      const msg = (error.response?.data as { message?: string })?.message
      estanteError.value = msg || 'No se pudo eliminar el estante.'
      return
    }
    estanteError.value = 'No se pudo eliminar el estante.'
  } finally {
    isSubmitting.value = false
  }
}

function openTemasModal() {
  temaNombre.value = ''
  temaError.value = ''
  showTemasModal.value = true
}

function closeTemasModal() {
  temaError.value = ''
  showTemasModal.value = false
}

async function saveNewTema() {
  if (isSubmitting.value) return
  temaError.value = ''
  const nombre = temaNombre.value.trim()
  if (!nombre) return

  const normalizedCandidate = normalizeOfflineText(nombre)
  const existingMatch = availableTopics.value.find(
    (t) => normalizeOfflineText(t) === normalizedCandidate,
  )
  if (existingMatch) {
    temaError.value = `El tema "${existingMatch}" ya existe en el catálogo (no se distingue entre mayúsculas, minúsculas o acentos).`
    return
  }

  isSubmitting.value = true
  try {
    let savedName = nombre
    try {
      const created = await createTopic(nombre)
      if (created?.name?.trim()) {
        savedName = created.name.trim()
      }
    } catch (error) {
      if (axios.isAxiosError(error) && (error.response?.status === 409 || error.response?.status === 400)) {
        const msg = (error.response.data as { message?: string })?.message
        temaError.value = msg || `El tema "${nombre}" ya existe en el catálogo.`
        return
      }
    }
    if (!availableTopics.value.some((t) => normalizeOfflineText(t) === normalizeOfflineText(savedName))) {
      availableTopics.value = [...availableTopics.value, savedName].sort((a, b) => a.localeCompare(b, 'es-MX'))
    }
    recentTopicChips.value = [
      savedName,
      ...recentTopicChips.value.filter(
        (t) => normalizeOfflineText(t) !== normalizeOfflineText(savedName),
      ),
    ].slice(0, 4)
    void fetchTopics()
    showTemasModal.value = false
    feedbackMessage.value = `Tema "${savedName}" registrado y disponible en los selectores de Editar Ficha y Nuevo Ejemplar.`
  } finally {
    isSubmitting.value = false
  }
}

function openEditorialModal() {
  editorialNombre.value = ''
  editorialError.value = ''
  void fetchPublishers()
  showEditorialModal.value = true
}

function closeEditorialModal() {
  editorialError.value = ''
  showEditorialModal.value = false
}

async function saveNewEditorial() {
  if (isSubmitting.value) return
  editorialError.value = ''
  const nombre = editorialNombre.value.trim()
  if (!nombre) return

  const normalizedCandidate = normalizeOfflineText(nombre)
  const existingMatch = apiPublisherCatalog.value.find(
    (p) => normalizeOfflineText(p.name) === normalizedCandidate,
  )
  if (existingMatch) {
    editorialError.value = `La editorial "${existingMatch.name}" ya existe en el catálogo (no se distingue entre mayúsculas, minúsculas o acentos).`
    return
  }

  isSubmitting.value = true
  try {
    let savedName = nombre
    try {
      const created = await createPublisher(nombre)
      if (created?.name?.trim()) {
        savedName = created.name.trim()
      }
    } catch (error) {
      if (axios.isAxiosError(error) && (error.response?.status === 409 || error.response?.status === 400)) {
        const msg = (error.response.data as { message?: string })?.message
        editorialError.value = msg || `La editorial "${nombre}" ya existe en el catálogo.`
        return
      }
      editorialError.value = 'No se pudo registrar la editorial en el servidor. Intenta de nuevo.'
      return
    }
    void fetchPublishers()
    showEditorialModal.value = false
    feedbackMessage.value = `Editorial "${savedName}" registrada y disponible en el selector de Editorial al registrar o editar un ejemplar.`
  } finally {
    isSubmitting.value = false
  }
}

function handleEscapeKey(event: KeyboardEvent) {
  if (event.key !== 'Escape') return
  if (showBajaModal.value) {
    closeBajaModal()
  } else if (showCambiarEstadoModal.value) {
    closeCambiarEstadoModal()
  } else if (showEditarFichaModal.value) {
    closeEditarFichaModal()
  } else if (showNewBookModal.value) {
    closeNewBookModal()
  } else if (showEstanteModal.value) {
    closeEstanteModal()
  } else if (showTemasModal.value) {
    closeTemasModal()
  } else if (showEditorialModal.value) {
    closeEditorialModal()
  } else if (showFichaModal.value) {
    closeFichaModal()
  }
}

watch(searchKeyword, (value) => {
  if (!value.trim()) {
    runImmediateSearch()
    return
  }
  scheduleRealtimeSearch()
})

watch([selectedStatus, sortBy, searchField], () => {
  runImmediateSearch()
})

onMounted(() => {
  void Promise.all([executeBackendSearch(), fetchMetrics(), fetchTopics(), fetchPublishers(), fetchShelves(), fetchShelfRacks()])
  window.addEventListener('keydown', handleEscapeKey)
})

onBeforeUnmount(() => {
  if (searchDebounceTimer !== null) {
    clearTimeout(searchDebounceTimer)
  }
  activeSearchController?.abort()
  window.removeEventListener('keydown', handleEscapeKey)
})
</script>

<template>
  <main class="inventory-view w-full flex-1 bg-[#F4F6F9] pb-12">
        <!-- Top Hero Banner Section -->
        <section class="relative w-full bg-gradient-to-r from-[#1B396A] via-[#17325D] to-[#0F2548] px-4 sm:px-8 pt-7 pb-7 text-white shadow-md">
          <div class="max-w-[1720px] mx-auto flex flex-col gap-4">
            <div class="flex flex-col gap-1 max-w-4xl">
              <span class="text-xs font-medium text-white/70 tracking-wide">Módulo de Bibliotecarios</span>
              <div class="flex flex-wrap items-baseline gap-2.5 mt-0.5">
                <h1 class="font-headline-lg !text-[32px] font-extrabold text-white tracking-tight !leading-none">
                  Biblioteca
                </h1>
                <span class="font-headline-md !text-[24px] font-bold text-[#C5A059] tracking-wide">
                  Tec Monclova
                </span>
              </div>
              <p class="text-xs !text-[#C3D5F5] !max-w-3xl leading-relaxed mt-0.5">
                Panel Administrativo de Control y Catalogación del Acervo Físico. Gestione estados de disponibilidad, control técnico de ejemplares, mantenimiento de volúmenes y fichas topográficas Dewey.
              </p>
            </div>

            <!-- Search Box -->
            <div class="bg-white rounded-xl shadow-sm border border-slate-200/80 p-2.5 text-[#1E293B]">
              <form class="flex flex-col sm:flex-row items-stretch gap-2.5" @submit.prevent="runImmediateSearch">
                <div class="relative flex-1 flex items-center">
                  <span
                    :class="[
                      'material-symbols-outlined absolute left-3.5 text-slate-400 text-xl pointer-events-none',
                      isSearching ? 'animate-spin text-[#1B396A]' : '',
                    ]"
                  >
                    {{ isSearching ? 'progress_activity' : 'search' }}
                  </span>
                  <input
                    id="searchKeyword"
                    v-model="searchKeyword"
                    class="inventory-input w-full !h-11 !min-h-0 !pl-11 !pr-10 !py-0 bg-white sm:bg-[#F8FAFC] text-[#1E293B] !text-xs placeholder:text-[#94A3B8] !rounded-lg border border-[#CBD5E1] focus:outline-none focus:ring-2 focus:ring-[#1B396A] focus:bg-white transition-all"
                    placeholder="Buscar por título, autor, especialidad, código Dewey o ID de inventario..."
                    type="text"
                    autocomplete="off"
                    aria-label="Buscar en el inventario"
                  />
                  <button
                    v-if="searchKeyword"
                    class="absolute right-3 p-1 text-slate-400 hover:text-[#1E293B] rounded-full transition-colors"
                    title="Borrar búsqueda"
                    type="button"
                    @click="clearSearch"
                  >
                    <span class="material-symbols-outlined text-base">cancel</span>
                  </button>
                </div>
                <button
                  class="h-11 px-7 bg-[#1B396A] hover:bg-[#244B88] text-white text-xs font-bold rounded-lg transition-all flex items-center justify-center gap-2 shadow-sm shrink-0 active:scale-[0.98]"
                  type="submit"
                >
                  <span class="material-symbols-outlined text-[#C5A059] text-lg">search</span>
                  <span>Buscar</span>
                </button>
              </form>
            </div>
          </div>
        </section>

        <!-- 6 KPI Metric Cards -->
        <section class="w-full px-4 sm:px-8 pt-6 pb-2 relative z-20">
          <div class="max-w-[1720px] mx-auto inventory-metrics-grid">
            <!-- 1. Total -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-xl shadow-sm border text-left flex items-center gap-3.5 hover:border-[#1B396A]/40 transition-all cursor-pointer',
                selectedStatus === 'all' ? 'border-[#1B396A]/50 ring-2 ring-[#1B396A]/15' : 'border-[#E2E8F0]',
              ]"
              @click="setStatusFilter('all')"
            >
              <div class="w-11 h-11 rounded-lg bg-[#EBF3FF] text-[#1B396A] flex items-center justify-center shrink-0 shadow-sm">
                <span class="material-symbols-outlined text-[24px]">menu_book</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md !text-[26px] font-bold text-[#1E293B] leading-none">
                  {{ displayMetrics.totalBooks.toLocaleString('es-MX') }}
                </span>
                <span class="text-[11px] font-semibold text-[#64748B] uppercase tracking-wider mt-1">
                  Total Ejemplares
                </span>
              </div>
            </button>

            <!-- 2. Disponibles -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-xl shadow-sm border text-left flex items-center gap-3.5 hover:border-emerald-400/50 transition-all cursor-pointer',
                selectedStatus === 'disponible' ? 'border-[#15803D] ring-2 ring-[#15803D]/20' : 'border-[#E2E8F0]',
              ]"
              @click="toggleStatusFilter('disponible')"
            >
              <div class="w-11 h-11 rounded-lg bg-[#D1FAE5] text-[#15803D] flex items-center justify-center shrink-0 shadow-sm">
                <span class="material-symbols-outlined text-[24px]">check_circle</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md !text-[26px] font-bold text-[#1E293B] leading-none">
                  {{ displayMetrics.availableCount.toLocaleString('es-MX') }}
                </span>
                <span class="text-[11px] font-semibold text-[#64748B] uppercase tracking-wider mt-1">
                  Disponibles
                </span>
              </div>
            </button>

            <!-- 3. Prestados -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-xl shadow-sm border text-left flex items-center gap-3.5 hover:border-blue-400/50 transition-all cursor-pointer',
                selectedStatus === 'prestado' ? 'border-[#1D4ED8] ring-2 ring-[#1D4ED8]/20' : 'border-[#E2E8F0]',
              ]"
              @click="toggleStatusFilter('prestado')"
            >
              <div class="w-11 h-11 rounded-lg bg-[#E0F2FE] text-[#1D4ED8] flex items-center justify-center shrink-0 shadow-sm">
                <span class="material-symbols-outlined text-[24px]">sync_alt</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md !text-[26px] font-bold text-[#1E293B] leading-none">
                  {{ displayMetrics.borrowedCount.toLocaleString('es-MX') }}
                </span>
                <span class="text-[11px] font-semibold text-[#64748B] uppercase tracking-wider mt-1">
                  Prestados
                </span>
              </div>
            </button>

            <!-- 4. En Reparación -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-xl shadow-sm border text-left flex items-center gap-3.5 hover:border-amber-400/50 transition-all cursor-pointer',
                selectedStatus === 'reparacion' ? 'border-[#D97706] ring-2 ring-[#D97706]/20' : 'border-[#E2E8F0]',
              ]"
              @click="toggleStatusFilter('reparacion')"
            >
              <div class="w-11 h-11 rounded-lg bg-[#FEF3C7] text-[#D97706] flex items-center justify-center shrink-0 shadow-sm">
                <span class="material-symbols-outlined text-[24px]">build_circle</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md !text-[26px] font-bold text-[#1E293B] leading-none">
                  {{ displayMetrics.repairCount.toLocaleString('es-MX') }}
                </span>
                <span class="text-[11px] font-semibold text-[#64748B] uppercase tracking-wider mt-1">
                  En Reparación
                </span>
              </div>
            </button>

            <!-- 5. En Baja -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-xl shadow-sm border text-left flex items-center gap-3.5 hover:border-rose-400/50 transition-all cursor-pointer',
                selectedStatus === 'baja' ? 'border-[#DC2626] ring-2 ring-[#DC2626]/20' : 'border-[#E2E8F0]',
              ]"
              @click="toggleStatusFilter('baja')"
            >
              <div class="w-11 h-11 rounded-lg bg-[#FEE2E2] text-[#DC2626] flex items-center justify-center shrink-0 shadow-sm">
                <span class="material-symbols-outlined text-[24px]">archive</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md !text-[26px] font-bold text-[#1E293B] leading-none">
                  {{ displayMetrics.discardCount.toLocaleString('es-MX') }}
                </span>
                <span class="text-[11px] font-semibold text-[#64748B] uppercase tracking-wider mt-1">
                  En Baja
                </span>
              </div>
            </button>

            <!-- 6. En Catálogo -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-xl shadow-sm border text-left flex items-center gap-3.5 hover:border-purple-400/50 transition-all cursor-pointer',
                selectedStatus === 'catalogo' ? 'border-[#7C3AED] ring-2 ring-[#7C3AED]/20' : 'border-[#E2E8F0]',
              ]"
              @click="toggleStatusFilter('catalogo')"
            >
              <div class="w-11 h-11 rounded-lg bg-[#EDE9FE] text-[#7C3AED] flex items-center justify-center shrink-0 shadow-sm">
                <span class="material-symbols-outlined text-[24px]">auto_stories</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md !text-[26px] font-bold text-[#1E293B] leading-none">
                  {{ displayMetrics.catalogCount.toLocaleString('es-MX') }}
                </span>
                <span class="text-[11px] font-semibold text-[#64748B] uppercase tracking-wider mt-1">
                  En Catálogo
                </span>
              </div>
            </button>
          </div>
        </section>

        <!-- Main Content & Catalog -->
        <section class="w-full px-4 sm:px-8 py-5">
          <div class="max-w-[1720px] mx-auto flex flex-col gap-5">
            <!-- Action Bar (oculto para rol Lector) -->
            <div v-if="!isReader" class="inventory-actions-grid w-full">
              <button
                type="button"
                class="h-11 px-5 bg-[#1B396A] hover:bg-[#244B88] text-white rounded-lg text-xs font-semibold flex items-center justify-center gap-2 shadow-sm transition-all active:scale-[0.99]"
                @click="openNewBookModal"
              >
                <span class="material-symbols-outlined text-[19px] text-[#C5A059]">add_circle</span>
                <span>+ Registrar Nuevo Ejemplar</span>
              </button>
              <button
                type="button"
                class="h-11 px-5 bg-[#1B396A] hover:bg-[#244B88] text-white rounded-lg text-xs font-semibold flex items-center justify-center gap-2 shadow-sm transition-all active:scale-[0.99]"
                @click="openEstanteModal()"
              >
                <span class="material-symbols-outlined text-[19px] text-[#C5A059]">shelves</span>
                <span>+ Registrar Estante</span>
              </button>
              <button
                type="button"
                class="h-11 px-5 bg-[#1B396A] hover:bg-[#244B88] text-white rounded-lg text-xs font-semibold flex items-center justify-center gap-2 shadow-sm transition-all active:scale-[0.99]"
                @click="openTemasModal"
              >
                <span class="material-symbols-outlined text-[19px] text-[#C5A059]">label</span>
                <span>+ Registrar Temas</span>
              </button>
              <button
                type="button"
                class="h-11 px-5 bg-[#1B396A] hover:bg-[#244B88] text-white rounded-lg text-xs font-semibold flex items-center justify-center gap-2 shadow-sm transition-all active:scale-[0.99]"
                @click="openEditorialModal"
              >
                <span class="material-symbols-outlined text-[19px] text-[#C5A059]">local_library</span>
                <span>+ Registrar Editorial</span>
              </button>
            </div>

            <!-- Search Error Banner -->
            <div
              v-if="searchError"
              class="px-4 py-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs font-medium flex items-center justify-between gap-3"
              role="alert"
            >
              <span class="flex items-center gap-2">
                <span class="material-symbols-outlined text-[18px]">error</span>
                <span>{{ searchError }}</span>
              </span>
              <button
                type="button"
                class="px-2.5 py-1 rounded-lg bg-rose-100 hover:bg-rose-200 font-semibold transition-colors"
                @click="runImmediateSearch"
              >
                Reintentar
              </button>
            </div>

            <!-- Feedback Banner -->
            <div
              v-if="feedbackMessage"
              class="px-4 py-3 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 text-xs font-medium flex items-center justify-between gap-3"
              role="status"
            >
              <span class="flex items-center gap-2">
                <span class="material-symbols-outlined text-[18px]">check_circle</span>
                <span>{{ feedbackMessage }}</span>
              </span>
              <button
                type="button"
                class="p-1 rounded hover:bg-emerald-100"
                aria-label="Cerrar aviso"
                @click="feedbackMessage = ''"
              >
                <span class="material-symbols-outlined text-[16px]">close</span>
              </button>
            </div>

            <!-- Empty state when search/filter matches 0 books -->
            <div
              v-if="filteredBooks.length === 0"
              class="bg-white rounded-2xl p-10 border border-slate-200 text-center flex flex-col items-center gap-3 shadow-sm"
            >
              <span class="material-symbols-outlined text-4xl text-slate-400">search_off</span>
              <p class="font-headline-sm text-base text-primary font-bold">
                No se encontraron ejemplares con los filtros actuales
              </p>
              <p class="text-xs !text-slate-500">
                Prueba con otro término de búsqueda o restablece el filtro de estado.
              </p>
              <button
                type="button"
                class="mt-1 px-4 py-2 bg-primary text-white rounded-lg text-xs font-semibold hover:bg-[#184580] transition-colors"
                @click="resetFilters"
              >
                Mostrar todo el inventario
              </button>
            </div>

            <!-- 4-Column Responsive Grid or 1-Column List -->
            <div
              v-else
              :class="[
                'transition-all duration-300',
                layoutMode === 'list' ? 'inventory-books-list' : 'inventory-books-grid',
              ]"
            >
              <article
                v-for="book in paginatedBooks"
                :key="book.id"
                class="book-card group relative bg-white rounded-xl p-4 shadow-sm hover:shadow-md border border-[#E2E8F0] hover:border-[#C5A059]/60 cursor-pointer flex flex-col justify-between transition-all"
                @click="openFichaModal(book.id)"
              >
                <div>
                  <div class="flex items-center justify-between mb-3">
                    <span
                      :class="[
                        'px-2.5 py-0.5 rounded-full text-[11px] font-bold border flex items-center gap-1.5',
                        STATUS_META[book.status].statusClass,
                      ]"
                    >
                      <span :class="['w-1.5 h-1.5 rounded-full', STATUS_META[book.status].dotClass]"></span>
                      <span>{{ STATUS_META[book.status].cardLabel }}</span>
                    </span>
                    <span class="text-[11px] font-bold text-[#1B396A] bg-slate-100 px-2 py-0.5 rounded font-mono">
                      #{{ book.folio }}
                    </span>
                  </div>

                  <div class="flex gap-3 items-start">
                    <div class="book-stage shrink-0">
                      <div
                        :class="[
                          'book-cover-3d relative w-[72px] h-[106px] rounded-r-md rounded-l-[2px] shadow-sm bg-gradient-to-br flex flex-col justify-between p-1.5 text-white border-l-4 border-y border-r border-white/20 overflow-hidden',
                          book.coverGradient,
                          book.coverBorderColor,
                          book.status === 'baja' ? 'opacity-90' : '',
                        ]"
                      >
                        <div class="book-spine-lighting absolute inset-0 pointer-events-none z-20"></div>
                        <div class="relative z-10 flex justify-between items-start">
                          <span :class="['text-[7px] font-bold tracking-widest font-mono', book.coverTagColor]">
                            ITSM
                          </span>
                          <span :class="['material-symbols-outlined text-[10px]', book.coverTagColor]">
                            {{ book.coverIcon }}
                          </span>
                        </div>
                        <div class="relative z-10 my-auto text-center">
                          <p
                            :class="[
                              'font-headline-sm text-[8.5px] leading-tight font-extrabold tracking-wider',
                              book.id === 2 ? '!text-white' : 'gold-foil-text',
                            ]"
                          >
                            {{ book.shortTitle }}
                          </p>
                          <p :class="['text-[6px] tracking-tight mt-0.5 truncate', book.coverSubtitleColor]">
                            {{ book.coverSubtitle }}
                          </p>
                          <div :class="['w-5 h-0.5 mx-auto mt-0.5 rounded-full', book.coverBarColor]"></div>
                        </div>
                        <div class="relative z-10 flex items-center justify-between text-[6px] text-white/80 border-t border-white/15 pt-0.5 font-mono">
                          <span class="truncate max-w-[40px]">{{ book.coverAuthor }}</span>
                          <span>{{ book.coverEdition }}</span>
                        </div>
                      </div>
                    </div>

                    <div class="flex flex-col min-w-0 flex-1">
                      <h3 class="font-headline-sm !text-[13px] leading-snug text-[#1E293B] group-hover:text-[#1B396A] line-clamp-2 transition-colors font-semibold">
                        {{ book.title }}
                      </h3>
                      <p class="text-[11px] !text-[#64748B] mt-0.5 line-clamp-1">
                        <span class="font-semibold text-[#1E293B]">Autor:</span> {{ book.author }}
                      </p>
                      <p class="text-[10px] !text-[#64748B] mt-1 line-clamp-1">
                        {{ book.note }}
                      </p>
                      <div class="mt-2 flex flex-wrap items-center gap-1">
                        <span
                          :class="[
                            'text-[10px] font-semibold px-1.5 py-0.5 rounded font-mono',
                            book.deweyBadgeClass,
                          ]"
                        >
                          Dewey: {{ book.dewey }}
                        </span>
                        <span class="text-[10px] text-[#334155] bg-slate-100 px-1.5 py-0.5 rounded font-mono">
                          Cutter: {{ book.cutter }}
                        </span>
                      </div>
                    </div>
                  </div>
                </div>

                <div class="mt-3 pt-2 border-t border-slate-100 flex items-center justify-between text-[#64748B]">
                  <div class="flex items-center gap-1 text-[11px] min-w-0">
                    <span
                      :class="[
                        'material-symbols-outlined text-[14px] shrink-0',
                        book.status === 'baja' ? 'text-rose-600' : 'text-[#C5A059]',
                      ]"
                    >
                      shelves
                    </span>
                    <span class="font-medium text-[#1E293B] truncate">Estante {{ book.shelf }}</span>
                  </div>
                  <button
                    type="button"
                    class="px-2.5 py-0.5 rounded-md border border-[#CBD5E1] hover:border-[#1B396A] hover:bg-[#EBF3FF] text-[#1B396A] font-semibold text-[11px] transition-all flex items-center gap-1 shrink-0"
                    @click.stop="openFichaModal(book.id)"
                  >
                    <span>Ficha</span>
                    <span class="material-symbols-outlined text-[13px]">arrow_forward</span>
                  </button>
                </div>
              </article>
            </div>

            <!-- Pagination Strip -->
            <div
              v-if="filteredBooks.length > 0"
              class="mt-8 flex flex-col md:flex-row items-center justify-center gap-4 pt-5 border-t border-slate-200"
            >
              <div class="flex items-center justify-center flex-wrap gap-1.5">
                <button
                  type="button"
                  class="w-9 h-9 rounded-lg bg-white border border-slate-200 hover:bg-slate-50 text-slate-500 disabled:opacity-40 flex items-center justify-center cursor-pointer disabled:cursor-not-allowed"
                  :disabled="currentPage <= 1"
                  aria-label="Página anterior"
                  @click="currentPage = Math.max(1, currentPage - 1)"
                >
                  <span class="material-symbols-outlined text-base">chevron_left</span>
                </button>
                <template v-for="(item, idx) in visiblePageItems" :key="`${item}-${idx}`">
                  <span
                    v-if="item === '...'"
                    class="w-9 h-9 rounded-lg bg-white border border-slate-200 text-slate-600 font-label-md text-xs font-bold flex items-center justify-center select-none"
                  >
                    ...
                  </span>
                  <button
                    v-else
                    type="button"
                    :class="[
                      'w-9 h-9 rounded-lg font-label-md text-xs transition-colors cursor-pointer',
                      currentPage === item
                        ? 'bg-primary text-white font-bold shadow-sm'
                        : 'bg-white hover:bg-slate-100 text-slate-700 border border-slate-200',
                    ]"
                    @click="currentPage = item"
                  >
                    {{ item }}
                  </button>
                </template>
                <button
                  type="button"
                  class="w-9 h-9 rounded-lg bg-white border border-slate-200 hover:bg-slate-50 text-slate-700 disabled:opacity-40 flex items-center justify-center cursor-pointer disabled:cursor-not-allowed"
                  :disabled="currentPage >= totalPages"
                  aria-label="Página siguiente"
                  @click="currentPage = Math.min(totalPages, currentPage + 1)"
                >
                  <span class="material-symbols-outlined text-base">chevron_right</span>
                </button>
                <span class="ml-3 font-body-sm text-xs text-slate-500 font-medium">
                  Página {{ currentPage }} de {{ totalPages }} (Mostrando {{ paginatedBooks.length }} de {{ filteredBooks.length }} ejemplares)
                </span>
              </div>
            </div>
          </div>
        </section>

        <!-- Modal: Ficha Técnica y Control de Ejemplar -->
        <div
          v-if="showFichaModal && activeBook"
          class="fixed inset-0 z-50 bg-[#001838]/70 backdrop-blur-sm flex items-center justify-center p-4 transition-all"
          role="dialog"
          aria-modal="true"
          aria-labelledby="fichaModalTitle"
          @click.self="closeFichaModal"
        >
          <div class="bg-white max-w-2xl w-full rounded-2xl shadow-2xl border border-slate-200 flex flex-col overflow-hidden max-h-[90vh]">
            <div class="bg-[#002351] text-white px-6 py-4 flex items-center justify-between border-b border-[#C5A059]/40">
              <div class="flex items-center gap-2.5">
                <span class="w-8 h-8 rounded-lg bg-white/10 flex items-center justify-center text-tecnm-gold">
                  <span class="material-symbols-outlined text-lg">menu_book</span>
                </span>
                <h3 id="fichaModalTitle" class="font-headline-sm !text-sm font-bold tracking-wide text-white">
                  Ficha Técnica y Control de Ejemplar
                </h3>
              </div>
              <button
                type="button"
                class="w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white flex items-center justify-center transition-colors"
                title="Cerrar Ficha"
                aria-label="Cerrar Ficha"
                @click="closeFichaModal"
              >
                <span class="material-symbols-outlined text-lg">close</span>
              </button>
            </div>

            <div class="p-6 overflow-y-auto flex flex-col gap-5">
              <div class="flex flex-col sm:flex-row items-start sm:items-center gap-4 p-4 rounded-xl bg-slate-50 border border-slate-200">
                <div class="w-20 h-28 rounded-r-md rounded-l-[2px] bg-gradient-to-br from-[#002351] to-[#12396e] text-white p-2 flex flex-col justify-between shadow border-l-4 border-l-[#C5A059] shrink-0">
                  <span class="font-citation-code text-[8px] font-bold text-tecnm-gold">
                    {{ activeBook.code }}
                  </span>
                  <p class="font-headline-sm text-[10px] leading-tight font-extrabold gold-foil-text text-center">
                    {{ activeBook.shortTitle }}
                  </p>
                  <span class="text-[7px] text-[#c7d9fb] text-center font-citation-code">ITSM</span>
                </div>
                <div class="flex flex-col min-w-0 flex-1">
                  <div class="flex items-center flex-wrap gap-2 mb-1">
                    <span class="px-2 py-0.5 rounded text-[11px] font-bold bg-primary text-white font-citation-code">
                      Folio: {{ activeBook.folio }}
                    </span>
                    <span
                      :class="[
                        'px-2.5 py-0.5 rounded-full text-xs font-bold border flex items-center gap-1.5',
                        STATUS_META[activeBook.status].statusClass,
                      ]"
                    >
                      <span :class="['w-2 h-2 rounded-full', STATUS_META[activeBook.status].dotClass]"></span>
                      <span>{{ STATUS_META[activeBook.status].label }}</span>
                    </span>
                  </div>
                  <h4 class="font-headline-sm text-base text-primary font-bold leading-snug">
                    {{ activeBook.title }}
                  </h4>
                  <p class="font-body-md text-xs !text-slate-600 mt-1">{{ activeBook.author }}</p>
              <p class="font-body-md text-xs !text-slate-600 mt-0.5">Editorial: {{ activeBook.publisher }} · Edición: {{ activeBook.edition }}</p>
                  <p class="font-citation-code text-xs !text-slate-500 mt-0.5">{{ activeBook.note }}</p>
                </div>
              </div>

              <div class="inv-grid-3">
                <div class="bg-slate-50 p-3 rounded-xl border border-slate-200">
                  <span class="text-slate-400 font-medium text-[10.5px] uppercase tracking-wider block">
                    Código Dewey:
                  </span>
                  <span class="font-citation-code font-bold text-primary text-xs mt-1 block">
                    {{ activeBook.dewey }}
                  </span>
                </div>
                <div class="bg-slate-50 p-3 rounded-xl border border-slate-200">
                  <span class="text-slate-400 font-medium text-[10.5px] uppercase tracking-wider block">
                    Clave Cutter:
                  </span>
                  <span class="font-citation-code font-bold text-slate-800 text-xs mt-1 block">
                    {{ activeBook.cutter }}
                  </span>
                </div>
                <div class="bg-slate-50 p-3 rounded-xl border border-slate-200">
                  <span class="text-slate-400 font-medium text-[10.5px] uppercase tracking-wider block">
                    Estante Físico:
                  </span>
                  <span class="font-citation-code font-bold text-primary text-xs mt-1 flex items-center gap-1">
                    <span class="material-symbols-outlined text-xs text-tecnm-gold">shelves</span>
                    {{ activeBook.shelf }}
                  </span>
                </div>
              </div>

              <div class="bg-slate-50 p-3 rounded-xl border border-slate-200 flex items-center justify-between gap-2">
                <span class="text-slate-400 font-medium text-[10.5px] uppercase tracking-wider">
                  Tema / Especialidad:
                </span>
                <span class="font-label-sm text-xs font-bold text-primary">
                  {{ activeBook.topics.length > 0 ? activeBook.topics.join(', ') : 'Acervo General' }}
                </span>
              </div>

              <div v-if="!isReader" class="flex flex-col gap-2 pt-1">
                <span class="text-[11px] font-bold text-slate-400 uppercase tracking-wider">
                  Acciones del Ejemplar:
                </span>
                <div
                  v-if="activeBook.status === 'prestado'"
                  class="px-3.5 py-2.5 rounded-xl bg-blue-50 border border-blue-200 text-[#1D4ED8] text-[11.5px] font-semibold flex items-start gap-2"
                >
                  <span class="material-symbols-outlined text-base text-[#1D4ED8] shrink-0 mt-0.5">lock_clock</span>
                  <span>
                    Ejemplar con <strong>préstamo activo</strong>. Su estado y baja están protegidos hasta que se registre su devolución en el módulo de <strong>Circulación y Préstamos</strong> (sí puedes editar sus datos bibliográficos).
                  </span>
                </div>
                <div
                  v-else-if="activeBook.status === 'baja'"
                  class="px-3.5 py-2.5 rounded-xl bg-rose-50 border border-rose-200 text-[#DC2626] text-[11.5px] font-semibold flex items-start gap-2"
                >
                  <span class="material-symbols-outlined text-base text-[#DC2626] shrink-0 mt-0.5">autorenew</span>
                  <span>
                    Ejemplar <strong>en proceso de baja por dictamen</strong>. Si el dictamen se revoca, puedes reactivarlo con <strong>Cambiar Estado</strong> a Disponible o En reparación.
                  </span>
                </div>
                <div class="inv-grid-3">
                  <button
                    type="button"
                    class="h-11 px-4 bg-primary hover:bg-[#184580] text-white font-label-sm text-xs font-bold rounded-xl flex items-center justify-center gap-2 transition-colors shadow-md hover:shadow-lg active:scale-[0.99] cursor-pointer disabled:opacity-50 disabled:cursor-not-allowed"
                    :disabled="isSubmitting || activeBook.status === 'prestado'"
                    :title="
                      activeBook.status === 'prestado'
                        ? 'Para cambiar el estado, primero devuelve el ejemplar en Circulación y Préstamos'
                        : 'Cambiar Estado'
                    "
                    @click="openCambiarEstadoModal"
                  >
                    <span class="material-symbols-outlined text-lg text-tecnm-gold-light">published_with_changes</span>
                    <span>Cambiar Estado</span>
                  </button>
                  <button
                    type="button"
                    class="h-11 px-4 bg-white hover:bg-slate-50 text-primary border-2 border-primary/25 hover:border-primary font-label-sm text-xs font-bold rounded-xl flex items-center justify-center gap-2 transition-all shadow-sm active:scale-[0.99] cursor-pointer"
                    @click="openEditarFichaModal"
                  >
                    <span class="material-symbols-outlined text-lg text-primary">edit_square</span>
                    <span>Editar Ficha</span>
                  </button>
                  <button
                    type="button"
                    class="h-11 px-4 bg-rose-50 hover:bg-[#FEE2E2] text-[#DC2626] border border-[#DC2626]/30 hover:border-[#DC2626]/50 font-label-sm text-xs font-bold rounded-xl flex items-center justify-center gap-2 transition-all shadow-sm active:scale-[0.99] cursor-pointer disabled:opacity-50 disabled:cursor-not-allowed"
                    :disabled="isSubmitting || activeBook.status === 'baja' || activeBook.status === 'prestado'"
                    :title="activeBook.status === 'prestado' ? 'No se puede dar de baja un ejemplar en préstamo activo' : 'Dar de Baja'"
                    @click="openBajaModal"
                  >
                    <span class="material-symbols-outlined text-lg text-[#DC2626]">delete_forever</span>
                    <span>Dar de Baja</span>
                  </button>
                </div>
              </div>
            </div>

            <div class="bg-slate-50 px-6 py-3 border-t border-slate-200 flex justify-end">
              <button
                type="button"
                class="px-5 py-2 bg-slate-200 hover:bg-slate-300 text-slate-800 font-label-sm text-xs font-bold rounded-xl transition-colors"
                @click="closeFichaModal"
              >
                Cerrar Ficha
              </button>
            </div>
          </div>
        </div>

        <!-- Modal: Confirmar Baja (Stitch Design) -->
        <div
          v-if="showBajaModal && activeBook"
          id="bajaModal"
          class="fixed inset-0 z-50 bg-[#001838]/70 backdrop-blur-sm flex items-center justify-center p-4 transition-all"
          role="dialog"
          aria-modal="true"
          aria-labelledby="bajaModalTitle"
          @click.self="closeBajaModal"
        >
          <div class="bg-white max-w-lg w-full rounded-2xl shadow-2xl border border-slate-200 flex flex-col overflow-hidden max-h-[92vh]">
            <div class="bg-[#002351] text-white px-6 py-4 flex items-center justify-between border-b border-[#C5A059]/40">
              <div class="flex items-center gap-2.5">
                <span class="w-8 h-8 rounded-lg bg-white/10 flex items-center justify-center text-tecnm-gold">
                  <span class="material-symbols-outlined text-lg">delete_forever</span>
                </span>
                <h3 id="bajaModalTitle" class="font-headline-sm !text-sm font-bold tracking-wide text-white">
                  Confirmar Baja
                </h3>
              </div>
              <button
                type="button"
                class="w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white flex items-center justify-center transition-colors"
                title="Cerrar (✕)"
                aria-label="Cerrar"
                @click="closeBajaModal"
              >
                <span class="material-symbols-outlined text-lg">close</span>
              </button>
            </div>

            <form id="formBajaEjemplar" class="p-6 overflow-y-auto flex flex-col gap-4 text-xs" @submit.prevent="confirmBajaEjemplar">
              <div class="p-3.5 bg-rose-50/70 rounded-xl border border-rose-200 flex flex-col gap-2">
                <div class="flex items-center justify-between">
                  <span class="text-rose-800 font-bold text-[10.5px] uppercase tracking-wider flex items-center gap-1">
                    <span class="material-symbols-outlined text-sm text-rose-600">warning</span>
                    Ejemplar sujeto a dictamen
                  </span>
                  <span id="bajaBookFolio" class="font-citation-code text-[11px] text-primary font-bold bg-white px-2 py-0.5 rounded border border-rose-200">
                    Folio: {{ activeBook.folio }}
                  </span>
                </div>
                <p id="bajaBookTitle" class="font-bold !text-primary text-sm leading-snug">
                  {{ activeBook.title }}
                </p>
                <div class="flex items-center justify-between pt-2 border-t border-rose-200 text-slate-600 font-body-sm text-[11px]">
                  <span class="flex items-center gap-1">
                    <span class="material-symbols-outlined text-[14px] text-slate-500">person</span>
                    <span id="bajaBookAuthor" class="font-medium text-slate-700">{{ activeBook.author }}</span>
                  </span>
                  <span class="flex items-center gap-1">
                    <span class="material-symbols-outlined text-[14px] text-tecnm-gold">shelves</span>
                    <span id="bajaBookShelf" class="font-semibold text-primary font-citation-code">Estante {{ activeBook.shelf }}</span>
                  </span>
                </div>
              </div>

              <div>
                <label class="block font-bold text-slate-700 mb-1.5" for="bajaMotivo">
                  Motivo de Baja: <span class="text-rose-600">*</span>
                </label>
                <input
                  id="bajaMotivo"
                  v-model="bajaMotivo"
                  name="bajaMotivo"
                  class="inventory-input w-full !h-11 !min-h-0 !px-3.5 !py-0 bg-white text-slate-800 !rounded-xl border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                  placeholder="Ej. Daño irreparable / Extravío"
                  required
                  type="text"
                />
              </div>

              <div class="pt-4 border-t border-slate-200 flex items-center justify-end gap-3 mt-1">
                <button
                  type="button"
                  class="px-5 py-2.5 rounded-xl border border-slate-300 text-slate-700 hover:bg-slate-100 font-bold transition-colors whitespace-nowrap"
                  :disabled="isSubmitting"
                  @click="closeBajaModal"
                >
                  Cancelar
                </button>
                <button
                  type="submit"
                  class="px-6 py-2.5 rounded-xl bg-primary hover:bg-[#184580] text-white font-bold transition-all shadow-md flex items-center gap-1.5 active:scale-95 border border-[#C5A059]/40 whitespace-nowrap disabled:opacity-60"
                  :disabled="isSubmitting"
                >
                  <span class="material-symbols-outlined text-sm text-tecnm-gold-light">check</span>
                  <span>Confirmar Baja</span>
                </button>
              </div>
            </form>
          </div>
        </div>

        <!-- Modal 1: Editar Ficha Técnica -->
        <div
          v-if="showEditarFichaModal"
          class="fixed inset-0 z-50 bg-[#001838]/70 backdrop-blur-sm flex items-center justify-center p-4 transition-all"
          role="dialog"
          aria-modal="true"
          aria-labelledby="editarFichaTitle"
          @click.self="closeEditarFichaModal"
        >
          <div class="bg-white max-w-2xl w-full rounded-2xl shadow-2xl border border-slate-200 flex flex-col overflow-hidden max-h-[92vh]">
            <div class="bg-[#002351] text-white px-6 py-4 flex items-center justify-between border-b border-[#C5A059]/40">
              <div class="flex items-center gap-2.5">
                <span class="w-8 h-8 rounded-lg bg-white/10 flex items-center justify-center text-tecnm-gold">
                  <span class="material-symbols-outlined text-lg">edit_note</span>
                </span>
                <div>
                  <h3 id="editarFichaTitle" class="font-headline-sm !text-sm font-bold tracking-wide text-white">
                    Editar Ficha Técnica
                  </h3>
                  <p class="font-label-sm text-[11px] !text-[#acc7ff]">
                    Actualización de información bibliográfica y catalogación ITSM
                  </p>
                </div>
              </div>
              <button
                type="button"
                class="w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white flex items-center justify-center transition-colors"
                title="Cerrar"
                aria-label="Cerrar"
                @click="closeEditarFichaModal"
              >
                <span class="material-symbols-outlined text-lg">close</span>
              </button>
            </div>

            <form class="p-6 overflow-y-auto flex flex-col gap-4 text-xs" @submit.prevent="saveFichaEdits">
              <div class="inv-grid-2">
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="editFolio">
                    Folio / Número de Inventario:
                  </label>
                  <input
                    id="editFolio"
                    v-model="editForm.folio"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-slate-100 text-slate-600 !rounded-lg border border-slate-200 font-citation-code font-bold cursor-not-allowed !text-xs"
                    readonly
                    type="text"
                  />
                </div>
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="editStatus">Estatus Actual:</label>
                  <select
                    id="editStatus"
                    v-model="editForm.status"
                    :disabled="activeBook?.status === 'prestado'"
                    :class="[
                      'inventory-select w-full !h-10 !min-h-0 !px-3 !py-0 !rounded-lg border font-semibold !text-xs',
                      activeBook?.status === 'prestado'
                        ? 'bg-slate-100 text-slate-500 border-slate-200 cursor-not-allowed'
                        : 'bg-white text-slate-800 border-slate-300 focus:ring-2 focus:ring-primary focus:border-primary cursor-pointer',
                    ]"
                  >
                    <option value="disponible">Disponible</option>
                    <option v-if="activeBook?.status === 'prestado'" value="prestado">
                      Prestado (Controlado por Circulación y Préstamos)
                    </option>
                    <option value="reparacion">En reparación</option>
                    <option v-if="activeBook?.status === 'baja'" value="baja">
                      En proceso de baja
                    </option>
                    <option v-if="activeBook?.status !== 'disponible' && activeBook?.status !== 'baja'" value="catalogo">En catálogo</option>
                  </select>
                </div>
              </div>

              <div>
                <label class="block font-bold text-slate-700 mb-1" for="editTitle">Título de la Obra:</label>
                <input
                  id="editTitle"
                  v-model="editForm.title"
                  class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                  required
                  type="text"
                />
              </div>

              <div>
                <label class="block font-bold text-slate-700 mb-1" for="editAuthor">Autor(es):</label>
                <input
                  id="editAuthor"
                  v-model="editForm.author"
                  class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                  required
                  type="text"
                />
              </div>

              <div class="inv-grid-2">
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="editEdition">
                    Edición: <span class="text-rose-600">*</span>
                  </label>
                  <input
                    id="editEdition"
                    v-model="editForm.edition"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                    required
                    type="text"
                  />
                </div>
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="editPublisher">
                    Editorial: <span class="text-rose-600">*</span>
                  </label>
                  <input
                    id="editPublisher"
                    v-model="editForm.publisher"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                    list="publisherSuggestionsEdit"
                    required
                    type="text"
                  />
                  <datalist id="publisherSuggestionsEdit">
                    <option v-for="publisherOption in apiPublisherCatalog" :key="publisherOption.id" :value="publisherOption.name" />
                  </datalist>
                </div>
              </div>

              <div>
                <label class="block font-bold text-slate-700 mb-1" for="editNote">
                  Nota / Volumen:
                </label>
                <input
                  id="editNote"
                  v-model="editForm.note"
                  class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                  type="text"
                />
              </div>

              <div class="inv-grid-3">
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="editDewey">Clasificación Dewey:</label>
                  <input
                    id="editDewey"
                    v-model="editForm.dewey"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-citation-code font-bold focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                    required
                    type="text"
                  />
                </div>
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="editCutter">Clave Cutter-Sanborn:</label>
                  <input
                    id="editCutter"
                    v-model="editForm.cutter"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-citation-code font-bold focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                    required
                    type="text"
                  />
                </div>
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="editShelf">Estante Físico:</label>
                  <select
                    id="editShelf"
                    v-model="editForm.shelf"
                    class="inventory-select w-full !h-10 !min-h-0 !pl-3 !pr-8 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-citation-code font-bold focus:ring-2 focus:ring-primary focus:border-primary !text-xs cursor-pointer"
                    required
                  >
                    <option v-for="shelfOption in availableShelves" :key="shelfOption" :value="shelfOption">
                      Estante {{ shelfOption }}
                    </option>
                  </select>
                </div>
              </div>

              <div>
                <label class="block font-bold text-slate-700 mb-1" for="editTopic">
                  Tema / Especialidad de la Obra:
                </label>
                <select
                  id="editTopic"
                  v-model="editForm.topic"
                  class="inventory-select w-full !h-10 !min-h-0 !pl-3.5 !pr-10 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-semibold focus:ring-2 focus:ring-primary focus:border-primary !text-xs cursor-pointer"
                >
                  <option v-for="topicOption in availableTopics" :key="topicOption" :value="topicOption">
                    {{ topicOption }}
                  </option>
                </select>
              </div>

              <p
                v-if="editError"
                class="px-3.5 py-2.5 rounded-xl bg-rose-50 border border-rose-200 !text-rose-700 text-[11px] font-semibold flex items-center gap-1.5"
                role="alert"
              >
                <span class="material-symbols-outlined text-sm text-rose-600">error</span>
                <span>{{ editError }}</span>
              </p>

              <div class="pt-3 border-t border-slate-200 flex items-center justify-end gap-2.5">
                <button
                  type="button"
                  class="px-5 py-2.5 rounded-xl border border-slate-300 text-slate-700 hover:bg-slate-100 font-bold transition-colors"
                  :disabled="isSubmitting"
                  @click="closeEditarFichaModal"
                >
                  Cancelar
                </button>
                <button
                  type="submit"
                  class="px-6 py-2.5 rounded-xl bg-primary hover:bg-[#184580] text-white font-bold transition-all shadow-md flex items-center gap-1.5 active:scale-95 disabled:opacity-60"
                  :disabled="isSubmitting"
                >
                  <span class="material-symbols-outlined text-sm text-tecnm-gold-light">save</span>
                  <span>Guardar Cambios</span>
                </button>
              </div>
            </form>
          </div>
        </div>

        <!-- Modal 2: Cambiar Estado Directo -->
        <div
          v-if="showCambiarEstadoModal && activeBook"
          class="fixed inset-0 z-50 bg-[#001838]/70 backdrop-blur-sm flex items-center justify-center p-4 transition-all"
          role="dialog"
          aria-modal="true"
          aria-labelledby="cambiarEstadoTitle"
          @click.self="closeCambiarEstadoModal"
        >
          <div class="bg-white max-w-md w-full rounded-2xl shadow-2xl border border-slate-200 flex flex-col overflow-hidden">
            <div class="bg-[#002351] text-white px-6 py-4 flex items-center justify-between border-b border-[#C5A059]/40">
              <div class="flex items-center gap-2.5">
                <span class="w-8 h-8 rounded-lg bg-white/10 flex items-center justify-center text-tecnm-gold">
                  <span class="material-symbols-outlined text-lg">published_with_changes</span>
                </span>
                <div>
                  <h3 id="cambiarEstadoTitle" class="font-headline-sm !text-sm font-bold tracking-wide text-white">
                    Cambiar Estado del Ejemplar
                  </h3>
                  <p class="font-label-sm text-[11px] !text-[#acc7ff]">
                    Actualización directa del inventario TecNM
                  </p>
                </div>
              </div>
              <button
                type="button"
                class="w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white flex items-center justify-center transition-colors"
                title="Cerrar"
                aria-label="Cerrar"
                @click="closeCambiarEstadoModal"
              >
                <span class="material-symbols-outlined text-lg">close</span>
              </button>
            </div>

            <div class="p-6 flex flex-col gap-4 text-xs">
              <div class="p-3 bg-slate-50 rounded-xl border border-slate-200">
                <span class="text-slate-500 font-medium block">Ejemplar seleccionado:</span>
                <p class="font-bold !text-primary text-sm mt-0.5">{{ activeBook.title }}</p>
                <span class="font-citation-code text-[11px] text-slate-500 font-semibold">
                  Folio: {{ activeBook.folio }}
                </span>
              </div>

              <div>
                <label class="block font-bold text-slate-700 mb-2" for="ceSelectStatus">
                  Selecciona el nuevo estado administrativo:
                </label>
                <div class="relative">
                  <select
                    id="ceSelectStatus"
                    v-model="directStatusSelection"
                    class="inventory-select w-full !h-11 !min-h-0 !pl-4 !pr-10 !py-0 bg-white text-slate-800 !text-xs font-semibold !rounded-xl border-2 border-primary/20 focus:outline-none focus:ring-2 focus:ring-primary focus:border-primary cursor-pointer appearance-none shadow-sm"
                    @change="statusError = ''"
                  >
                    <option value="disponible">🟢 Disponible (Para consulta y préstamo)</option>
                    <option value="reparacion">🟡 En reparación (Taller de encuadernación)</option>
                    <option v-if="activeBook.status !== 'disponible' && activeBook.status !== 'baja'" value="catalogo">🟣 En catálogo (Revisión técnica)</option>
                  </select>
                  <div class="absolute inset-y-0 right-3 flex items-center pointer-events-none text-primary">
                    <span class="material-symbols-outlined text-lg">arrow_drop_down</span>
                  </div>
                </div>
                <p
                  v-if="statusError"
                  class="mt-2 px-3 py-2 rounded-lg bg-rose-50 border border-rose-200 !text-rose-700 text-[11px] font-semibold flex items-center gap-1.5"
                  role="alert"
                >
                  <span class="material-symbols-outlined text-sm text-rose-600">error</span>
                  <span>{{ statusError }}</span>
                </p>
              </div>

              <p class="!text-slate-500 text-[11px] leading-relaxed bg-blue-50/70 p-3 rounded-xl border border-blue-100 flex items-start gap-2">
                <span class="material-symbols-outlined text-base text-primary shrink-0">info</span>
                <span>Los préstamos se gestionan en Circulación y Préstamos, y las bajas mediante el botón "Dar de Baja". Un ejemplar en proceso de baja puede reactivarse aquí a Disponible o En reparación.</span>
              </p>

              <div class="pt-3 border-t border-slate-200 flex items-center justify-end gap-2.5">
                <button
                  type="button"
                  class="px-5 py-2.5 rounded-xl border border-slate-300 text-slate-700 hover:bg-slate-100 font-bold transition-colors"
                  :disabled="isSubmitting"
                  @click="closeCambiarEstadoModal"
                >
                  Cancelar
                </button>
                <button
                  type="button"
                  class="px-6 py-2.5 rounded-xl bg-primary hover:bg-[#184580] text-white font-bold transition-all shadow-md flex items-center gap-1.5 active:scale-95 disabled:opacity-60"
                  :disabled="isSubmitting"
                  @click="applyDirectStatusChange"
                >
                  <span class="material-symbols-outlined text-sm text-tecnm-gold-light">check</span>
                  <span>Aplicar Nuevo Estado</span>
                </button>
              </div>
            </div>
          </div>
        </div>

        <!-- Modal 3: Registro de Nuevo Ejemplar -->
        <div
          v-if="showNewBookModal"
          class="fixed inset-0 z-50 bg-[#001838]/60 backdrop-blur-sm flex items-center justify-center p-4"
          role="dialog"
          aria-modal="true"
          aria-labelledby="nuevoEjemplarTitle"
          @click.self="closeNewBookModal"
        >
          <div class="bg-white max-w-2xl w-full rounded-2xl shadow-2xl overflow-hidden flex flex-col max-h-[92vh]">
            <div class="bg-[#0F2548] text-white px-6 py-4 flex items-center justify-between border-b border-[#C5A059]/30">
              <div class="flex items-center gap-3">
                <div class="w-9 h-9 rounded-lg bg-white/10 flex items-center justify-center text-[#C5A059] shadow-inner">
                  <span class="material-symbols-outlined text-xl">library_add</span>
                </div>
                <div>
                  <h3 id="nuevoEjemplarTitle" class="font-headline-sm !text-base font-bold tracking-wide text-white">
                    Registrar Nuevo Ejemplar
                  </h3>
                </div>
              </div>
              <button
                type="button"
                class="w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white flex items-center justify-center transition-colors text-sm font-bold"
                title="Cerrar"
                aria-label="Cerrar"
                @click="closeNewBookModal"
              >
                ✕
              </button>
            </div>

            <form class="p-6 overflow-y-auto flex flex-col gap-4 text-xs" @submit.prevent="saveNewBook(false)">
              <div class="inv-grid-3">
                <div>
                  <label class="block font-bold text-[#1E293B] mb-1" for="newFolio">Folio / No. Inventario:</label>
                  <input
                    id="newFolio"
                    v-model="newBookForm.folio"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-slate-100 text-[#1E293B] !rounded-lg border border-[#E2E8F0] font-mono font-bold cursor-not-allowed !text-xs"
                    readonly
                    type="text"
                  />
                </div>
                <div>
                  <label class="block font-bold text-[#1E293B] mb-1" for="nuevoIsbnInput">
                    ISBN (13 dígitos): <span class="text-rose-600">*</span>
                  </label>
                  <input
                    id="nuevoIsbnInput"
                    :value="newBookForm.isbn"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-mono focus:ring-2 focus:ring-[#1B396A] !text-xs placeholder:text-slate-400"
                    inputmode="numeric"
                    maxlength="17"
                    placeholder="Ej. 978-60-74818-90-1"
                    required
                    type="text"
                    @keydown="onIsbnKeydown"
                    @input="onIsbnInput"
                  />
                </div>
                <div>
                  <label class="block font-bold text-[#1E293B] mb-1" for="newTitle">
                    Título de la Obra: <span class="text-rose-600">*</span>
                  </label>
                  <input
                    id="newTitle"
                    v-model="newBookForm.title"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3.5 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:ring-2 focus:ring-[#1B396A] !text-xs placeholder:text-slate-400"
                    placeholder="Ej. Redes de Computadoras"
                    required
                    type="text"
                  />
                </div>
              </div>

              <div>
                <label class="block font-bold text-[#1E293B] mb-1" for="newAuthor">
                  Autor(es): <span class="text-rose-600">*</span>
                </label>
                <input
                  id="newAuthor"
                  v-model="newBookForm.author"
                  class="inventory-input w-full !h-10 !min-h-0 !px-3.5 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:ring-2 focus:ring-[#1B396A] !text-xs placeholder:text-slate-400"
                  placeholder="Ej. Andrew S. Tanenbaum, David J. Wetherall"
                  required
                  type="text"
                />
              </div>

              <div>
                <div class="flex items-center justify-between mb-1">
                  <label class="block font-bold text-[#1E293B] text-xs" for="nuevoTemaInput">
                    Tema / Especialidad: <span class="text-rose-600">*</span>
                  </label>
                  <span class="text-[10.5px] text-[#64748B]">Seleccione uno o más temas</span>
                </div>
                <div class="relative">
                  <span class="material-symbols-outlined absolute left-3 top-2.5 text-slate-400 text-lg pointer-events-none">label</span>
                  <input
                    id="nuevoTemaInput"
                    v-model="newBookForm.topic"
                    class="inventory-input w-full !h-10 !min-h-0 !pl-9 !pr-3.5 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:ring-2 focus:ring-[#1B396A] !text-xs placeholder:text-slate-400 transition-all"
                    placeholder="Busque y seleccione uno o más... Ej. Bases de Datos"
                    type="text"
                    @keydown.enter.prevent="addTypedTopic"
                  />
                </div>
                <div v-if="newBookForm.selectedTopics.length > 0" class="mt-2 flex flex-wrap gap-1.5">
                  <span
                    v-for="tema in newBookForm.selectedTopics"
                    :key="`sel-${tema}`"
                    class="px-2.5 py-1 rounded-full text-[11px] font-semibold bg-[#1B396A] text-white flex items-center gap-1"
                  >
                    <span>{{ tema }}</span>
                    <button
                      type="button"
                      :aria-label="`Quitar tema ${tema}`"
                      class="cursor-pointer leading-none"
                      @click="removeSelectedTopic(tema)"
                    >
                      ×
                    </button>
                  </span>
                </div>
                <div class="mt-2">
                  <span class="text-[10px] uppercase font-bold text-[#64748B] tracking-wider block mb-1.5">
                    Sugerencias predictivas frecuentes:
                  </span>
                  <div class="flex flex-wrap gap-1.5">
                    <button
                      v-for="chip in filteredTopicChips"
                      :key="chip"
                      type="button"
                      :class="[
                        'px-2.5 py-1 rounded-full text-[11px] font-semibold transition-all border active:scale-[0.98] cursor-pointer flex items-center gap-1',
                        newBookForm.selectedTopics.includes(chip)
                          ? 'border-[#1B396A] bg-[#1B396A] text-white shadow-sm'
                          : 'border-slate-200 bg-slate-100 text-[#1E293B] hover:bg-slate-200',
                      ]"
                      @click="toggleTopicChip(chip)"
                    >
                      <span v-if="newBookForm.selectedTopics.includes(chip)">✓</span>
                      <span>{{ chip }}</span>
                    </button>
                  </div>
                </div>
              </div>

              <div>
                <div class="flex items-center justify-between mb-1">
                  <label class="block font-bold text-[#1E293B] text-xs" for="nuevoEditorialInput">
                    Editorial: <span class="text-rose-600">*</span>
                  </label>
                  <span class="text-[10.5px] text-[#64748B]">Seleccione una o escriba una nueva</span>
                </div>
                <div class="relative">
                  <span class="material-symbols-outlined absolute left-3 top-2.5 text-slate-400 text-lg pointer-events-none">local_library</span>
                  <input
                    id="nuevoEditorialInput"
                    v-model="newBookForm.publisherSearch"
                    class="inventory-input w-full !h-10 !min-h-0 !pl-9 !pr-3.5 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:ring-2 focus:ring-[#1B396A] !text-xs placeholder:text-slate-400 transition-all"
                    placeholder="Busque y seleccione una editorial... Ej. Pearson Educación"
                    type="text"
                    @keydown.enter.prevent="addTypedPublisher"
                    @input="newBookError = ''"
                  />
                </div>
                <div v-if="newBookForm.publisher" class="mt-2 flex flex-wrap gap-1.5">
                  <span
                    class="px-2.5 py-1 rounded-full text-[11px] font-semibold bg-[#1B396A] text-white flex items-center gap-1"
                  >
                    <span>{{ newBookForm.publisher }}</span>
                    <button
                      type="button"
                      aria-label="Quitar editorial seleccionada"
                      class="cursor-pointer leading-none"
                      @click="removeSelectedPublisher"
                    >
                      ×
                    </button>
                  </span>
                </div>
                <div class="mt-2">
                  <span class="text-[10px] uppercase font-bold text-[#64748B] tracking-wider block mb-1.5">
                    Editoriales del catálogo:
                  </span>
                  <div class="flex flex-wrap gap-1.5">
                    <button
                      v-for="chip in filteredPublisherChips"
                      :key="chip"
                      type="button"
                      :class="[
                        'px-2.5 py-1 rounded-full text-[11px] font-semibold transition-all border active:scale-[0.98] cursor-pointer flex items-center gap-1',
                        newBookForm.publisher === chip
                          ? 'border-[#1B396A] bg-[#1B396A] text-white shadow-sm'
                          : 'border-slate-200 bg-slate-100 text-[#1E293B] hover:bg-slate-200',
                      ]"
                      @click="selectPublisherChip(chip)"
                    >
                      <span v-if="newBookForm.publisher === chip">✓</span>
                      <span>{{ chip }}</span>
                    </button>
                  </div>
                  <p v-if="filteredPublisherChips.length === 0" class="text-[11px] text-slate-500">
                    Sin coincidencias en el catálogo: escribe el nombre y presiona Enter para registrarla.
                  </p>
                </div>
              </div>

              <div class="flex flex-col gap-3">
                <div class="inv-grid-3">
                  <div>
                    <label class="block font-bold text-[#1E293B] mb-1" for="nuevoEstanteSelect">
                      Estante: <span class="text-rose-600">*</span>
                    </label>
                    <input
                      id="nuevoEstanteSelect"
                      v-model.number="newBookForm.estantePart"
                      type="number"
                      min="1"
                      class="inventory-input w-full !h-11 !min-h-0 !px-3 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:outline-none focus:ring-2 focus:ring-[#1B396A] !text-xs"
                      required
                      @input="newBookError = ''"
                    />
                  </div>
                  <div>
                    <label class="block font-bold text-[#1E293B] mb-1" for="nuevoColumnaSelect">
                      Columna: <span class="text-rose-600">*</span>
                    </label>
                    <input
                      id="nuevoColumnaSelect"
                      v-model.number="newBookForm.columnaPart"
                      type="number"
                      min="1"
                      class="inventory-input w-full !h-11 !min-h-0 !px-3 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:outline-none focus:ring-2 focus:ring-[#1B396A] !text-xs"
                      required
                      @input="newBookError = ''"
                    />
                  </div>
                  <div>
                    <label class="block font-bold text-[#1E293B] mb-1" for="nuevoNivelSelect">
                      Estantería / Nivel: <span class="text-rose-600">*</span>
                    </label>
                    <input
                      id="nuevoNivelSelect"
                      v-model.number="newBookForm.nivelPart"
                      type="number"
                      min="1"
                      class="inventory-input w-full !h-11 !min-h-0 !px-3 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:outline-none focus:ring-2 focus:ring-[#1B396A] !text-xs"
                      required
                      @input="newBookError = ''"
                    />
                  </div>
                </div>

                <div class="inv-grid-2">
                  <div>
                    <label class="block font-bold text-[#1E293B] mb-1" for="newDewey">
                      Clasificación Dewey: <span class="text-rose-600">*</span>
                    </label>
                    <input
                      id="newDewey"
                      :value="newBookForm.dewey"
                      class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-mono font-bold focus:ring-2 focus:ring-[#1B396A] !text-xs placeholder:text-slate-400"
                      maxlength="10"
                      placeholder="Ej. TK51055"
                      required
                      type="text"
                      @input="onDeweyInput"
                    />
                  </div>
                  <div>
                    <label class="block font-bold text-[#1E293B] mb-1" for="newCutter">
                      Clave Cutter: <span class="text-rose-600">*</span>
                    </label>
                    <input
                      id="newCutter"
                      :value="newBookForm.cutter"
                      class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-mono font-bold focus:ring-2 focus:ring-[#1B396A] !text-xs placeholder:text-slate-400"
                      maxlength="10"
                      placeholder="Ej. T362024"
                      required
                      type="text"
                      @input="onCutterInput"
                    />
                  </div>
                </div>
              </div>

              <div class="inv-grid-2">
                <div>
                  <label class="block font-bold text-[#1E293B] mb-1" for="newEdition">
                    Edición: <span class="text-rose-600">*</span>
                  </label>
                  <input
                    id="newEdition"
                    v-model="newBookForm.edition"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3.5 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:ring-2 focus:ring-[#1B396A] !text-xs placeholder:text-slate-400"
                    placeholder="Ej. 8va Edición"
                    required
                    type="text"
                  />
                </div>
              </div>

              <div>
                <label class="block font-bold text-[#1E293B] mb-1" for="newNote">
                  Nota (volumen u observaciones):
                </label>
                <input
                  id="newNote"
                  v-model="newBookForm.note"
                  class="inventory-input w-full !h-10 !min-h-0 !px-3.5 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:ring-2 focus:ring-[#1B396A] !text-xs placeholder:text-slate-400"
                  placeholder="Ej. Volumen 1"
                  type="text"
                />
              </div>

              <div>
                <span class="block font-bold text-[#1E293B] mb-1.5">Estatus Inicial:</span>
                <div class="inv-grid-2">
                  <label class="flex items-center justify-center gap-2.5 p-3 rounded-lg border border-[#A7F3D0] bg-[#D1FAE5] cursor-pointer hover:bg-emerald-50 transition-all">
                    <input v-model="newBookForm.status" class="text-[#1B396A] focus:ring-[#1B396A] cursor-pointer" name="nuevo_status" type="radio" value="disponible" />
                    <span class="font-bold text-[#065F46] text-xs">Disponible</span>
                  </label>
                  <label class="flex items-center justify-center gap-2.5 p-3 rounded-lg border border-[#DDD6FE] bg-[#EDE9FE] cursor-pointer hover:bg-purple-50 transition-all">
                    <input v-model="newBookForm.status" class="text-[#1B396A] focus:ring-[#1B396A] cursor-pointer" name="nuevo_status" type="radio" value="catalogo" />
                    <span class="font-bold text-[#5B21B6] text-xs">En catálogo</span>
                  </label>
                </div>
              </div>

              <p
                v-if="newBookError"
                class="px-3.5 py-2.5 rounded-xl bg-rose-50 border border-rose-200 !text-rose-700 text-[11px] font-semibold flex items-center gap-1.5"
                role="alert"
              >
                <span class="material-symbols-outlined text-sm text-rose-600">error</span>
                <span>{{ newBookError }}</span>
              </p>

              <div class="pt-3 border-t border-[#E2E8F0] flex items-center justify-end gap-2.5 mt-1">
                <button
                  type="button"
                  class="px-5 py-2 rounded-lg border border-[#E2E8F0] text-[#64748B] hover:bg-slate-100 font-bold transition-colors"
                  :disabled="isSubmitting"
                  @click="closeNewBookModal"
                >
                  Cancelar
                </button>
                <button
                  type="submit"
                  class="px-6 py-2 rounded-lg bg-[#1B396A] hover:bg-[#244B88] text-white font-bold transition-all shadow-sm flex items-center gap-1.5 disabled:opacity-60"
                  :disabled="isSubmitting"
                >
                  <span>✓</span>
                  <span>{{ isSubmitting ? 'Guardando...' : 'Guardar Ejemplar' }}</span>
                </button>
              </div>
            </form>
          </div>
        </div>

        <!-- Modal 4: Registrar / Editar Estante -->
        <div
          v-if="showEstanteModal"
          class="fixed inset-0 z-50 bg-[#001838]/60 backdrop-blur-sm flex items-center justify-center p-4"
          role="dialog"
          aria-modal="true"
          aria-labelledby="estanteModalTitle"
          @click.self="closeEstanteModal"
        >
          <div class="bg-white max-w-[520px] w-full rounded-2xl shadow-2xl overflow-hidden flex flex-col">
            <div class="bg-[#0F2548] px-5 py-4 flex items-center justify-between border-b border-[#C5A059]/30">
              <div class="flex items-center gap-3">
                <div class="w-9 h-9 rounded-lg bg-white/10 flex items-center justify-center text-[#C5A059] shadow-sm">
                  <span class="material-symbols-outlined text-[20px]">shelves</span>
                </div>
                <div class="flex flex-col">
                  <h3 id="estanteModalTitle" class="text-white font-bold text-base tracking-wide">
                    {{ editingRackNumber !== null ? 'Editar estante' : 'Registrar nuevo estante' }}
                  </h3>
                  <p class="text-[11px] text-white/70">
                    {{ editingRackNumber !== null ? 'Ajusta la capacidad del estante seleccionado.' : 'Define la capacidad del nuevo estante.' }}
                  </p>
                </div>
              </div>
              <button
                type="button"
                class="w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white flex items-center justify-center transition-colors text-sm font-bold"
                title="Cerrar"
                aria-label="Cerrar"
                @click="closeEstanteModal"
              >
                X
              </button>
            </div>

            <form class="p-6 flex flex-col gap-4" @submit.prevent="saveNewEstante">
              <div class="flex flex-col gap-3.5">
                <div>
                  <label class="block font-bold text-[#1E293B] text-xs mb-1" for="regEstanteSelect">
                    Estante (número): <span class="text-rose-600">*</span>
                  </label>
                  <select
                    v-if="editingRackNumber !== null"
                    id="regEstanteSelect"
                    v-model.number="regEstanteSelect"
                    class="inventory-input w-full !h-11 !min-h-0 !px-3 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:outline-none focus:ring-2 focus:ring-[#1B396A] !text-xs"
                    required
                    @change="onEditRackSelected"
                  >
                    <option v-for="rack in shelfRacks" :key="rack.rackNumber" :value="rack.rackNumber">
                      Estante {{ rack.rackNumber }} ({{ rack.columns }} col · {{ rack.levels }} niv)
                    </option>
                  </select>
                  <input
                    v-else
                    id="regEstanteSelect"
                    v-model.number="regEstanteSelect"
                    type="number"
                    min="1"
                    class="inventory-input w-full !h-11 !min-h-0 !px-3 !py-0 bg-slate-100 text-slate-600 !rounded-lg border border-[#CBD5E1] font-medium focus:outline-none !text-xs"
                    disabled
                    required
                  />
                  <p v-if="editingRackNumber !== null" class="mt-1 text-[10px] text-slate-500">
                    Solo el último estante puede eliminarse.
                  </p>
                </div>

                <div class="grid grid-cols-2 gap-3">
                  <div>
                    <label class="block font-bold text-[#1E293B] text-xs mb-1" for="regColumnaSelect">
                      Columnas: <span class="text-rose-600">*</span>
                    </label>
                    <input
                      id="regColumnaSelect"
                      v-model.number="regColumnaSelect"
                      type="number"
                      min="1"
                      class="inventory-input w-full !h-11 !min-h-0 !px-3 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:outline-none focus:ring-2 focus:ring-[#1B396A] !text-xs"
                      required
                      @input="estanteError = ''"
                    />
                  </div>

                  <div>
                    <label class="block font-bold text-[#1E293B] text-xs mb-1" for="regNivelSelect">
                      Niveles: <span class="text-rose-600">*</span>
                    </label>
                    <input
                      id="regNivelSelect"
                      v-model.number="regNivelSelect"
                      type="number"
                      min="1"
                      class="inventory-input w-full !h-11 !min-h-0 !px-3 !py-0 bg-white text-[#1E293B] !rounded-lg border border-[#CBD5E1] font-medium focus:outline-none focus:ring-2 focus:ring-[#1B396A] !text-xs"
                      required
                      @input="estanteError = ''"
                    />
                  </div>
                </div>
              </div>

              <p
                v-if="estanteError"
                class="px-3 py-2 rounded-lg bg-rose-50 border border-rose-200 !text-rose-700 text-[11px] font-semibold flex items-center gap-1.5"
                role="alert"
              >
                <span class="material-symbols-outlined text-sm text-rose-600">error</span>
                <span>{{ estanteError }}</span>
              </p>

              <div class="w-full border-t border-[#E2E8F0] my-1"></div>
              <div class="flex items-center justify-between gap-3">
                <div>
                  <button
                    v-if="editingRackNumber === null"
                    type="button"
                    class="h-10 px-4 rounded-lg border border-[#CBD5E1] text-[#1B396A] hover:bg-slate-50 text-xs font-bold transition-colors inline-flex items-center gap-1.5 disabled:opacity-50"
                    :disabled="isSubmitting || shelfRacks.length === 0"
                    @click="startEditShelfMode"
                  >
                    <span class="material-symbols-outlined text-[16px]">edit</span>
                    <span>Editar estante</span>
                  </button>
                  <button
                    v-else
                    type="button"
                    class="h-10 px-4 rounded-lg border border-rose-200 text-rose-700 hover:bg-rose-50 text-xs font-bold transition-colors inline-flex items-center gap-1.5 disabled:opacity-40 disabled:cursor-not-allowed"
                    :disabled="isSubmitting || editingRackNumber !== maxRackNumber"
                    :title="editingRackNumber !== maxRackNumber ? 'Solo se puede eliminar el último estante' : 'Eliminar estante seleccionado'"
                    @click="confirmDeleteShelf(editingRackNumber!)"
                  >
                    <span class="material-symbols-outlined text-[16px]">delete</span>
                    <span>Eliminar estante</span>
                  </button>
                </div>
                <div class="flex items-center gap-3">
                  <button
                    v-if="editingRackNumber !== null"
                    type="button"
                    class="h-10 px-4 rounded-lg border border-[#E2E8F0] text-[#64748B] hover:bg-slate-100 text-xs font-bold transition-colors"
                    :disabled="isSubmitting"
                    @click="startCreateShelfMode"
                  >
                    Nuevo estante
                  </button>
                  <button
                    type="button"
                    class="h-10 px-5 rounded-lg border border-[#E2E8F0] text-[#64748B] hover:bg-slate-100 text-xs font-bold transition-colors"
                    :disabled="isSubmitting"
                    @click="closeEstanteModal"
                  >
                    Cancelar
                  </button>
                  <button
                    type="submit"
                    class="h-10 px-6 rounded-lg bg-[#1B396A] hover:bg-[#244B88] text-white text-xs font-bold flex items-center gap-1.5 shadow-sm transition-all disabled:opacity-60"
                    :disabled="isSubmitting"
                  >
                    <span>{{ isSubmitting ? 'Guardando...' : (editingRackNumber !== null ? 'Guardar cambios' : 'Guardar estante') }}</span>
                  </button>
                </div>
              </div>
            </form>
          </div>
        </div>
<!-- Modal 5: Registrar Nuevo Tema -->
        <div
          v-if="showTemasModal"
          class="fixed inset-0 z-50 bg-[#001838]/60 backdrop-blur-sm flex items-center justify-center p-4"
          role="dialog"
          aria-modal="true"
          aria-labelledby="temasModalTitle"
          @click.self="closeTemasModal"
        >
          <div class="bg-white max-w-lg w-full rounded-2xl shadow-2xl border border-slate-200 flex flex-col overflow-hidden max-h-[92vh]">
            <div class="bg-[#002351] text-white px-6 py-4 flex items-center justify-between border-b border-[#C5A059]/40">
              <div class="flex items-center gap-2.5">
                <span class="w-8 h-8 rounded-lg bg-white/10 flex items-center justify-center text-tecnm-gold">
                  <span class="material-symbols-outlined text-lg">label</span>
                </span>
                <h3 id="temasModalTitle" class="font-headline-sm !text-sm font-bold tracking-wide text-white">
                  Registrar Nuevo Tema
                </h3>
              </div>
              <button
                type="button"
                class="w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white flex items-center justify-center transition-colors"
                title="Cerrar"
                aria-label="Cerrar"
                @click="closeTemasModal"
              >
                <span class="material-symbols-outlined text-lg">close</span>
              </button>
            </div>

            <form class="p-6 flex flex-col gap-4 text-xs" @submit.prevent="saveNewTema">
              <div>
                <label class="block font-bold text-slate-700 mb-1" for="temaNombre">
                  Nombre del Tema: <span class="text-rose-600">*</span>
                </label>
                <input
                  id="temaNombre"
                  v-model="temaNombre"
                  class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                  placeholder="Ej. Inteligencia Artificial, Siderurgia"
                  required
                  type="text"
                  @input="temaError = ''"
                />
                <p
                  v-if="temaError"
                  class="mt-2 px-3 py-2 rounded-lg bg-rose-50 border border-rose-200 !text-rose-700 text-[11px] font-semibold flex items-center gap-1.5"
                  role="alert"
                >
                  <span class="material-symbols-outlined text-sm text-rose-600">error</span>
                  <span>{{ temaError }}</span>
                </p>
              </div>

              <div class="pt-3 border-t border-slate-200 flex items-center justify-end gap-2.5 mt-2">
                <button
                  type="button"
                  class="px-5 py-2.5 rounded-xl border border-slate-300 text-slate-700 hover:bg-slate-100 font-bold transition-colors"
                  :disabled="isSubmitting"
                  @click="closeTemasModal"
                >
                  Cancelar
                </button>
                <button
                  type="submit"
                  class="px-6 py-2.5 rounded-xl bg-primary hover:bg-[#184580] text-white font-bold transition-all shadow-md flex items-center gap-1.5 active:scale-95 disabled:opacity-60"
                  :disabled="isSubmitting"
                >
                  <span class="material-symbols-outlined text-sm text-tecnm-gold-light">check</span>
                  <span>Guardar Tema</span>
                </button>
              </div>
            </form>
          </div>
        </div>

<!-- Modal 6: Registrar Nueva Editorial -->
        <div
          v-if="showEditorialModal"
          class="fixed inset-0 z-50 bg-[#001838]/60 backdrop-blur-sm flex items-center justify-center p-4"
          role="dialog"
          aria-modal="true"
          aria-labelledby="editorialModalTitle"
          @click.self="closeEditorialModal"
        >
          <div class="bg-white max-w-lg w-full rounded-2xl shadow-2xl border border-slate-200 flex flex-col overflow-hidden max-h-[92vh]">
            <div class="bg-[#002351] text-white px-6 py-4 flex items-center justify-between border-b border-[#C5A059]/40">
              <div class="flex items-center gap-2.5">
                <span class="w-8 h-8 rounded-lg bg-white/10 flex items-center justify-center text-tecnm-gold">
                  <span class="material-symbols-outlined text-lg">local_library</span>
                </span>
                <h3 id="editorialModalTitle" class="font-headline-sm !text-sm font-bold tracking-wide text-white">
                  Registrar Nueva Editorial
                </h3>
              </div>
              <button
                type="button"
                class="w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white flex items-center justify-center transition-colors"
                title="Cerrar"
                aria-label="Cerrar"
                @click="closeEditorialModal"
              >
                <span class="material-symbols-outlined text-lg">close</span>
              </button>
            </div>

            <form class="p-6 flex flex-col gap-4 text-xs overflow-y-auto" @submit.prevent="saveNewEditorial">
              <div>
                <label class="block font-bold text-slate-700 mb-1" for="editorialNombre">
                  Nombre de la Editorial: <span class="text-rose-600">*</span>
                </label>
                <input
                  id="editorialNombre"
                  v-model="editorialNombre"
                  class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                  placeholder="Ej. Pearson Educación, Editorial Trillas"
                  required
                  type="text"
                  @input="editorialError = ''"
                />
                <p
                  v-if="editorialError"
                  class="mt-2 px-3 py-2 rounded-lg bg-rose-50 border border-rose-200 !text-rose-700 text-[11px] font-semibold flex items-center gap-1.5"
                  role="alert"
                >
                  <span class="material-symbols-outlined text-sm text-rose-600">error</span>
                  <span>{{ editorialError }}</span>
                </p>
              </div>

              <div>
                <span class="text-[10px] uppercase font-bold text-[#64748B] tracking-wider block mb-1.5">
                  Editoriales registradas ({{ apiPublisherCatalog.length }})
                </span>
                <div class="max-h-36 overflow-y-auto rounded-lg border border-slate-200 bg-slate-50 px-3 py-2.5 flex flex-wrap gap-1.5">
                  <span
                    v-for="publisher in apiPublisherCatalog"
                    :key="publisher.id"
                    class="px-2.5 py-1 rounded-full text-[11px] font-semibold bg-white text-[#1B396A] border border-slate-200"
                  >
                    {{ publisher.name }}
                  </span>
                  <span v-if="apiPublisherCatalog.length === 0" class="text-[11px] text-slate-500">
                    Sin editoriales en el catálogo todavía.
                  </span>
                </div>
              </div>

              <div class="pt-3 border-t border-slate-200 flex items-center justify-end gap-2.5 mt-2">
                <button
                  type="button"
                  class="px-5 py-2.5 rounded-xl border border-slate-300 text-slate-700 hover:bg-slate-100 font-bold transition-colors"
                  :disabled="isSubmitting"
                  @click="closeEditorialModal"
                >
                  Cancelar
                </button>
                <button
                  type="submit"
                  class="px-6 py-2.5 rounded-xl bg-primary hover:bg-[#184580] text-white font-bold transition-all shadow-md flex items-center gap-1.5 active:scale-95 disabled:opacity-60"
                  :disabled="isSubmitting"
                >
                  <span class="material-symbols-outlined text-sm text-tecnm-gold-light">check</span>
                  <span>{{ isSubmitting ? 'Guardando...' : 'Guardar Editorial' }}</span>
                </button>
              </div>
            </form>
          </div>
        </div>
      </main>
</template>

<style scoped>
.inventory-select {
  padding-left: 0.875rem !important;
  padding-right: 2.5rem !important;
  background-position: right 0.75rem center !important;
}

.inventory-select.appearance-none {
  -webkit-appearance: none !important;
  appearance: none !important;
  background-image: none !important;
}

/* Isolated grids to avoid collision with global.css .grid */
.inventory-metrics-grid {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1rem;
}

@media (min-width: 640px) {
  .inventory-metrics-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (min-width: 1024px) {
  .inventory-metrics-grid {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}

.inventory-actions-grid {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 0.75rem;
}

@media (min-width: 768px) {
  .inventory-actions-grid {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}

@media (min-width: 1024px) {
  .inventory-actions-grid {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }
}

.inventory-books-grid {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1.25rem;
}

@media (min-width: 640px) {
  .inventory-books-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (min-width: 1024px) {
  .inventory-books-grid {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}

@media (min-width: 1280px) {
  .inventory-books-grid {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }
}

.inventory-books-list {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1rem;
}

.inv-grid-2,
.inv-grid-3 {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 0.75rem;
}

.inv-grid-4 {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0.5rem;
}

@media (min-width: 640px) {
  .inv-grid-2 {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }

  .inv-grid-3 {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }

  .inv-grid-4 {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }
}

/* 3D Book Jacket Perspective & Realistic Physics */
.book-stage {
  perspective: 700px;
}

.book-cover-3d {
  transform-style: preserve-3d;
  transition: transform 0.35s cubic-bezier(0.2, 0.8, 0.2, 1), box-shadow 0.35s cubic-bezier(0.2, 0.8, 0.2, 1);
  transform: rotateY(-6deg) rotateX(2deg);
}

.book-card:hover .book-cover-3d {
  transform: rotateY(-14deg) rotateX(3deg) translateY(-5px) scale(1.02);
  box-shadow: 14px 18px 28px -6px rgba(0, 35, 81, 0.4), 0 0 16px -2px rgba(197, 160, 89, 0.3);
}

.book-spine-lighting {
  background: linear-gradient(
    90deg,
    rgba(255, 255, 255, 0.25) 0%,
    rgba(255, 255, 255, 0.05) 3%,
    rgba(0, 0, 0, 0.4) 6%,
    transparent 14%
  );
}

.gold-foil-text {
  background: linear-gradient(135deg, #fff3d6 0%, #d8b168 45%, #fbf0d9 70%, #9b752a 100%);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
}

@media (prefers-reduced-motion: reduce) {
  .book-cover-3d,
  .book-card:hover .book-cover-3d {
    transition: none;
    transform: none;
  }
}
</style>

