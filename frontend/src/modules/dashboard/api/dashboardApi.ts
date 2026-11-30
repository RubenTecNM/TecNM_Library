import { http } from '../../../shared/api/http'

export type DashboardPeriodKey = 'Hoy' | 'Semanal' | 'Mensual' | 'Ciclo'

export interface WeeklyBarDayDto {
  label: string
  morning: number
  afternoon: number
  isPeak: boolean
}

export interface CareerUsageDto {
  name: string
  percent: number
  loans: number
  visits: number
  color: string
}

export interface TopBookDto {
  rank: number
  title: string
  author: string
  loans: number
  dewey: string
}

export interface DashboardSummaryDto {
  period: DashboardPeriodKey
  visitsLabel: string
  totalAcervo: number
  visits: number
  activeLoans: number
  returnRate: string
  returnBadge: string
  peakText: string
  menCount: number
  womenCount: number
  weeklyBars: WeeklyBarDayDto[]
  careers: CareerUsageDto[]
  topBooks: TopBookDto[]
}

export async function fetchDashboardSummary(
  period: DashboardPeriodKey,
  signal?: AbortSignal,
): Promise<DashboardSummaryDto> {
  const response = await http.get<DashboardSummaryDto>('/dashboard', {
    params: { period },
    signal,
  })
  return response.data
}
