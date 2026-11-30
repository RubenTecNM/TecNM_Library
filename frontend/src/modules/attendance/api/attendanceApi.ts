import { http } from '../../../shared/api/http'

export interface MajorApiDto {
  id: number
  name: string
}

export interface VisitApiDto {
  id: number
  visitorName: string
  visitorType: string
  gender: string
  majorId: number | null
  major: string
  serviceId: number
  serviceName: string
  entryDate: string
  shift: string
  notes?: string | null
}

export interface CreateVisitPayload {
  visitorName: string
  visitorType: 'Alumno' | 'Docente' | 'Administrativo' | 'Otro'
  gender: 'Masculino' | 'Femenino'
  majorId: number | null
  serviceId: number
  entryDate: string
  shift: 'Matutino' | 'Vespertino'
  notes: string | null
}

export interface UpdateVisitPayload {
  visitorName: string
  visitorType: 'Alumno' | 'Docente' | 'Administrativo' | 'Otro'
  gender: 'Masculino' | 'Femenino'
  majorId: number | null
  serviceId: number
  shift: 'Matutino' | 'Vespertino'
  notes: string | null
}

export async function fetchAttendanceMajors(signal?: AbortSignal): Promise<MajorApiDto[]> {
  const response = await http.get<MajorApiDto[]>('/attendance/majors', { signal })
  return Array.isArray(response.data) ? response.data : []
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

export async function createAttendanceVisit(payload: CreateVisitPayload): Promise<VisitApiDto> {
  const response = await http.post<VisitApiDto>('/attendance/visits', payload)
  return response.data
}

export async function updateAttendanceVisit(
  id: number,
  payload: UpdateVisitPayload,
): Promise<VisitApiDto> {
  const response = await http.put<VisitApiDto>(`/attendance/visits/${id}`, payload)
  return response.data
}

export async function deleteAttendanceVisit(id: number): Promise<void> {
  await http.delete(`/attendance/visits/${id}`)
}
