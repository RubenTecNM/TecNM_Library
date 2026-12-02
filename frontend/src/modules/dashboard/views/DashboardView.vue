<script setup lang="ts">
import axios from 'axios'
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import InstitutionalHeader from '../../../shared/components/InstitutionalHeader.vue'
import {
  fetchDashboardSummary,
  type DashboardPeriodKey,
  type DashboardSummaryDto,
} from '../api/dashboardApi'

const PERIOD_OPTIONS: DashboardPeriodKey[] = ['Hoy', 'Semanal', 'Mensual', 'Ciclo']
const DONUT_CIRCUMFERENCE = 2 * Math.PI * 52 // ~326.73 for r=52

const EMPTY_SUMMARY: DashboardSummaryDto = {
  period: 'Ciclo',
  visitsLabel: 'Visitas del Ciclo',
  totalAcervo: 0,
  visits: 0,
  activeLoans: 0,
  returnRate: 'N/A',
  returnBadge: 'Sin datos',
  peakText: 'Sin visitas registradas en el periodo',
  menCount: 0,
  womenCount: 0,
  weeklyBars: [
    { label: 'Lun', morning: 0, afternoon: 0, isPeak: false },
    { label: 'Mar', morning: 0, afternoon: 0, isPeak: false },
    { label: 'Mié', morning: 0, afternoon: 0, isPeak: false },
    { label: 'Jue', morning: 0, afternoon: 0, isPeak: false },
    { label: 'Vie', morning: 0, afternoon: 0, isPeak: false },
  ],
  careers: [],
  topBooks: [],
}

const router = useRouter()
const selectedPeriod = ref<DashboardPeriodKey>('Ciclo')
const snapshot = ref<DashboardSummaryDto>({ ...EMPTY_SUMMARY })
const isLoading = ref(false)
const apiError = ref('')
const feedbackMessage = ref('')
let dashboardController: AbortController | null = null

async function loadDashboard() {
  dashboardController?.abort()
  const controller = new AbortController()
  dashboardController = controller

  isLoading.value = true
  apiError.value = ''

  try {
    snapshot.value = await fetchDashboardSummary(selectedPeriod.value, controller.signal)
  } catch (error) {
    if (axios.isCancel(error) || (error as { name?: string })?.name === 'AbortError') {
      return
    }
    apiError.value = 'No se pudo cargar la información del dashboard desde el servidor.'
  } finally {
    if (dashboardController === controller) {
      isLoading.value = false
    }
  }
}

watch(selectedPeriod, () => {
  void loadDashboard()
})

onMounted(() => {
  void loadDashboard()
})

onBeforeUnmount(() => {
  dashboardController?.abort()
})

const genderDistribution = computed(() => {
  const men = snapshot.value.menCount
  const women = snapshot.value.womenCount
  const rawTotal = men + women
  if (rawTotal === 0) {
    return {
      total: 0,
      men: 0,
      women: 0,
      menPct: 0,
      womenPct: 0,
      menDash: `0 ${DONUT_CIRCUMFERENCE.toFixed(1)}`,
      womenDash: `0 ${DONUT_CIRCUMFERENCE.toFixed(1)}`,
      womenOffset: 0,
    }
  }

  const menRatio = men / rawTotal
  const womenRatio = women / rawTotal
  const menPct = Math.round(menRatio * 100)
  const womenPct = 100 - menPct
  const menArc = Number((DONUT_CIRCUMFERENCE * menRatio).toFixed(1))
  const womenArc = Number((DONUT_CIRCUMFERENCE * womenRatio).toFixed(1))

  return {
    total: rawTotal,
    men,
    women,
    menPct,
    womenPct,
    menDash: `${menArc} ${(DONUT_CIRCUMFERENCE - menArc).toFixed(1)}`,
    womenDash: `${womenArc} ${(DONUT_CIRCUMFERENCE - womenArc).toFixed(1)}`,
    womenOffset: -menArc,
  }
})

const careerPalette = [
  '#1B396A', // Azul Marino TecNM
  '#C5A059', // Dorado TecNM
  '#3B82F6', // Cerulean (Info)
  '#15803D', // Deep Forest Green (Success)
  '#8B5CF6', // Royal Iris Violet (Especial)
  '#D97706', // Rich Goldenrod (Warning)
  '#DC2626', // Vivid Ruby Red (Danger)
]

const careerSegments = computed(() => {
  const list = snapshot.value.careers
  if (list.length === 0) return []
  const totalPct = list.reduce((sum, c) => sum + c.percent, 0) || 100
  const gapPx = list.length > 1 ? 2.5 : 0
  let cumulative = 0

  return list.map((career, idx) => {
    const ratio = career.percent / totalPct
    const rawArc = DONUT_CIRCUMFERENCE * ratio
    const visibleArc = Number(Math.max(1, rawArc - gapPx).toFixed(1))
    const offset = -Number(cumulative.toFixed(1))
    cumulative += rawArc
    return {
      ...career,
      color: careerPalette[idx % careerPalette.length],
      dashArray: `${visibleArc} ${Math.max(0, DONUT_CIRCUMFERENCE - visibleArc).toFixed(1)}`,
      dashOffset: offset,
    }
  })
})

const topCareer = computed(() => {
  if (snapshot.value.careers.length === 0) return null
  return snapshot.value.careers.reduce((best, item) => (item.percent > best.percent ? item : best), snapshot.value.careers[0])
})

const weeklyScale = computed(() => {
  const totals = snapshot.value.weeklyBars.map((d) => d.morning + d.afternoon)
  const highest = Math.max(0, ...totals)
  const step = highest <= 4 ? 1 : highest <= 20 ? 5 : highest <= 100 ? 25 : Math.ceil(highest / 4 / 25) * 25
  const maxVal = Math.max(4, step * 4)
  return {
    maxVal,
    ticks: [
      { value: maxVal, y: 20 },
      { value: Math.round((maxVal * 3) / 4), y: 50 },
      { value: Math.round(maxVal / 2), y: 80 },
      { value: Math.round(maxVal / 4), y: 110 },
      { value: 0, y: 140 },
    ],
  }
})

const weeklyBarsGeometry = computed(() => {
  const days = snapshot.value.weeklyBars
  const maxVal = weeklyScale.value.maxVal
  const maxBarHeight = 120
  const baseline = 140
  const usableWidth = 450
  const slotWidth = usableWidth / Math.max(1, days.length)
  const barWidth = 46

  return days.map((day, idx) => {
    const total = day.morning + day.afternoon
    const height = total > 0 ? Math.max(6, Math.round((total / maxVal) * maxBarHeight)) : 0
    const x = Math.round(35 + idx * slotWidth + (slotWidth - barWidth) / 2)
    return {
      ...day,
      total,
      x,
      width: barWidth,
      centerX: x + barWidth / 2,
      height,
      y: baseline - height,
    }
  })
})

const topBooksWithProgress = computed(() => {
  const books = snapshot.value.topBooks.slice(0, 5)
  const maxLoans = Math.max(1, ...books.map((b) => b.loans))
  const barColors = ['bg-[#1B396A]', 'bg-[#1D4ED8]', 'bg-[#1D4ED8]', 'bg-[#C5A059]', 'bg-[#C5A059]']
  return books.map((book, idx) => ({
    ...book,
    barWidthPct: Math.min(100, Math.max(12, Math.round((book.loans / maxLoans) * 90))),
    barColor: barColors[idx % barColors.length],
  }))
})

function exportReport() {
  const s = snapshot.value
  const lines = [
    `Informe Ejecutivo Biblioteca TecNM Campus Monclova,Periodo: ${selectedPeriod.value}`,
    '',
    'Indicador,Valor',
    `Total Acervo,${s.totalAcervo}`,
    `${s.visitsLabel},${s.visits}`,
    `Préstamos Activos,${s.activeLoans}`,
    `Tasa de Devolución,${s.returnRate}`,
    '',
    'Carrera,Porcentaje,Préstamos,Visitas',
    ...s.careers.map((c) => `"${c.name}",${c.percent}%,${c.loans},${c.visits}`),
    '',
    'Top Libros,Autor,Préstamos,Dewey',
    ...s.topBooks.map((b) => `"${b.title}","${b.author}",${b.loans},"${b.dewey}"`),
  ]

  const blob = new Blob(['\uFEFF' + lines.join('\n')], { type: 'text/csv;charset=utf-8;' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = `Informe_Dashboard_${selectedPeriod.value}_TecNM_Monclova.csv`
  link.click()
  URL.revokeObjectURL(url)

  feedbackMessage.value = `Informe exportado correctamente (${selectedPeriod.value}).`
}
</script>

<template>
  <div class="dashboard-view flex flex-col flex-1 min-h-screen bg-[#F4F6F9]">
    <InstitutionalHeader />

    <main class="w-full flex-1 px-4 sm:px-8 py-6 flex flex-col gap-6">
      <!-- Encabezado de Contexto Ejecutivo -->
      <section class="flex flex-col md:flex-row md:items-center justify-between gap-4 bg-white p-5 rounded-xl border border-slate-200 shadow-sm">
        <div class="flex flex-col gap-0.5">
          <h2 class="font-headline-sm !text-lg font-bold text-[#1E293B] tracking-tight">
            Dashboard General
          </h2>
          <p class="text-xs text-[#64748B]">
            Indicadores ejecutivos de acervo, circulación y asistencias • Campus Monclova
          </p>
        </div>

        <div class="flex flex-wrap items-center gap-3">
          <div class="flex items-center bg-slate-100 p-1 rounded-lg border border-slate-200" role="tablist" aria-label="Periodo del dashboard">
            <button
              v-for="period in PERIOD_OPTIONS"
              :key="period"
              type="button"
              role="tab"
              :aria-selected="selectedPeriod === period"
              :disabled="isLoading"
              :class="[
                'px-3 py-1 text-xs rounded-md transition-all cursor-pointer',
                selectedPeriod === period
                  ? 'bg-white text-[#1B396A] font-semibold shadow-sm'
                  : 'text-[#64748B] hover:text-[#1E293B]',
              ]"
              @click="selectedPeriod = period"
            >
              {{ period }}
            </button>
          </div>
          <button
            type="button"
            class="flex items-center gap-2 bg-[#1B396A] hover:bg-[#244B88] text-white px-4 py-2 rounded-lg font-headline-sm text-xs font-semibold shadow-sm transition-colors cursor-pointer"
            @click="exportReport"
          >
            <span class="material-symbols-outlined text-[18px] text-[#C5A059]">sim_card_download</span>
            <span>Exportar Informe</span>
          </button>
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
          class="px-2.5 py-1 rounded-lg bg-rose-100 hover:bg-rose-200 font-semibold transition-colors cursor-pointer"
          @click="loadDashboard"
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
          class="p-1 rounded hover:bg-emerald-100 cursor-pointer"
          aria-label="Cerrar aviso"
          @click="feedbackMessage = ''"
        >
          <span class="material-symbols-outlined text-[16px]">close</span>
        </button>
      </div>

      <!-- 4 Tarjetas KPIs Superiores -->
      <section class="dash-kpi-grid" :class="{ 'opacity-70 transition-opacity': isLoading }">
        <!-- KPI 1: INVENTARIO -->
        <div class="relative bg-white rounded-xl border border-slate-200 pt-1 shadow-sm hover:shadow-md transition-all overflow-hidden flex flex-col justify-between">
          <div class="absolute top-0 left-0 right-0 h-1 bg-[#1B396A]"></div>
          <div class="p-5 flex flex-col gap-2">
            <div class="flex items-center justify-between">
              <span class="text-xs font-semibold text-[#64748B] uppercase tracking-wider">INVENTARIO</span>
              <div class="w-8 h-8 rounded-lg bg-blue-50 text-[#1B396A] flex items-center justify-center">
                <span class="material-symbols-outlined text-[20px]">menu_book</span>
              </div>
            </div>
            <div class="py-2 text-center">
              <span class="font-headline-lg !text-4xl font-extrabold text-[#1E293B] tracking-tight">
                {{ snapshot.totalAcervo.toLocaleString('es-MX') }}
              </span>
            </div>
            <div class="flex items-center justify-between pt-2 border-t border-slate-100 text-[11px] text-[#64748B]">
              <span>Acervo catalogado</span>
              <span class="text-emerald-700 font-semibold">En línea</span>
            </div>
          </div>
        </div>

        <!-- KPI 2: Visitas -->
        <div class="relative bg-white rounded-xl border border-slate-200 pt-1 shadow-sm hover:shadow-md transition-all overflow-hidden flex flex-col justify-between">
          <div class="absolute top-0 left-0 right-0 h-1 bg-[#C5A059]"></div>
          <div class="p-5 flex flex-col gap-2">
            <div class="flex items-center justify-between">
              <span class="text-xs font-semibold text-[#64748B] uppercase tracking-wider">
                {{ snapshot.visitsLabel }}
              </span>
              <div class="w-8 h-8 rounded-lg bg-amber-50 text-[#C5A059] flex items-center justify-center">
                <span class="material-symbols-outlined text-[20px]">group</span>
              </div>
            </div>
            <div class="py-2 text-center">
              <span class="font-headline-lg !text-4xl font-extrabold text-[#1E293B] tracking-tight">
                {{ snapshot.visits.toLocaleString('es-MX') }}
              </span>
            </div>
            <div class="flex items-center justify-between pt-2 border-t border-slate-100 text-[11px] text-[#64748B]">
              <span>Asistencia en sala</span>
              <span class="text-[#C5A059] font-semibold">Periodo: {{ selectedPeriod }}</span>
            </div>
          </div>
        </div>

        <!-- KPI 3: Préstamos Activos -->
        <div class="relative bg-white rounded-xl border border-slate-200 pt-1 shadow-sm hover:shadow-md transition-all overflow-hidden flex flex-col justify-between">
          <div class="absolute top-0 left-0 right-0 h-1 bg-[#1D4ED8]"></div>
          <div class="p-5 flex flex-col gap-2">
            <div class="flex items-center justify-between">
              <span class="text-xs font-semibold text-[#64748B] uppercase tracking-wider">Préstamos Activos</span>
              <div class="w-8 h-8 rounded-lg bg-blue-50 text-[#1D4ED8] flex items-center justify-center">
                <span class="material-symbols-outlined text-[20px]">assignment_turned_in</span>
              </div>
            </div>
            <div class="py-2 text-center">
              <span class="font-headline-lg !text-4xl font-extrabold text-[#1E293B] tracking-tight">
                {{ snapshot.activeLoans.toLocaleString('es-MX') }}
              </span>
            </div>
            <div class="flex items-center justify-between pt-2 border-t border-slate-100 text-[11px] text-[#64748B]">
              <span>Circulación vigente</span>
              <span class="text-[#1E293B] font-semibold">Plazo 3 días</span>
            </div>
          </div>
        </div>

        <!-- KPI 4: Tasa de Devolución -->
        <div class="relative bg-white rounded-xl border border-slate-200 pt-1 shadow-sm hover:shadow-md transition-all overflow-hidden flex flex-col justify-between">
          <div class="absolute top-0 left-0 right-0 h-1 bg-[#15803D]"></div>
          <div class="p-5 flex flex-col gap-2">
            <div class="flex items-center justify-between">
              <span class="text-xs font-semibold text-[#64748B] uppercase tracking-wider">Tasa de Devolución</span>
              <div class="w-8 h-8 rounded-lg bg-emerald-50 text-[#15803D] flex items-center justify-center">
                <span class="material-symbols-outlined text-[20px]">verified</span>
              </div>
            </div>
            <div class="py-2 text-center">
              <span class="font-headline-lg !text-4xl font-extrabold text-[#1E293B] tracking-tight">
                {{ snapshot.returnRate }}
              </span>
            </div>
            <div class="flex items-center justify-between pt-2 border-t border-slate-100 text-[11px]">
              <span class="text-[#64748B]">Cumplimiento</span>
              <span class="font-semibold text-emerald-800 bg-emerald-50 px-2 py-0.5 rounded-md border border-emerald-200">
                {{ snapshot.returnBadge }}
              </span>
            </div>
          </div>
        </div>
      </section>

      <!-- 4 Tarjetas de Gráficas y Estadísticas -->
      <section class="dash-charts-grid" :class="{ 'opacity-70 transition-opacity': isLoading }">
        <!-- Gráfica 1: Distribución de Visitas por Género -->
        <div class="bg-white p-6 rounded-xl border border-slate-200 shadow-sm flex flex-col justify-between">
          <div>
            <div class="flex items-center justify-between mb-4 gap-2">
              <h3 class="font-headline-sm !text-base font-bold text-[#1E293B]">Distribución de Visitas por Género</h3>
              <span class="text-xs font-semibold text-[#1B396A] bg-blue-50 px-2.5 py-1 rounded-md border border-slate-200 shrink-0">
                {{ genderDistribution.total.toLocaleString('es-MX') }} Visitas
              </span>
            </div>

            <div class="flex flex-col sm:flex-row items-center justify-center gap-8 py-4">
              <div class="relative w-44 h-44 flex items-center justify-center shrink-0">
                <svg class="w-full h-full -rotate-90" viewBox="0 0 140 140">
                  <circle class="stroke-[#E2E8F0] dark:stroke-[#243450]" cx="70" cy="70" fill="transparent" r="52" stroke-width="18"></circle>
                  <circle
                    v-if="genderDistribution.men > 0"
                    cx="70"
                    cy="70"
                    fill="transparent"
                    r="52"
                    stroke="#1B396A"
                    :stroke-dasharray="genderDistribution.menDash"
                    stroke-dashoffset="0"
                    stroke-width="18"
                  ></circle>
                  <circle
                    v-if="genderDistribution.women > 0"
                    cx="70"
                    cy="70"
                    fill="transparent"
                    r="52"
                    stroke="#C5A059"
                    :stroke-dasharray="genderDistribution.womenDash"
                    :stroke-dashoffset="genderDistribution.womenOffset"
                    stroke-linecap="round"
                    stroke-width="18"
                  ></circle>
                </svg>
                <div class="absolute flex flex-col items-center justify-center">
                  <span class="font-headline-md !text-2xl font-extrabold text-[#1E293B] leading-none">
                    {{ genderDistribution.total.toLocaleString('es-MX') }}
                  </span>
                  <span class="text-[10px] text-[#64748B] uppercase font-semibold tracking-wider mt-1">
                    Total Sala
                  </span>
                </div>
              </div>

              <div class="flex flex-col gap-3 w-full max-w-[220px]">
                <div class="p-3 rounded-lg bg-slate-50 border border-slate-100 flex items-center justify-between">
                  <div class="flex items-center gap-2.5">
                    <span class="w-3.5 h-3.5 rounded-full bg-[#1B396A] shrink-0 ring-2 ring-blue-200"></span>
                    <div class="flex flex-col">
                      <span class="text-xs font-semibold text-[#1E293B]">Masculino</span>
                      <span class="text-[11px] text-[#64748B]">{{ genderDistribution.men }} asistencias</span>
                    </div>
                  </div>
                  <span class="font-headline-sm text-sm font-bold text-[#1B396A]">{{ genderDistribution.menPct }}%</span>
                </div>
                <div class="p-3 rounded-lg bg-slate-50 border border-slate-100 flex items-center justify-between">
                  <div class="flex items-center gap-2.5">
                    <span class="w-3.5 h-3.5 rounded-full bg-[#C5A059] shrink-0 ring-2 ring-amber-200"></span>
                    <div class="flex flex-col">
                      <span class="text-xs font-semibold text-[#1E293B]">Femenino</span>
                      <span class="text-[11px] text-[#64748B]">{{ genderDistribution.women }} asistencias</span>
                    </div>
                  </div>
                  <span class="font-headline-sm text-sm font-bold text-[#C5A059]">{{ genderDistribution.womenPct }}%</span>
                </div>
              </div>
            </div>
          </div>

          <div class="pt-3 border-t border-slate-100 flex items-center justify-between text-xs text-[#64748B]">
            <span class="flex items-center gap-1.5">
              <span class="material-symbols-outlined text-[16px] text-[#C5A059]">insights</span>
              <span>Asistencia registrada en bitácora</span>
            </span>
            <button
              type="button"
              class="font-semibold text-[#1B396A] hover:underline cursor-pointer"
              @click="router.push('/attendance')"
            >
              Ver detalle
            </button>
          </div>
        </div>

        <!-- Gráfica 2: Préstamos por Carrera -->
        <div class="bg-white p-6 rounded-xl border border-slate-200 shadow-sm flex flex-col justify-between">
          <div>
            <div class="flex items-center justify-between mb-4 gap-2">
              <h3 class="font-headline-sm !text-base font-bold text-[#1E293B]">Préstamos por Carrera</h3>
              <span class="text-xs font-semibold text-slate-600 bg-slate-100 px-2.5 py-1 rounded-md shrink-0">
                {{ selectedPeriod }}
              </span>
            </div>

            <div v-if="careerSegments.length === 0" class="py-12 text-center text-xs text-[#64748B]">
              Sin actividad registrada por carrera en este periodo.
            </div>
            <div v-else class="flex flex-col sm:flex-row items-center justify-center gap-6 py-2">
              <div class="relative w-44 h-44 flex items-center justify-center shrink-0">
                <svg class="w-full h-full -rotate-90" viewBox="0 0 140 140">
                  <circle class="stroke-white dark:stroke-[#131d31]" cx="70" cy="70" fill="transparent" r="52" stroke-width="20"></circle>
                  <circle
                    v-for="seg in careerSegments"
                    :key="seg.name"
                    cx="70"
                    cy="70"
                    fill="transparent"
                    r="52"
                    :stroke="seg.color"
                    :stroke-dasharray="seg.dashArray"
                    :stroke-dashoffset="seg.dashOffset"
                    stroke-width="18"
                  ></circle>
                  <circle class="stroke-[#E2E8F0] dark:stroke-[#243450]" cx="70" cy="70" fill="transparent" r="61.5" stroke-width="1"></circle>
                  <circle class="stroke-[#E2E8F0] dark:stroke-[#243450]" cx="70" cy="70" fill="transparent" r="42.5" stroke-width="1"></circle>
                </svg>
                <div class="absolute flex flex-col items-center justify-center">
                  <span class="font-headline-md !text-2xl font-extrabold text-[#1E293B] leading-none">100%</span>
                  <span class="text-[10px] text-[#64748B] uppercase font-semibold tracking-wider mt-1">
                    Total Carreras
                  </span>
                </div>
              </div>

              <div class="dash-career-legend w-full max-w-[240px] text-xs">
                <div
                  v-for="seg in careerSegments"
                  :key="seg.name"
                  class="flex items-center justify-between px-2 py-1 rounded bg-slate-50"
                >
                  <div class="flex items-center gap-1.5 truncate">
                    <span class="w-2.5 h-2.5 rounded-full shrink-0" :style="{ backgroundColor: seg.color }"></span>
                    <span class="text-[11px] text-[#1E293B] truncate">{{ seg.name }}</span>
                  </div>
                  <span class="font-headline-sm text-[11px] font-bold text-[#1E293B] ml-2">{{ seg.percent }}%</span>
                </div>
              </div>
            </div>
          </div>

          <div class="pt-3 border-t border-slate-100 flex items-center justify-between text-xs text-[#64748B]">
            <span>
              Mayor volumen de préstamo:
              <strong class="text-[#0F2548]">{{ topCareer ? `${topCareer.name} (${topCareer.percent}%)` : 'N/A' }}</strong>
            </span>
            <button
              type="button"
              class="font-semibold text-[#1B396A] hover:underline cursor-pointer"
              @click="router.push('/circulation')"
            >
              Ver desglose
            </button>
          </div>
        </div>

        <!-- Gráfica 3: Visitas Totales Semanales -->
        <div class="bg-white p-6 rounded-xl border border-slate-200 shadow-sm flex flex-col justify-between">
          <div>
            <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-2 mb-4">
              <h3 class="font-headline-sm !text-base font-bold text-[#1E293B]">Visitas Totales Semanales</h3>
              <div class="flex items-center gap-3 text-xs shrink-0">
                <div class="flex items-center gap-1.5">
                  <span class="w-3 h-3 rounded-sm bg-[#1B396A]"></span>
                  <span class="font-medium text-[#1E293B] text-[11px]">Días regulares</span>
                </div>
                <div class="flex items-center gap-1.5">
                  <span class="w-3 h-3 rounded-sm bg-[#C5A059]"></span>
                  <span class="font-medium text-[#1E293B] text-[11px]">Día pico</span>
                </div>
              </div>
            </div>

            <div class="w-full pt-1">
              <svg class="w-full h-48 overflow-visible" viewBox="0 0 500 170">
                <template v-for="tick in weeklyScale.ticks" :key="tick.y">
                  <line
                    :class="tick.value === 0 ? 'stroke-[#CBD5E1] dark:stroke-[#334155]' : 'stroke-[#E2E8F0] dark:stroke-[#243450]'"
                    :stroke-dasharray="tick.value === 0 ? undefined : '3 3'"
                    stroke-width="1"
                    x1="35"
                    x2="485"
                    :y1="tick.y"
                    :y2="tick.y"
                  ></line>
                  <text fill="#94A3B8" font-size="9.5" text-anchor="end" x="28" :y="tick.y + 3">
                    {{ tick.value }}
                  </text>
                </template>

                <template v-for="bar in weeklyBarsGeometry" :key="bar.label">
                  <rect
                    v-if="bar.height > 0"
                    :fill="bar.isPeak ? '#C5A059' : '#1B396A'"
                    :height="bar.height"
                    rx="4"
                    :width="bar.width"
                    :x="bar.x"
                    :y="bar.y"
                  ></rect>
                  <g v-if="bar.isPeak && bar.total > 0" :transform="`translate(${bar.centerX}, ${Math.max(18, bar.y - 17)})`">
                    <rect fill="#C5A059" height="16" rx="4" width="60" x="-30" y="-11"></rect>
                    <text fill="#0F2548" font-size="10" font-weight="800" text-anchor="middle" x="0" y="1">
                      Pico: {{ bar.total }}
                    </text>
                  </g>
                  <text
                    v-else
                    class="fill-[#1B396A] dark:fill-[#cbd5e1]"
                    font-size="11"
                    font-weight="700"
                    text-anchor="middle"
                    :x="bar.centerX"
                    :y="Math.max(18, bar.y - 7)"
                  >
                    {{ bar.total }}
                  </text>
                  <text
                    :class="bar.isPeak ? 'fill-[#1B396A] dark:fill-[#C5A059]' : 'fill-[#64748B] dark:fill-[#94a3b8]'"
                    font-size="11"
                    :font-weight="bar.isPeak ? '700' : '600'"
                    text-anchor="middle"
                    :x="bar.centerX"
                    y="157"
                  >
                    {{ bar.label }}
                  </text>
                </template>
              </svg>
            </div>
          </div>

          <div class="pt-3 border-t border-slate-100 flex items-center justify-between gap-2 text-xs text-[#64748B]">
            <span class="truncate">{{ snapshot.peakText }}</span>
            <span class="text-[#C5A059] font-semibold flex items-center gap-1 bg-amber-50 px-2 py-0.5 rounded-md border border-[#C5A059]/30 shrink-0">
              <span class="material-symbols-outlined text-[15px]">trending_up</span> Pico semanal
            </span>
          </div>
        </div>

        <!-- Gráfica 4: Top 5 libros más solicitados -->
        <div class="bg-white p-6 rounded-xl border border-slate-200 shadow-sm flex flex-col justify-between">
          <div>
            <div class="flex items-center justify-between mb-4">
              <h3 class="font-headline-sm !text-base font-bold text-[#1E293B]">Top 5 libros mas solicitados</h3>
            </div>

            <div v-if="topBooksWithProgress.length === 0" class="py-12 text-center text-xs text-[#64748B]">
              Sin solicitudes de libros registradas en este periodo.
            </div>
            <div v-else class="flex flex-col gap-3.5 pt-1">
              <div v-for="book in topBooksWithProgress" :key="book.rank" class="flex flex-col gap-1">
                <div class="flex items-center justify-between text-xs gap-2">
                  <div class="flex items-center gap-2 min-w-0">
                    <span class="w-5 h-5 rounded-md bg-[#1B396A] text-white font-bold text-[10px] flex items-center justify-center shrink-0">
                      {{ book.rank }}
                    </span>
                    <span class="font-semibold text-[#1E293B] truncate max-w-[220px]">{{ book.title }}</span>
                    <span class="text-[11px] text-[#64748B] hidden sm:inline truncate">• {{ book.author }}</span>
                  </div>
                  <div class="flex items-center gap-2 shrink-0">
                    <span class="text-[10px] font-mono bg-slate-100 text-slate-600 px-1.5 py-0.5 rounded">
                      {{ book.dewey }}
                    </span>
                    <span class="font-bold text-[#1B396A]">
                      {{ book.loans }} <span class="font-normal text-[10px] text-[#64748B]">sol.</span>
                    </span>
                  </div>
                </div>
                <div class="w-full h-2 rounded-full bg-slate-100 overflow-hidden">
                  <div :class="['h-full rounded-full', book.barColor]" :style="{ width: `${book.barWidthPct}%` }"></div>
                </div>
              </div>
            </div>
          </div>

          <div class="pt-3 border-t border-slate-100 flex items-center justify-between text-xs text-[#64748B]">
            <span>Rotación activa en estantería abierta</span>
            <button
              type="button"
              class="font-semibold text-[#1B396A] hover:underline flex items-center gap-0.5 cursor-pointer"
              @click="router.push('/inventory')"
            >
              <span>Ver catálogo completo</span>
              <span class="material-symbols-outlined text-[15px]">arrow_forward</span>
            </button>
          </div>
        </div>
      </section>
    </main>
  </div>
</template>

<style scoped>
/* Isolated grids to avoid global.css .grid collision */
.dash-kpi-grid {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1.25rem;
}

.dash-charts-grid {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1.5rem;
}

.dash-career-legend {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0.375rem;
}

@media (min-width: 640px) {
  .dash-kpi-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
  .dash-career-legend {
    grid-template-columns: repeat(1, minmax(0, 1fr));
  }
}

@media (min-width: 1024px) {
  .dash-charts-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (min-width: 1280px) {
  .dash-kpi-grid {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }
}
</style>
