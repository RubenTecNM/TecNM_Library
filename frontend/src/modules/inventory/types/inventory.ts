export type BookStatusKey = 'disponible' | 'prestado' | 'reparacion' | 'baja' | 'catalogo'

export type InventorySortKey = 'dewey' | 'status' | 'relevance' | 'barcode'

export type InventorySearchField = 'all' | 'title' | 'dewey' | 'folio' | 'publisher' | 'editorial' | 'edition' | 'edicion'

export interface StatusMeta {
  id: number
  key: BookStatusKey
  label: string
  cardLabel: string
  statusClass: string
  dotClass: string
  pillBgClass: string
  badgeBgClass: string
}

export interface BookApiDto {
  id: number
  title: string
  note?: string | null
  author?: string | null
  edition?: string | null
  publisherId?: number | null
  publisherName?: string | null
  folio: string
  dewey: string
  cutter: string
  statusId: number
  statusName: string
  shelfId: number
  shelfName: string
  availableText: string
  availabilityPercent: number
  topics?: string[] | null
  isbn?: string | null
}

export interface BookMetricsApiDto {
  totalBooks: number
  availableCount: number
  borrowedCount: number
  repairCount: number
  discardCount: number
  catalogCount: number
}

export interface NextFolioApiDto {
  nextFolio: string
  numericFolio: number
}

export interface PublisherApiDto {
  id: number
  name: string
}

export interface BookSearchParams {
  search?: string
  field?: 'all' | 'title' | 'author' | 'dewey' | 'cutter' | 'folio' | 'barcode' | 'shelf' | 'topic' | 'publisher' | 'editorial' | 'edition' | 'edicion'
  status?: 'all' | BookStatusKey
  sortBy?: InventorySortKey
}

export interface CreateBookPayload {
  title: string
  author?: string
  note?: string
  edition: string
  publisherId?: number
  publisherName?: string
  folio: string
  isbn: string
  dewey: string
  cutter: string
  initialStatus: 'Disponible' | 'En Catálogo'
  estanteNumber: number
  columnNumber: number
  levelNumber: number
  topicId: number
  topicIds?: number[]
  statusId?: number
  shelfId?: number
  shelfName?: string
  topics?: string[]
}

export interface UpdateBookPayload {
  title: string
  author?: string
  note?: string
  edition?: string
  publisherId?: number
  publisherName?: string
  folio?: string
  dewey: string
  cutter: string
  statusId: number
  shelfName?: string
  topics?: string[]
}

export interface UpdateBookStatusPayload {
  statusId: number
  note?: string
}

export interface BookItem {
  id: number
  title: string
  author: string
  edition: string
  publisher: string
  publisherId: number
  note: string
  folio: string
  dewey: string
  cutter: string
  shelf: string
  shelfId: number
  status: BookStatusKey
  available: string
  barWidth: number
  code: string
  shortTitle: string
  coverSubtitle: string
  coverAuthor: string
  coverEdition: string
  coverIcon: string
  coverGradient: string
  coverBorderColor: string
  coverTagColor: string
  coverSubtitleColor: string
  coverBarColor: string
  deweyBadgeClass: string
  recommendation: string
  topics: string[]
}

export interface MetricsSummary {
  totalBooks: number
  availableCount: number
  borrowedCount: number
  repairCount: number
  discardCount: number
  catalogCount: number
}

export interface ShelfRackDto {
  rackNumber: number
  columns: number
  levels: number
  positions: number
}
