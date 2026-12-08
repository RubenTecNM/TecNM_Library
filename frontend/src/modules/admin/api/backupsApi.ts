import { http } from '../../../shared/api/http'

export interface BackupRecordDto {
  filename: string
  createdAtUtc: string
  type: 'Automático' | 'Manual' | string
  sizeBytes: number
  status: string
  note?: string | null
}

export interface BackupScheduleDto {
  enabled: boolean
  frequency: string
  time: string
}

export interface BackupOverviewDto {
  lastBackupAtUtc: string | null
  totalBackups: number
  totalSizeBytes: number
  schedule: BackupScheduleDto
  backups: BackupRecordDto[]
}

export async function getBackupsOverview(): Promise<BackupOverviewDto> {
  const { data } = await http.get<BackupOverviewDto>('/backups')
  return data
}

export async function createManualBackup(note?: string): Promise<BackupRecordDto> {
  const { data } = await http.post<BackupRecordDto>('/backups', {
    note: note?.trim() || null,
  })
  return data
}

export async function updateBackupSchedule(
  payload: BackupScheduleDto,
): Promise<BackupScheduleDto> {
  const { data } = await http.put<BackupScheduleDto>('/backups/schedule', payload)
  return data
}

export async function deleteBackupFile(filename: string): Promise<void> {
  await http.delete(`/backups/${encodeURIComponent(filename)}`)
}

export async function restoreBackupFile(filename: string): Promise<void> {
  await http.post(`/backups/${encodeURIComponent(filename)}/restore`)
}

export async function downloadBackupFile(filename: string): Promise<Blob> {
  const { data } = await http.get<Blob>(`/backups/${encodeURIComponent(filename)}/download`, {
    responseType: 'blob',
  })
  return data
}
