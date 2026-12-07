import { http } from '../../../shared/api/http'
import type {
  CirculationSummaryApiDto,
  CreateLoanPayload,
  LoanRecord,
} from '../types/circulation'

export interface BorrowerLookupDto {
  matricula: string
  nombre: string
  carrera: string
  semestre: string | null
  tipo: string
  correo: string
  turno: string
  prestamosActivos: number
}

export async function lookupBorrower(query: string): Promise<BorrowerLookupDto> {
  const response = await http.get<BorrowerLookupDto>('/circulation/students', {
    params: { query },
  })
  return response.data
}

export async function getCirculationSummary(): Promise<CirculationSummaryApiDto> {
  const response = await http.get<CirculationSummaryApiDto>('/circulation/loans')
  return response.data
}

export async function searchActiveLoans(search: string): Promise<LoanRecord[]> {
  const response = await http.get<LoanRecord[]>('/circulation/loans', {
    params: { search },
  })
  return Array.isArray(response.data) ? response.data : []
}

export async function createCirculationLoan(payload: CreateLoanPayload): Promise<LoanRecord> {
  const response = await http.post<LoanRecord>('/circulation/loans', payload)
  return response.data
}

export async function returnCirculationLoan(loanId: number): Promise<LoanRecord> {
  const response = await http.put<LoanRecord>(`/circulation/loans/${loanId}/return`)
  return response.data
}

export async function renewCirculationLoan(loanId: number): Promise<LoanRecord> {
  const response = await http.put<LoanRecord>(`/circulation/loans/${loanId}/renew`)
  return response.data
}
