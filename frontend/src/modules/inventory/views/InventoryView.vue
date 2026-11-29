<script setup lang="ts">
import axios from 'axios'
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import {
  createBook,
  createShelf,
  createTopic,
  getInventoryMetrics,
  getNextAvailableFolio,
  getShelves,
  getTopics,
  searchBooks,
  updateBook,
  updateBookStatus,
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

const initialBooks: BookItem[] = [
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

const SEARCH_DEBOUNCE_MS = 220

const books = ref<BookItem[]>(initialBooks.map((item) => ({ ...item, topics: [...item.topics] })))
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
  totalBooks: 5240,
  availableCount: 5093,
  borrowedCount: 85,
  repairCount: 14,
  discardCount: 6,
  catalogCount: 42,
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
const feedbackMessage = ref('')

const estanteCodigo = ref('')
const estanteError = ref('')
const temaNombre = ref('')
const temaError = ref('')
const statusError = ref('')
const editError = ref('')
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
    const merged = new Set<string>(availableShelves.value.map(cleanShelfCode))
    for (const item of apiShelves) {
      const code = cleanShelfCode(item?.name ?? '')
      if (code) {
        merged.add(code)
      }
    }
    availableShelves.value = Array.from(merged).sort(compareShelves)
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

async function fetchTopics() {
  try {
    const apiTopics = await getTopics()
    const merged = new Set<string>(availableTopics.value)
    for (const item of apiTopics) {
      if (item?.name?.trim()) {
        merged.add(item.name.trim())
      }
    }
    availableTopics.value = Array.from(merged).sort((a, b) => a.localeCompare(b, 'es-MX'))
  } catch {
    // Mantiene la lista local de temas si el backend no responde
  }
}

const directStatusSelection = ref<BookStatusKey>('disponible')

const editForm = ref({
  folio: '',
  status: 'disponible' as BookStatusKey,
  title: '',
  author: '',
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
  title: '',
  author: '',
  shelf: '1.1.1',
  dewey: '',
  cutter: '',
  topic: availableTopics.value[0] || 'Ingeniería de Software',
  note: '',
  status: 'disponible' as BookStatusKey,
})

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

    return tokens.every(
      (token) =>
        normTitle.includes(token) ||
        normDewey.includes(token) ||
        normFolio.includes(token.replace(/^#+/, '')) ||
        normAuthor.includes(token) ||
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
    coverEdition: 'Acervo',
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

    if (usingApiData.value) {
      searchError.value = 'No se pudo consultar el inventario en el servidor. Intenta de nuevo.'
    }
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
  if (activeBook.value.status === 'baja') {
    feedbackMessage.value =
      'Este ejemplar ya fue dado de baja por dictamen. Su estatus es definitivo.'
    return
  }
  directStatusSelection.value = activeBook.value.status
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
  if (activeBook.value.status === 'baja') {
    statusError.value =
      'Este ejemplar ya fue dado de baja por dictamen. Su estatus es definitivo.'
    return
  }
  if (directStatusSelection.value === 'prestado') {
    statusError.value =
      'No se puede pasar a "Prestado" manualmente desde Inventario. Registra el préstamo a un solicitante en Circulación y Préstamos.'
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
  const currentTopic = activeBook.value.topics[0]?.trim() || availableTopics.value[0] || 'Ingeniería de Software'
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

    try {
      await updateBook(activeBook.value.id, {
        title: editForm.value.title.trim(),
        author: editForm.value.author.trim(),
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
  newBookForm.value = createEmptyNewBookForm()
  showNewBookModal.value = true
  void assignUniqueNextFolio()
}

function closeNewBookModal() {
  showNewBookModal.value = false
}

async function saveNewBook(keepOpen = false) {
  if (isSubmitting.value) return
  const title = newBookForm.value.title.trim()
  const author = newBookForm.value.author.trim()
  if (!title || !author) return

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

    const dewey = newBookForm.value.dewey.trim() || 'QA303.2'
    const cutter = newBookForm.value.cutter.trim() || '.S74 2025'
    const shelf = newBookForm.value.shelf.trim() || '1.1.1'
    const selectedTopic = newBookForm.value.topic.trim() || availableTopics.value[0] || 'Ingeniería de Software'
    const parsedTopics = selectedTopic ? [selectedTopic] : []
    const note = newBookForm.value.note.trim() || 'Nuevo ingreso • Acervo TecNM Monclova'
    const availability = availabilityByStatus(status)
    const style = DEFAULT_COVER_STYLES[books.value.length % DEFAULT_COVER_STYLES.length]

    let createdId = Math.max(0, ...books.value.map((b) => b.id)) + 1

    try {
      const created = await createBook({
        title,
        author,
        note,
        folio,
        dewey,
        cutter,
        statusId,
        shelfId: 1,
        shelfName: shelf,
        topics: parsedTopics,
      })
      if (created?.id) {
        createdId = Number(created.id)
      }
      if (created?.folio) {
        folio = normalizeFolioValue(created.folio)
      }
      void fetchMetrics()
    } catch {
      // Mantiene el alta local si el backend no responde
    }

    const createdBook: BookItem = {
      id: createdId,
      title,
      author,
      note,
      folio,
      dewey,
      cutter,
      shelf,
      shelfId: 1,
      status,
      available: availability.text,
      barWidth: availability.width,
      code: dewey,
      shortTitle: buildShortTitle(title),
      coverSubtitle: shelf,
      coverAuthor: author.split(/[•,]/)[0]?.trim().slice(0, 14) || 'TecNM',
      coverEdition: '2025',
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

function openEstanteModal() {
  estanteError.value = ''
  estanteCodigo.value = ''
  showEstanteModal.value = true
}

function closeEstanteModal() {
  estanteError.value = ''
  showEstanteModal.value = false
}

async function saveNewEstante() {
  if (isSubmitting.value) return
  estanteError.value = ''
  const codigo = cleanShelfCode(estanteCodigo.value)
  if (!codigo) return

  const coords = parseShelfCoordinates(codigo)
  if (!coords || coords[0] < 1) {
    estanteError.value = 'El código debe tener formato numérico Estante.Columna.Repisa (ej. 1.1.1, 8.3.5, 9.1.1).'
    return
  }
  if (coords[1] < 1 || coords[1] > 3) {
    estanteError.value = `La columna "${coords[1]}" no es válida: cada estante tiene 3 columnas (1 a 3).`
    return
  }
  if (coords[2] < 1 || coords[2] > 5) {
    estanteError.value = `La repisa "${coords[2]}" no es válida: cada columna tiene 5 repisas (1 a 5).`
    return
  }

  const normalizedCode = `${coords[0]}.${coords[1]}.${coords[2]}`
  if (availableShelves.value.some((s) => cleanShelfCode(s) === normalizedCode)) {
    estanteError.value = `El estante "${normalizedCode}" ya existe en el catálogo. Siguiente consecutivo sugerido: ${nextConsecutiveShelfCode.value}.`
    return
  }

  isSubmitting.value = true
  try {
    try {
      await createShelf(normalizedCode)
    } catch (error) {
      if (axios.isAxiosError(error) && error.response?.status === 409) {
        const msg = (error.response.data as { message?: string })?.message
        estanteError.value = msg || `El estante "${normalizedCode}" ya existe en el catálogo.`
        return
      }
      if (axios.isAxiosError(error) && error.response?.status === 400) {
        const msg = (error.response.data as { message?: string })?.message
        if (msg) {
          estanteError.value = msg
          return
        }
      }
    }

    if (!availableShelves.value.includes(normalizedCode)) {
      availableShelves.value = [...availableShelves.value, normalizedCode].sort(compareShelves)
    }
    void fetchShelves()
    showEstanteModal.value = false
    feedbackMessage.value = `Estante "${normalizedCode}" registrado y ordenado en el selector de estantes.`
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
    void fetchTopics()
    showTemasModal.value = false
    feedbackMessage.value = `Tema "${savedName}" registrado y disponible en los selectores de Editar Ficha y Nuevo Ejemplar.`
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
  void Promise.all([executeBackendSearch(), fetchMetrics(), fetchTopics(), fetchShelves()])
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
  <main class="inventory-view w-full flex-1 bg-[#f5f7fc]">
        <!-- Top Hero Banner Section -->
        <section class="relative w-full bg-gradient-to-b from-[#001838] via-[#00285a] to-[#0c3770] px-4 sm:px-space-xl pt-7 pb-7 text-on-primary overflow-hidden shadow-md">
          <div class="absolute inset-0 opacity-10 bg-[radial-gradient(#C5A059_1px,transparent_1px)] [background-size:24px_24px] pointer-events-none"></div>
          <div class="absolute -right-20 -top-24 w-96 h-96 rounded-full bg-[#C5A059]/10 blur-3xl pointer-events-none"></div>
          <div class="absolute -left-20 bottom-0 w-80 h-80 rounded-full bg-blue-500/10 blur-3xl pointer-events-none"></div>

          <div class="relative max-w-[1600px] mx-auto flex flex-col gap-4">
            <div class="flex flex-col lg:flex-row items-center justify-between gap-4 text-center lg:text-left">
              <div class="flex flex-col gap-1 max-w-3xl">
                <div class="flex items-center justify-center lg:justify-start gap-2">
                  <span class="hidden sm:inline-block text-white/40 text-xs">•</span>
                  <span class="hidden sm:inline-block font-citation-code text-xs text-white/70">
                    Módulo de Bibliotecarios
                  </span>
                </div>
                <div class="flex flex-wrap items-baseline justify-center lg:justify-start gap-2 mt-0.5">
                  <h1 class="font-display-hero !text-[30px] lg:!text-[36px] font-extrabold text-white tracking-tight !leading-none">
                    Biblioteca
                  </h1>
                  <span class="font-headline-md text-[20px] lg:text-[24px] font-semibold text-[#ecd49c] tracking-wide">
                    Tec Monclova
                  </span>
                </div>
                <p class="font-body-md text-xs !text-[#c3d5f5] !max-w-2xl leading-relaxed">
                  Panel Administrativo de Control y Catalogación del Acervo Físico. Gestione estados de disponibilidad, control técnico de ejemplares, mantenimiento de volúmenes y fichas topográficas Dewey.
                </p>
              </div>
            </div>

            <div class="bg-white/95 backdrop-blur-md p-3.5 rounded-2xl shadow-lg border border-white/40 text-on-surface">
              <form class="flex flex-col lg:flex-row items-stretch gap-2.5" @submit.prevent="runImmediateSearch">
                <div class="relative flex-1 flex items-center">
                  <span
                    :class="[
                      'material-symbols-outlined absolute left-4 text-primary text-xl pointer-events-none',
                      isSearching ? 'animate-spin' : '',
                    ]"
                  >
                    {{ isSearching ? 'progress_activity' : 'search' }}
                  </span>
                  <input
                    id="searchKeyword"
                    v-model="searchKeyword"
                    class="inventory-input w-full !h-11 !min-h-0 !pl-11 !pr-10 !py-0 bg-slate-50 text-on-surface font-body-md !text-xs placeholder:text-slate-400 !rounded-xl border border-slate-200 focus:outline-none focus:ring-2 focus:ring-tecnm-gold focus:bg-white transition-all shadow-inner"
                    placeholder="Buscar por título, tema (ej. Literatura, Derecho), código Dewey o folio..."
                    type="text"
                    autocomplete="off"
                    aria-label="Buscar en el inventario"
                  />
                  <button
                    v-if="searchKeyword"
                    class="absolute right-3 p-1 text-slate-400 hover:text-primary rounded-full transition-colors"
                    title="Borrar búsqueda"
                    type="button"
                    @click="clearSearch"
                  >
                    <span class="material-symbols-outlined text-base">cancel</span>
                  </button>
                </div>
                <button
                  class="h-11 px-7 bg-gradient-to-r from-primary to-[#184580] hover:from-[#001738] hover:to-primary text-white font-headline-sm text-xs rounded-xl transition-all flex items-center justify-center gap-2 shadow-md shadow-primary/30 active:scale-95 border border-white/20 shrink-0"
                  type="submit"
                >
                  <span class="material-symbols-outlined text-tecnm-gold-light text-lg">search</span>
                  <span class="font-bold tracking-wide">Buscar</span>
                </button>
              </form>
            </div>
          </div>
        </section>

        <!-- Metric & Inventory Quick Status Strip (3 columns x 2 rows = 6 cards) -->
        <section class="w-full px-4 sm:px-space-xl pt-5 pb-1 relative z-20">
          <div class="max-w-[1600px] mx-auto inventory-metrics-grid">
            <!-- Fila 1, Columna 1: TOTAL -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-2xl shadow-sm border text-left flex items-center gap-3.5 hover:border-tecnm-gold/50 transition-all cursor-pointer',
                selectedStatus === 'all' ? 'border-primary/40 ring-2 ring-primary/15' : 'border-slate-200/80',
              ]"
              @click="setStatusFilter('all')"
            >
              <div class="w-11 h-11 rounded-xl bg-gradient-to-br from-[#002351] to-[#1b396a] text-[#ecd49c] flex items-center justify-center shrink-0 shadow-sm">
                <span class="material-symbols-outlined text-[22px]">menu_book</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md text-xl xl:text-2xl text-primary font-bold leading-tight tracking-tight whitespace-nowrap">
                  {{ displayMetrics.totalBooks.toLocaleString('es-MX') }}
                </span>
                <span class="font-label-md text-[11px] xl:text-xs font-semibold text-slate-500 uppercase tracking-wider mt-0.5 whitespace-nowrap">
                  Total
                </span>
              </div>
            </button>

            <!-- Fila 1, Columna 2: DISPONIBLES -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-2xl shadow-sm border text-left flex items-center gap-3.5 hover:border-emerald-400/50 transition-all cursor-pointer',
                selectedStatus === 'disponible' ? 'border-[#15803D] ring-2 ring-[#15803D]/20' : 'border-slate-200/80',
              ]"
              @click="toggleStatusFilter('disponible')"
            >
              <div class="w-11 h-11 rounded-xl bg-[#D1FAE5] text-[#15803D] flex items-center justify-center shrink-0">
                <span class="material-symbols-outlined text-[22px]">check_circle</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md text-xl xl:text-2xl text-[#15803D] font-bold leading-tight tracking-tight whitespace-nowrap">
                  {{ displayMetrics.availableCount.toLocaleString('es-MX') }}
                </span>
                <span class="font-label-md text-[11px] xl:text-xs font-semibold text-slate-500 uppercase tracking-wider mt-0.5 whitespace-nowrap">
                  Disponibles
                </span>
              </div>
            </button>

            <!-- Fila 1, Columna 3: PRESTADOS -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-2xl shadow-sm border text-left flex items-center gap-3.5 hover:border-blue-400/50 transition-all cursor-pointer',
                selectedStatus === 'prestado' ? 'border-[#1D4ED8] ring-2 ring-[#1D4ED8]/20' : 'border-slate-200/80',
              ]"
              @click="toggleStatusFilter('prestado')"
            >
              <div class="w-11 h-11 rounded-xl bg-[#DBEAFE] text-[#1D4ED8] flex items-center justify-center shrink-0">
                <span class="material-symbols-outlined text-[22px]">sync_alt</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md text-xl xl:text-2xl text-[#1D4ED8] font-bold leading-tight tracking-tight whitespace-nowrap">
                  {{ displayMetrics.borrowedCount }}
                </span>
                <span class="font-label-md text-[11px] xl:text-xs font-semibold text-slate-500 uppercase tracking-wider mt-0.5 whitespace-nowrap">
                  Prestados
                </span>
              </div>
            </button>

            <!-- Fila 2, Columna 1: REPARACIÓN -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-2xl shadow-sm border text-left flex items-center gap-3.5 hover:border-amber-400/50 transition-all cursor-pointer',
                selectedStatus === 'reparacion' ? 'border-[#D97706] ring-2 ring-[#D97706]/20' : 'border-slate-200/80',
              ]"
              @click="toggleStatusFilter('reparacion')"
            >
              <div class="w-11 h-11 rounded-xl bg-[#FEF3C7] text-[#D97706] flex items-center justify-center shrink-0">
                <span class="material-symbols-outlined text-[22px]">build_circle</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md text-xl xl:text-2xl text-[#D97706] font-bold leading-tight tracking-tight whitespace-nowrap">
                  {{ displayMetrics.repairCount }}
                </span>
                <span class="font-label-md text-[11px] xl:text-xs font-semibold text-slate-500 uppercase tracking-wider mt-0.5 whitespace-nowrap">
                  Reparación
                </span>
              </div>
            </button>

            <!-- Fila 2, Columna 2: EN BAJA -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-2xl shadow-sm border text-left flex items-center gap-3.5 hover:border-rose-400/50 transition-all cursor-pointer',
                selectedStatus === 'baja' ? 'border-[#DC2626] ring-2 ring-[#DC2626]/20' : 'border-slate-200/80',
              ]"
              @click="toggleStatusFilter('baja')"
            >
              <div class="w-11 h-11 rounded-xl bg-[#FEE2E2] text-[#DC2626] flex items-center justify-center shrink-0">
                <span class="material-symbols-outlined text-[22px]">delete_forever</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md text-xl xl:text-2xl text-[#DC2626] font-bold leading-tight tracking-tight whitespace-nowrap">
                  {{ displayMetrics.discardCount }}
                </span>
                <span class="font-label-md text-[11px] xl:text-xs font-semibold text-slate-500 uppercase tracking-wider mt-0.5 whitespace-nowrap">
                  En Baja
                </span>
              </div>
            </button>

            <!-- Fila 2, Columna 3: CATÁLOGO -->
            <button
              type="button"
              :class="[
                'bg-white p-4 rounded-2xl shadow-sm border text-left flex items-center gap-3.5 hover:border-purple-400/50 transition-all cursor-pointer',
                selectedStatus === 'catalogo' ? 'border-[#7C3AED] ring-2 ring-[#7C3AED]/20' : 'border-slate-200/80',
              ]"
              @click="toggleStatusFilter('catalogo')"
            >
              <div class="w-11 h-11 rounded-xl bg-[#EDE9FE] text-[#7C3AED] flex items-center justify-center shrink-0">
                <span class="material-symbols-outlined text-[22px]">auto_stories</span>
              </div>
              <div class="flex flex-col min-w-0">
                <span class="font-headline-md text-xl xl:text-2xl text-[#7C3AED] font-bold leading-tight tracking-tight whitespace-nowrap">
                  {{ displayMetrics.catalogCount }}
                </span>
                <span class="font-label-md text-[11px] xl:text-xs font-semibold text-slate-500 uppercase tracking-wider mt-0.5 whitespace-nowrap">
                  Catálogo
                </span>
              </div>
            </button>
          </div>
        </section>

        <!-- Main Catalog Area: Full Width Grid -->
        <section class="w-full px-4 sm:px-space-xl py-7">
          <div class="max-w-[1600px] mx-auto flex flex-col gap-6">
            <!-- Toolbar & Controls -->
            <div class="bg-white p-4 rounded-xl shadow-[0_2px_12px_rgba(0,35,81,0.04)] border border-slate-100 flex flex-col md:flex-row items-center justify-between gap-space-md">
              <div class="flex items-center gap-space-sm w-full md:w-auto">
                <span
                  :class="[
                    'w-2.5 h-2.5 rounded-full shrink-0',
                    isSearching ? 'bg-amber-500 ring-4 ring-amber-100' : 'bg-emerald-500 ring-4 ring-emerald-100',
                  ]"
                ></span>
                <p class="font-body-md text-sm !text-slate-700 !max-w-none" aria-live="polite">
                  <template v-if="isSearching">Buscando coincidencias...</template>
                  <template v-else>
                    Mostrando <span class="font-bold text-primary">{{ filteredBooks.length }}</span> obras registradas
                  </template>
                </p>
              </div>

              <div class="flex items-center flex-wrap gap-2.5 w-full md:w-auto justify-end">
                <div class="flex items-center bg-slate-100 rounded-lg p-1 border border-slate-200">
                  <button
                    type="button"
                    :class="[
                      'p-1.5 rounded transition-colors',
                      layoutMode === 'grid' ? 'bg-white text-primary shadow-sm' : 'text-slate-500 hover:text-slate-800',
                    ]"
                    title="Vista Cuadrícula"
                    aria-label="Vista Cuadrícula"
                    @click="layoutMode = 'grid'"
                  >
                    <span class="material-symbols-outlined text-lg leading-none">grid_view</span>
                  </button>
                  <button
                    type="button"
                    :class="[
                      'p-1.5 rounded transition-colors',
                      layoutMode === 'list' ? 'bg-white text-primary shadow-sm' : 'text-slate-500 hover:text-slate-800',
                    ]"
                    title="Vista Detallada"
                    aria-label="Vista Detallada"
                    @click="layoutMode = 'list'"
                  >
                    <span class="material-symbols-outlined text-lg leading-none">view_agenda</span>
                  </button>
                </div>
              </div>
            </div>

            <!-- 3-Button Catalog Management Strip -->
            <div class="inventory-actions-grid w-full">
              <button
                type="button"
                class="h-12 px-5 bg-primary-container hover:bg-[#184580] text-white rounded-xl font-label-md text-xs font-semibold flex items-center justify-center gap-2 shadow-sm transition-all active:scale-[0.99] border border-white/10"
                @click="openNewBookModal"
              >
                <span class="material-symbols-outlined text-[20px] text-tecnm-gold-light">add_circle</span>
                <span>+ Registrar Nuevo Ejemplar</span>
              </button>
              <button
                type="button"
                class="h-12 px-5 bg-primary-container hover:bg-[#184580] text-white rounded-xl font-label-md text-xs font-semibold flex items-center justify-center gap-2 shadow-sm transition-all active:scale-[0.99] border border-white/10"
                @click="openEstanteModal"
              >
                <span class="material-symbols-outlined text-[20px] text-tecnm-gold-light">shelves</span>
                <span>+ Registrar Estante</span>
              </button>
              <button
                type="button"
                class="h-12 px-5 bg-primary-container hover:bg-[#184580] text-white rounded-xl font-label-md text-xs font-semibold flex items-center justify-center gap-2 shadow-sm transition-all active:scale-[0.99] border border-white/10"
                @click="openTemasModal"
              >
                <span class="material-symbols-outlined text-[20px] text-tecnm-gold-light">label</span>
                <span>+ Registrar Temas</span>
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
                class="book-card group relative bg-white rounded-2xl p-4 shadow-[0_4px_18px_rgba(0,35,81,0.06)] hover:shadow-[0_20px_35px_-8px_rgba(0,35,81,0.18)] border border-slate-200 hover:border-tecnm-gold/60 cursor-pointer flex flex-col justify-between overflow-visible transition-all duration-300"
                @click="openFichaModal(book.id)"
              >
                <div>
                  <div class="flex items-center justify-between mb-3">
                    <span
                      :class="[
                        'px-2.5 py-0.5 rounded-full text-[11px] font-bold border flex items-center gap-1.5 shadow-sm',
                        STATUS_META[book.status].statusClass,
                      ]"
                    >
                      <span :class="['w-1.5 h-1.5 rounded-full', STATUS_META[book.status].dotClass]"></span>
                      <span>{{ STATUS_META[book.status].cardLabel }}</span>
                    </span>
                    <span class="font-citation-code text-[11px] font-bold text-primary bg-slate-100 px-2 py-0.5 rounded">
                      {{ book.folio }}
                    </span>
                  </div>

                  <div class="flex gap-3.5 items-start">
                    <div class="book-stage shrink-0">
                      <div
                        :class="[
                          'book-cover-3d relative w-[90px] h-32 rounded-r-md rounded-l-[2px] shadow-[5px_7px_16px_rgba(0,25,60,0.35)] bg-gradient-to-br flex flex-col justify-between p-2 text-white border-l-4 border-y border-r border-white/20 overflow-hidden',
                          book.coverGradient,
                          book.coverBorderColor,
                          book.status === 'baja' ? 'opacity-90' : '',
                        ]"
                      >
                        <div class="book-spine-lighting absolute inset-0 pointer-events-none z-20"></div>
                        <div class="relative z-10 flex justify-between items-start">
                          <span :class="['font-citation-code text-[7px] font-bold tracking-widest', book.coverTagColor]">
                            ITSM
                          </span>
                          <span :class="['material-symbols-outlined text-[11px]', book.coverTagColor]">
                            {{ book.coverIcon }}
                          </span>
                        </div>
                        <div class="relative z-10 my-auto text-center">
                          <p
                            :class="[
                              'font-headline-sm text-[9px] leading-tight font-extrabold tracking-wider drop-shadow',
                              book.id === 2 ? '!text-white' : 'gold-foil-text',
                            ]"
                          >
                            {{ book.shortTitle }}
                          </p>
                          <p :class="['font-label-sm text-[6.5px] tracking-tight mt-0.5', book.coverSubtitleColor]">
                            {{ book.coverSubtitle }}
                          </p>
                          <div :class="['w-6 h-0.5 mx-auto mt-1 rounded-full', book.coverBarColor]"></div>
                        </div>
                        <div class="relative z-10 flex items-center justify-between text-[6.5px] text-white/80 border-t border-white/15 pt-1 font-citation-code">
                          <span class="truncate max-w-[46px]">{{ book.coverAuthor }}</span>
                          <span>{{ book.coverEdition }}</span>
                        </div>
                      </div>
                    </div>

                    <div class="flex flex-col min-w-0 flex-1">
                      <h3 class="font-headline-sm !text-[14px] leading-snug text-primary group-hover:text-[#184580] line-clamp-2 transition-colors font-bold">
                        {{ book.title }}
                      </h3>
                      <p class="font-body-md text-[11.5px] !text-slate-600 mt-0.5 line-clamp-1">
                        <span class="font-semibold text-primary">Autor:</span> {{ book.author }}
                      </p>
                      <p class="font-citation-code text-[10px] !text-slate-500 mt-1 line-clamp-1">
                        {{ book.note }}
                      </p>
                      <div class="mt-2 flex flex-wrap items-center gap-1">
                        <span
                          :class="[
                            'font-citation-code text-[10px] font-semibold px-1.5 py-0.5 rounded border',
                            book.deweyBadgeClass,
                          ]"
                        >
                          Dewey: {{ book.dewey }}
                        </span>
                        <span class="font-citation-code text-[10px] text-slate-700 bg-slate-100 px-1.5 py-0.5 rounded">
                          Cutter: {{ book.cutter }}
                        </span>
                      </div>
                    </div>
                  </div>
                </div>

                <div class="mt-3 pt-2.5 border-t border-slate-100 flex items-center justify-between text-slate-600">
                  <div class="flex items-center gap-1 font-body-sm text-[11px] min-w-0">
                    <span
                      :class="[
                        'material-symbols-outlined text-[14px] shrink-0',
                        book.status === 'baja' ? 'text-rose-600' : 'text-tecnm-gold',
                      ]"
                    >
                      shelves
                    </span>
                    <span class="font-semibold text-slate-700 truncate">Estante {{ book.shelf }}</span>
                  </div>
                  <button
                    type="button"
                    class="px-2.5 py-1 bg-primary/10 hover:bg-primary hover:text-white text-primary font-label-sm text-[11px] font-semibold rounded-lg transition-all flex items-center gap-1 shrink-0"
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

              <div class="p-3 rounded-xl bg-amber-50/70 border border-amber-200 text-xs text-slate-700 leading-relaxed">
                <p class="font-bold !text-slate-900 mb-1 flex items-center gap-1">
                  <span class="material-symbols-outlined text-sm text-tecnm-gold">sticky_note_2</span>
                  Nota Interna de Catalogación ITSM:
                </p>
                <span>{{ activeBook.recommendation }}</span>
              </div>

              <div class="flex flex-col gap-2 pt-1">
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
                  <span class="material-symbols-outlined text-base text-[#DC2626] shrink-0 mt-0.5">block</span>
                  <span>
                    Ejemplar <strong>dado de baja por dictamen</strong>. Su estatus es definitivo y no puede volver a cambiar de estado ni prestarse (solo puedes consultar o corregir sus datos bibliográficos).
                  </span>
                </div>
                <div class="inv-grid-3">
                  <button
                    type="button"
                    class="h-11 px-4 bg-primary hover:bg-[#184580] text-white font-label-sm text-xs font-bold rounded-xl flex items-center justify-center gap-2 transition-colors shadow-md hover:shadow-lg active:scale-[0.99] cursor-pointer disabled:opacity-50 disabled:cursor-not-allowed"
                    :disabled="isSubmitting || activeBook.status === 'prestado' || activeBook.status === 'baja'"
                    :title="
                      activeBook.status === 'prestado'
                        ? 'Para cambiar el estado, primero devuelve el ejemplar en Circulación y Préstamos'
                        : activeBook.status === 'baja'
                          ? 'Un ejemplar dado de baja tiene estatus definitivo'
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
                    :disabled="activeBook?.status === 'prestado' || activeBook?.status === 'baja'"
                    :class="[
                      'inventory-select w-full !h-10 !min-h-0 !px-3 !py-0 !rounded-lg border font-semibold !text-xs',
                      activeBook?.status === 'prestado' || activeBook?.status === 'baja'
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
                      En proceso de baja (Dictamen definitivo)
                    </option>
                    <option value="catalogo">En catálogo</option>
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

              <div>
                <label class="block font-bold text-slate-700 mb-1" for="editNote">
                  Nota / Volumen / Edición / Editorial:
                </label>
                <input
                  id="editNote"
                  v-model="editForm.note"
                  class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                  required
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

              <div>
                <label class="block font-bold text-slate-700 mb-1" for="editRecommendation">
                  Nota Interna de Catalogación:
                </label>
                <textarea
                  id="editRecommendation"
                  v-model="editForm.recommendation"
                  class="inventory-input w-full !p-2.5 bg-white text-slate-800 !rounded-lg border border-slate-300 font-normal focus:ring-2 focus:ring-primary focus:border-primary !text-xs leading-relaxed"
                  rows="2"
                ></textarea>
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
                    <option value="catalogo">🟣 En catálogo (Revisión técnica)</option>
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
                <span>Los préstamos se gestionan en Circulación y Préstamos, y las bajas definitivas mediante el botón "Dar de Baja".</span>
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
          <div class="bg-white max-w-3xl w-full rounded-2xl shadow-2xl border border-slate-200 flex flex-col overflow-hidden max-h-[92vh]">
            <div class="bg-[#002351] text-white px-6 py-4 flex items-center justify-between border-b border-[#C5A059]/40">
              <div class="flex items-center gap-2.5">
                <span class="w-8 h-8 rounded-lg bg-white/10 flex items-center justify-center text-tecnm-gold">
                  <span class="material-symbols-outlined text-lg">library_add</span>
                </span>
                <div>
                  <h3 id="nuevoEjemplarTitle" class="font-headline-sm !text-sm font-bold tracking-wide text-white">
                    Registrar Nuevo Ejemplar
                  </h3>
                  <p class="font-label-sm text-[11px] !text-[#acc7ff]">
                    Sistema Integral de Gestión Bibliotecaria • TecNM Campus Monclova
                  </p>
                </div>
              </div>
              <button
                type="button"
                class="w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white flex items-center justify-center transition-colors"
                title="Cerrar"
                aria-label="Cerrar"
                @click="closeNewBookModal"
              >
                <span class="material-symbols-outlined text-lg">close</span>
              </button>
            </div>

            <div class="bg-gradient-to-r from-slate-50 via-blue-50/40 to-slate-50 border-b border-slate-200 px-6 py-3.5 flex flex-col sm:flex-row items-center justify-between gap-3">
              <div class="flex items-center gap-3">
                <div class="w-12 h-16 rounded-r bg-primary text-white p-1.5 flex flex-col justify-between shadow-sm border-l-2 border-l-[#C5A059] shrink-0 text-center">
                  <span class="font-citation-code text-[6.5px] font-bold text-tecnm-gold">ITSM</span>
                  <span class="material-symbols-outlined text-[14px] text-white/80 mx-auto">auto_stories</span>
                  <span class="text-[6px] text-[#c7d9fb] font-citation-code">2025</span>
                </div>
                <div class="flex flex-col">
                  <div class="flex items-center gap-1.5">
                    <span class="px-2 py-0.5 rounded text-[10.5px] font-bold bg-primary text-white font-citation-code">
                      Folio Asignado: {{ newBookForm.folio }}
                    </span>
                    <span class="px-2 py-0.5 rounded text-[10.5px] font-semibold bg-emerald-100 text-emerald-800 border border-emerald-200">
                      Nuevo Ingreso
                    </span>
                  </div>
                  <p class="text-xs !text-slate-600 mt-1 font-medium">
                    Etiqueta Topográfica Dewey:
                    <span class="font-citation-code font-bold text-primary">{{ newBookForm.dewey || '—' }}</span> •
                    Cutter:
                    <span class="font-citation-code font-bold text-slate-800">{{ newBookForm.cutter || '—' }}</span> •
                    Estante:
                    <span class="font-citation-code font-bold text-primary">{{ newBookForm.shelf || '—' }}</span>
                  </p>
                </div>
              </div>
              <span class="text-[11px] text-slate-500 bg-white px-2.5 py-1 rounded-lg border border-slate-200 shrink-0 font-medium">
                Asignación automática de inventario
              </span>
            </div>

            <form class="p-6 overflow-y-auto flex flex-col gap-4 text-xs" @submit.prevent="saveNewBook(false)">
              <div class="inv-grid-3">
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="newFolio">Folio / No. Inventario:</label>
                  <input
                    id="newFolio"
                    v-model="newBookForm.folio"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-slate-100 text-slate-600 !rounded-lg border border-slate-200 font-citation-code font-bold cursor-not-allowed !text-xs"
                    readonly
                    type="text"
                  />
                </div>
                <div class="sm:col-span-2">
                  <label class="block font-bold text-slate-700 mb-1" for="newTitle">
                    Título de la Obra: <span class="text-rose-600">*</span>
                  </label>
                  <input
                    id="newTitle"
                    v-model="newBookForm.title"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                    placeholder="Ej. Cálculo de una Variable y Trascendentes Tempranas"
                    required
                    type="text"
                  />
                </div>
              </div>

              <div>
                <label class="block font-bold text-slate-700 mb-1" for="newAuthor">
                  Autor(es): <span class="text-rose-600">*</span>
                </label>
                <input
                  id="newAuthor"
                  v-model="newBookForm.author"
                  class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                  placeholder="Ej. James Stewart, Daniel K. Clegg, Saleem Watson"
                  required
                  type="text"
                />
              </div>

              <div class="inv-grid-3">
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="newShelf">
                    Estante Físico: <span class="text-rose-600">*</span>
                  </label>
                  <select
                    id="newShelf"
                    v-model="newBookForm.shelf"
                    class="inventory-select w-full !h-10 !min-h-0 !pl-3 !pr-8 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-citation-code font-bold focus:ring-2 focus:ring-primary focus:border-primary !text-xs cursor-pointer"
                    required
                  >
                    <option v-for="shelfOption in availableShelves" :key="shelfOption" :value="shelfOption">
                      Estante {{ shelfOption }}
                    </option>
                  </select>
                </div>
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="newDewey">
                    Clasificación Dewey (CDD): <span class="text-rose-600">*</span>
                  </label>
                  <input
                    id="newDewey"
                    v-model="newBookForm.dewey"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-citation-code font-bold focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                    placeholder="Ej. QA303.2, TK454, TJ265"
                    required
                    type="text"
                  />
                </div>
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="newCutter">
                    Clave Cutter-Sanborn: <span class="text-rose-600">*</span>
                  </label>
                  <input
                    id="newCutter"
                    v-model="newBookForm.cutter"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-citation-code font-bold focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                    placeholder="Ej. .S74 2023, .H39"
                    required
                    type="text"
                  />
                </div>
              </div>

              <div class="inv-grid-2">
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="newTopic">
                    Tema / Especialidad de la Obra: <span class="text-rose-600">*</span>
                  </label>
                  <select
                    id="newTopic"
                    v-model="newBookForm.topic"
                    class="inventory-select w-full !h-10 !min-h-0 !pl-3.5 !pr-10 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-semibold focus:ring-2 focus:ring-primary focus:border-primary !text-xs cursor-pointer"
                    required
                  >
                    <option v-for="topicOption in availableTopics" :key="topicOption" :value="topicOption">
                      {{ topicOption }}
                    </option>
                  </select>
                </div>
                <div>
                  <label class="block font-bold text-slate-700 mb-1" for="newNote">
                    Nota (Volumen, Edición y Detalles):
                  </label>
                  <input
                    id="newNote"
                    v-model="newBookForm.note"
                    class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-medium focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                    placeholder="Ej. 9na Edición • Volumen 1 • McGraw-Hill"
                    type="text"
                  />
                </div>
              </div>

              <div>
                <span class="block font-bold text-slate-700 mb-1.5">Estatus Inicial del Ejemplar:</span>
                <div class="inv-grid-2">
                  <label class="flex items-center gap-2 p-2.5 rounded-lg border border-emerald-200 bg-emerald-50/60 cursor-pointer hover:bg-emerald-100/50 transition-colors">
                    <input v-model="newBookForm.status" class="text-primary focus:ring-primary" name="nuevo_status" type="radio" value="disponible" />
                    <span class="font-bold text-[#15803D] text-[11px]">Disponible</span>
                  </label>
                  <label class="flex items-center gap-2 p-2.5 rounded-lg border border-purple-200 bg-purple-50/60 cursor-pointer hover:bg-purple-100/50 transition-colors">
                    <input v-model="newBookForm.status" class="text-primary focus:ring-primary" name="nuevo_status" type="radio" value="catalogo" />
                    <span class="font-bold text-[#7C3AED] text-[11px]">En catalogación</span>
                  </label>
                </div>
              </div>

              <div class="pt-3 border-t border-slate-200 flex items-center justify-end gap-2.5 mt-2">
                <button
                  type="button"
                  class="px-5 py-2.5 rounded-xl border border-slate-300 text-slate-700 hover:bg-slate-100 font-bold transition-colors"
                  :disabled="isSubmitting"
                  @click="closeNewBookModal"
                >
                  Cancelar
                </button>
                <button
                  type="button"
                  class="px-4 py-2.5 rounded-xl border border-primary/30 text-primary hover:bg-primary/5 font-bold transition-colors disabled:opacity-60"
                  :disabled="isSubmitting"
                  @click="saveNewBook(true)"
                >
                  Guardar y añadir otro
                </button>
                <button
                  type="submit"
                  class="px-6 py-2.5 rounded-xl bg-primary hover:bg-[#184580] text-white font-bold transition-all shadow-md flex items-center gap-1.5 active:scale-95 disabled:opacity-60"
                  :disabled="isSubmitting"
                >
                  <span class="material-symbols-outlined text-sm text-tecnm-gold-light">check</span>
                  <span>Guardar</span>
                </button>
              </div>
            </form>
          </div>
        </div>

        <!-- Modal 4: Registrar Nuevo Estante -->
        <div
          v-if="showEstanteModal"
          class="fixed inset-0 z-50 bg-[#001838]/60 backdrop-blur-sm flex items-center justify-center p-4"
          role="dialog"
          aria-modal="true"
          aria-labelledby="estanteModalTitle"
          @click.self="closeEstanteModal"
        >
          <div class="bg-white max-w-lg w-full rounded-2xl shadow-2xl border border-slate-200 flex flex-col overflow-hidden max-h-[92vh]">
            <div class="bg-[#002351] text-white px-6 py-4 flex items-center justify-between border-b border-[#C5A059]/40">
              <div class="flex items-center gap-2.5">
                <span class="w-8 h-8 rounded-lg bg-white/10 flex items-center justify-center text-tecnm-gold">
                  <span class="material-symbols-outlined text-lg">shelves</span>
                </span>
                <h3 id="estanteModalTitle" class="font-headline-sm !text-sm font-bold tracking-wide text-white">
                  Registrar Nuevo Estante
                </h3>
              </div>
              <button
                type="button"
                class="w-8 h-8 rounded-full bg-white/10 hover:bg-white/20 text-white flex items-center justify-center transition-colors"
                title="Cerrar"
                aria-label="Cerrar"
                @click="closeEstanteModal"
              >
                <span class="material-symbols-outlined text-lg">close</span>
              </button>
            </div>

            <form class="p-6 flex flex-col gap-4 text-xs" @submit.prevent="saveNewEstante">
              <div>
                <div class="flex items-center justify-between mb-1">
                  <label class="block font-bold text-slate-700" for="estanteCodigo">
                    Código del Estante: <span class="text-rose-600">*</span>
                  </label>
                  <span class="font-citation-code text-[11px] font-semibold text-primary bg-blue-50 px-2 py-0.5 rounded border border-blue-100">
                    Siguiente consecutivo: {{ nextConsecutiveShelfCode }}
                  </span>
                </div>
                <input
                  id="estanteCodigo"
                  v-model="estanteCodigo"
                  class="inventory-input w-full !h-10 !min-h-0 !px-3 !py-0 bg-white text-slate-800 !rounded-lg border border-slate-300 font-citation-code font-bold focus:ring-2 focus:ring-primary focus:border-primary !text-xs"
                  :placeholder="`Ej. ${nextConsecutiveShelfCode} (Estante.Columna 1-3.Repisa 1-5)`"
                  required
                  type="text"
                  @input="estanteError = ''"
                />
                <p
                  v-if="estanteError"
                  class="mt-2 px-3 py-2 rounded-lg bg-rose-50 border border-rose-200 !text-rose-700 text-[11px] font-semibold flex items-center gap-1.5"
                  role="alert"
                >
                  <span class="material-symbols-outlined text-sm text-rose-600">error</span>
                  <span>{{ estanteError }}</span>
                </p>
              </div>

              <div class="pt-3 border-t border-slate-200 flex items-center justify-end gap-2.5 mt-2">
                <button
                  type="button"
                  class="px-5 py-2.5 rounded-xl border border-slate-300 text-slate-700 hover:bg-slate-100 font-bold transition-colors"
                  :disabled="isSubmitting"
                  @click="closeEstanteModal"
                >
                  Cancelar
                </button>
                <button
                  type="submit"
                  class="px-6 py-2.5 rounded-xl bg-primary hover:bg-[#184580] text-white font-bold transition-all shadow-md flex items-center gap-1.5 active:scale-95 disabled:opacity-60"
                  :disabled="isSubmitting"
                >
                  <span class="material-symbols-outlined text-sm text-tecnm-gold-light">check</span>
                  <span>Guardar Estante</span>
                </button>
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
      </main>
</template>

<style scoped>
.inventory-select {
  padding-left: 0.875rem !important;
  padding-right: 2.5rem !important;
  background-position: right 0.75rem center !important;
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
