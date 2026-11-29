import { http } from '../../../shared/api/http'

export interface VisitApiDto {
  id: number
  borrowerId: number
  borrowerName: string
  borrowerType: string
  institutionalId?: string | null
  major: string
  serviceId: number
  serviceName: string
  entryDate: string
  shift: string
  notes?: string | null
}


export interface AttendanceBorrowerApiDto {
  id: number
  name: string
  borrowerType: string
  institutionalId?: string | null
  major: string
  time?: string | null
}

export interface CreateVisitPayload {
  borrowerId: number
  serviceId: number
  entryDate: string
  shift: 'Matutino' | 'Vespertino'
  notes: string | null
}

export async function fetchAttendanceVisits(
  params: { from?: string; to?: string },
  signal?: AbortSignal,
): Promise<VisitApiDto[]> {
  const queryParams: Record<string, string> = {}
  if (params.from) queryParams.from = params.from
  if (params.to) queryParams.to = params.to

  const response = await http.get<VisitApiDto[]>('/attendance/visits', {
    params: queryParams,
    signal,
  })
  return Array.isArray(response.data) ? response.data : []
}

export async function searchAttendanceBorrowers(
  search: string,
  signal?: AbortSignal,
): Promise<AttendanceBorrowerApiDto[]> {
  const response = await http.get<AttendanceBorrowerApiDto[]>('/attendance/borrowers', {
    params: search.trim() ? { search: search.trim() } : {},
    signal,
  })
  return Array.isArray(response.data) ? response.data : []
}

export async function createAttendanceVisit(payload: CreateVisitPayload): Promise<VisitApiDto> {
  const response = await http.post<VisitApiDto>('/attendance/visits', payload)
  return response.data
}

export async function deleteAttendanceVisit(id: number): Promise<void> {
  await http.delete(`/attendance/visits/${id}`)
}
