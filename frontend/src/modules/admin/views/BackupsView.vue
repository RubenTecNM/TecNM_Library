<script setup lang="ts">
import axios from 'axios'
import { computed, onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import InstitutionalHeader from '../../../shared/components/InstitutionalHeader.vue'
import {
  createManualBackup,
  deleteBackupFile,
  downloadBackupFile,
  getBackupsOverview,
  restoreBackupFile,
  updateBackupSchedule,
  type BackupRecordDto,
} from '../api/backupsApi'

const backups = ref<BackupRecordDto[]>([])
const lastBackupAtUtc = ref<string | null>(null)
const totalBackupsCount = ref(0)
const totalSizeBytes = ref(0)

const isLoading = ref(false)
const loadError = ref<string | null>(null)

const backupNote = ref('')
const isGenerating = ref(false)
const isSavingSchedule = ref(false)
const isRestoring = ref(false)
const deletingFilename = ref<string | null>(null)

const autoConfig = reactive({
  enabled: true,
  frequency: 'Diario',
  time: '03:00',
})

const restoreModalFilename = ref<string | null>(null)
const toastMessage = ref('')
const toastIsError = ref(false)
const showToastBanner = ref(false)

let toastTimeout: ReturnType<typeof setTimeout> | null = null
let pollInterval: ReturnType<typeof setInterval> | null = null

const lastBackupLabel = computed(() =>
  lastBackupAtUtc.value ? formatDateLabel(lastBackupAtUtc.value) : 'Sin respaldos',
)

const storageUsedLabel = computed(() => formatBytes(totalSizeBytes.value))

const autoBackupKpi = computed(() => (autoConfig.enabled ? autoConfig.frequency : 'Desactivado'))

function extractErrorMessage(error: unknown, fallback: string): string {
  if (axios.isAxiosError(error)) {
    const msg = (error.response?.data as { message?: string } | undefined)?.message
    if (msg) return msg
  }
  return fallback
}

function showToast(message: string, isError = false) {
  toastMessage.value = message
  toastIsError.value = isError
  showToastBanner.value = true
  if (toastTimeout !== null) clearTimeout(toastTimeout)
  toastTimeout = setTimeout(() => {
    showToastBanner.value = false
  }, 3800)
}

function formatBytes(bytes: number): string {
  if (!bytes || bytes <= 0) return '0 B'
  const units = ['B', 'KB', 'MB', 'GB', 'TB']
  let value = bytes
  let idx = 0
  while (value >= 1024 && idx < units.length - 1) {
    value /= 1024
    idx += 1
  }
  return `${value >= 10 || idx === 0 ? value.toFixed(0) : value.toFixed(1)} ${units[idx]}`
}

function to24HourTime(value: string): string {
  const trimmed = value.trim()
  const match24 = /^(\d{1,2}):(\d{2})$/.exec(trimmed)
  if (match24) {
    return `${match24[1].padStart(2, '0')}:${match24[2]}`
  }
  const match12 = /^(\d{1,2}):(\d{2})\s*(AM|PM)$/i.exec(trimmed)
  if (match12) {
    let hour = Number.parseInt(match12[1], 10)
    const minute = match12[2]
    const period = match12[3].toUpperCase()
    if (period === 'PM' && hour < 12) hour += 12
    if (period === 'AM' && hour === 12) hour = 0
    return `${String(hour).padStart(2, '0')}:${minute}`
  }
  return '03:00'
}

function formatDateLabel(isoUtc: string): string {
  const date = new Date(isoUtc)
  if (Number.isNaN(date.getTime())) return isoUtc
  return date.toLocaleString('es-MX', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    hour12: true,
  })
}

async function fetchOverview(silent = false) {
  if (!silent) {
    isLoading.value = true
    loadError.value = null
  }
  try {
    const data = await getBackupsOverview()
    backups.value = data.backups
    lastBackupAtUtc.value = data.lastBackupAtUtc
    totalBackupsCount.value = data.totalBackups
    totalSizeBytes.value = data.totalSizeBytes
    if (!silent) {
      autoConfig.enabled = data.schedule.enabled
      autoConfig.frequency = data.schedule.frequency
      autoConfig.time = to24HourTime(data.schedule.time)
    }
  } catch (error) {
    if (!silent) {
      loadError.value = extractErrorMessage(
        error,
        'No se pudo consultar el historial de copias de seguridad.',
      )
    }
  } finally {
    if (!silent) {
      isLoading.value = false
    }
  }
}

async function triggerManualBackup() {
  if (isGenerating.value) return
  isGenerating.value = true
  try {
    await createManualBackup(backupNote.value)
    backupNote.value = ''
    await fetchOverview()
    showToast('Copia de seguridad manual generada y almacenada exitosamente.')
  } catch (error) {
    showToast(extractErrorMessage(error, 'Error al generar la copia de seguridad.'), true)
  } finally {
    isGenerating.value = false
  }
}

async function saveAutoConfig() {
  if (isSavingSchedule.value) return
  isSavingSchedule.value = true
  try {
    const saved = await updateBackupSchedule({
      enabled: autoConfig.enabled,
      frequency: autoConfig.frequency,
      time: autoConfig.time,
    })
    autoConfig.enabled = saved.enabled
    autoConfig.frequency = saved.frequency
    autoConfig.time = to24HourTime(saved.time)
    showToast('Configuración de respaldo automático guardada correctamente.')
  } catch (error) {
    showToast(extractErrorMessage(error, 'No se pudo guardar la configuración.'), true)
  } finally {
    isSavingSchedule.value = false
  }
}

async function downloadBackup(filename: string) {
  try {
    const blob = await downloadBackupFile(filename)
    const url = URL.createObjectURL(blob)
    const link = document.createElement('a')
    link.href = url
    link.download = filename
    document.body.appendChild(link)
    link.click()
    link.remove()
    URL.revokeObjectURL(url)
    showToast(`Descargando ${filename}...`)
  } catch (error) {
    showToast(extractErrorMessage(error, `No se pudo descargar ${filename}.`), true)
  }
}

function openRestoreModal(filename: string) {
  restoreModalFilename.value = filename
}

function closeRestoreModal() {
  if (isRestoring.value) return
  restoreModalFilename.value = null
}

async function confirmRestore() {
  if (!restoreModalFilename.value || isRestoring.value) return
  const filename = restoreModalFilename.value
  isRestoring.value = true
  try {
    await restoreBackupFile(filename)
    restoreModalFilename.value = null
    showToast(`Base de datos restaurada correctamente desde ${filename}.`)
  } catch (error) {
    showToast(extractErrorMessage(error, `Error al restaurar desde ${filename}.`), true)
  } finally {
    isRestoring.value = false
  }
}

async function deleteBackup(item: BackupRecordDto) {
  if (deletingFilename.value) return
  deletingFilename.value = item.filename
  try {
    await deleteBackupFile(item.filename)
    await fetchOverview()
    showToast('Respaldo eliminado del historial.')
  } catch (error) {
    showToast(extractErrorMessage(error, 'No se pudo eliminar el respaldo.'), true)
  } finally {
    deletingFilename.value = null
  }
}

function handleEscape(event: KeyboardEvent) {
  if (event.key === 'Escape' && restoreModalFilename.value) {
    closeRestoreModal()
  }
}

onMounted(() => {
  window.addEventListener('keydown', handleEscape)
  void fetchOverview()
  pollInterval = setInterval(() => {
    if (!document.hidden && !isGenerating.value && !isRestoring.value) {
      void fetchOverview(true)
    }
  }, 15_000)
})

onBeforeUnmount(() => {
  window.removeEventListener('keydown', handleEscape)
  if (toastTimeout !== null) clearTimeout(toastTimeout)
  if (pollInterval !== null) clearInterval(pollInterval)
})
</script>

<template>
  <div class="backups-view flex flex-col flex-1 min-h-screen bg-background">
    <InstitutionalHeader />

    <main class="w-full flex-1 bg-background px-4 sm:px-8 py-6">
      <div class="flex flex-col w-full gap-6">
        <!-- Título de sección -->
        <section class="flex flex-col gap-1">
          <h2 class="font-headline-lg text-headline-lg text-on-surface">
            Copias de Seguridad y Respaldo del Sistema
          </h2>
        </section>

        <!-- Error de carga -->
        <div
          v-if="loadError"
          class="flex items-center justify-between gap-4 px-4 py-3 rounded-xl bg-error-container/40 border border-error/30 text-error"
        >
          <span class="font-body-md text-body-md">{{ loadError }}</span>
          <button
            type="button"
            class="px-3 py-1.5 rounded-lg bg-error text-on-error font-label-md text-label-md cursor-pointer"
            @click="fetchOverview()"
          >
            Reintentar
          </button>
        </div>

        <!-- 4 KPI Cards centradas -->
        <section class="backups-kpi-grid">
          <div class="ambient-card bg-surface-container-lowest border border-outline-variant/60 rounded-2xl p-5 flex flex-col items-center text-center gap-2 transition-all duration-200">
            <div class="w-10 h-10 rounded-xl bg-primary-fixed flex items-center justify-center text-primary mb-1">
              <span class="material-symbols-outlined">schedule</span>
            </div>
            <span class="font-label-md text-label-md text-on-surface-variant">Último Respaldo</span>
            <span class="font-headline-md text-headline-md text-on-surface font-bold">{{ lastBackupLabel }}</span>
          </div>

          <div class="ambient-card bg-surface-container-lowest border border-outline-variant/60 rounded-2xl p-5 flex flex-col items-center text-center gap-2 transition-all duration-200">
            <div class="w-10 h-10 rounded-xl bg-primary-fixed flex items-center justify-center text-primary mb-1">
              <span class="material-symbols-outlined">folder_zip</span>
            </div>
            <span class="font-label-md text-label-md text-on-surface-variant">Total de Copias</span>
            <span class="font-headline-md text-headline-md text-on-surface font-bold">{{ totalBackupsCount }}</span>
          </div>

          <div class="ambient-card bg-surface-container-lowest border border-outline-variant/60 rounded-2xl p-5 flex flex-col items-center text-center gap-2 transition-all duration-200">
            <div class="w-10 h-10 rounded-xl bg-primary-fixed flex items-center justify-center text-primary mb-1">
              <span class="material-symbols-outlined">hard_drive</span>
            </div>
            <span class="font-label-md text-label-md text-on-surface-variant">Espacio Utilizado</span>
            <span class="font-headline-md text-headline-md text-on-surface font-bold">{{ storageUsedLabel }}</span>
          </div>

          <div class="ambient-card bg-surface-container-lowest border border-outline-variant/60 rounded-2xl p-5 flex flex-col items-center text-center gap-2 transition-all duration-200">
            <div class="w-10 h-10 rounded-xl bg-primary-fixed flex items-center justify-center text-primary mb-1">
              <span class="material-symbols-outlined">autorenew</span>
            </div>
            <span class="font-label-md text-label-md text-on-surface-variant">Respaldo Automático</span>
            <span class="font-headline-md text-headline-md text-on-surface font-bold">{{ autoBackupKpi }}</span>
          </div>
        </section>

        <!-- Dos paneles principales -->
        <section class="backups-panels-grid">
          <!-- Panel Izquierdo: Generar Respaldo Manual -->
          <div class="ambient-card bg-surface-container-lowest border border-outline-variant/60 rounded-2xl p-6 flex flex-col justify-between gap-5">
            <div class="flex flex-col gap-4">
              <div class="flex items-center gap-3">
                <div class="w-9 h-9 rounded-lg bg-primary-fixed flex items-center justify-center text-primary shrink-0">
                  <span class="material-symbols-outlined text-[20px]">cloud_upload</span>
                </div>
                <div>
                  <h3 class="font-headline-sm text-headline-sm text-on-surface">Generar Respaldo Manual</h3>
                  <p class="font-body-sm text-body-sm text-on-surface-variant">
                    Genere una copia comprimida completa de la base de datos.
                  </p>
                </div>
              </div>

              <div class="flex flex-col gap-1.5">
                <label class="font-label-md text-label-md text-on-surface-variant" for="backup-note">
                  Nota o etiqueta del respaldo (opcional)
                </label>
                <input
                  id="backup-note"
                  v-model="backupNote"
                  type="text"
                  :disabled="isGenerating"
                  placeholder="Ej. Cierre de semestre Enero-Junio 2026"
                  class="w-full h-10 px-3 rounded-lg border border-outline-variant bg-surface-container-lowest text-on-surface placeholder:text-outline font-body-md text-body-md focus:border-primary focus:outline-none focus:ring-1 focus:ring-primary"
                >
              </div>

              <div v-if="isGenerating" class="flex flex-col gap-1.5">
                <div class="flex justify-between font-label-sm text-label-sm text-primary">
                  <span>Exportando y comprimiendo PostgreSQL (.sql.gz)...</span>
                </div>
                <div class="w-full h-2 rounded-full bg-surface-container overflow-hidden">
                  <div class="h-full w-full bg-primary animate-pulse" />
                </div>
              </div>
            </div>

            <button
              type="button"
              :disabled="isGenerating"
              :class="[
                'w-full h-11 px-5 rounded-lg bg-primary hover:bg-primary-container text-on-primary font-label-lg text-label-lg flex items-center justify-center gap-2 border-b-2 border-secondary-container transition-all duration-200 active:scale-[0.99]',
                isGenerating ? 'opacity-70 cursor-not-allowed' : 'cursor-pointer',
              ]"
              @click="triggerManualBackup"
            >
              <span class="material-symbols-outlined text-[20px] text-secondary-container">backup</span>
              <span>{{ isGenerating ? 'Generando Respaldo...' : 'Generar Copia de Seguridad Ahora' }}</span>
            </button>
          </div>

          <!-- Panel Derecho: Configuración de Respaldo Automático -->
          <div class="ambient-card bg-surface-container-lowest border border-outline-variant/60 rounded-2xl p-6 flex flex-col justify-between gap-5">
            <div class="flex flex-col gap-4">
              <div class="flex items-center justify-between gap-3">
                <div class="flex items-center gap-3">
                  <div class="w-9 h-9 rounded-lg bg-primary-fixed flex items-center justify-center text-primary shrink-0">
                    <span class="material-symbols-outlined text-[20px]">settings_backup_restore</span>
                  </div>
                  <div>
                    <h3 class="font-headline-sm text-headline-sm text-on-surface">
                      Configuración de Respaldo Automático
                    </h3>
                    <p class="font-body-sm text-body-sm text-on-surface-variant">
                      Programación periódica sin intervención manual.
                    </p>
                  </div>
                </div>

                <label class="relative inline-flex items-center cursor-pointer shrink-0">
                  <input v-model="autoConfig.enabled" type="checkbox" class="sr-only peer">
                  <div class="w-11 h-6 bg-outline-variant peer-focus:outline-none rounded-full peer peer-checked:after:translate-x-full after:content-[''] after:absolute after:top-[2px] after:left-[2px] after:bg-on-primary after:rounded-full after:h-5 after:w-5 after:transition-all peer-checked:bg-primary" />
                </label>
              </div>

              <div class="backups-selects-grid pt-1">
                <div class="flex flex-col gap-1.5">
                  <label class="font-label-md text-label-md text-on-surface-variant" for="freq-select">
                    Frecuencia
                  </label>
                  <select
                    id="freq-select"
                    v-model="autoConfig.frequency"
                    class="w-full h-10 px-3 rounded-lg border border-outline-variant bg-surface-container-lowest text-on-surface font-body-md text-body-md focus:border-primary focus:outline-none focus:ring-1 focus:ring-primary"
                  >
                    <option value="Diario">Diario</option>
                    <option value="Semanal">Semanal</option>
                    <option value="Mensual">Mensual</option>
                  </select>
                </div>

                <div class="flex flex-col gap-1.5">
                  <label class="font-label-md text-label-md text-on-surface-variant" for="time-select">
                    Hora de ejecución
                  </label>
                  <input
                    id="time-select"
                    v-model="autoConfig.time"
                    type="time"
                    required
                    class="w-full h-10 px-3 rounded-lg border border-outline-variant bg-surface-container-lowest text-on-surface font-body-md text-body-md focus:border-primary focus:outline-none focus:ring-1 focus:ring-primary"
                  >
                </div>
              </div>
            </div>

            <button
              type="button"
              :disabled="isSavingSchedule"
              :class="[
                'w-full h-11 px-5 rounded-lg border border-primary text-primary hover:bg-primary/5 font-label-lg text-label-lg flex items-center justify-center gap-2 transition-all duration-200 active:scale-[0.99]',
                isSavingSchedule ? 'opacity-70 cursor-not-allowed' : 'cursor-pointer',
              ]"
              @click="saveAutoConfig"
            >
              <span class="material-symbols-outlined text-[20px]">save</span>
              <span>{{ isSavingSchedule ? 'Guardando...' : 'Guardar Configuración' }}</span>
            </button>
          </div>
        </section>

        <!-- Tabla: Historial de Copias de Seguridad -->
        <section class="ambient-card bg-surface-container-lowest border border-outline-variant/60 rounded-2xl overflow-hidden">
          <div class="p-6 flex flex-col sm:flex-row sm:items-center justify-between gap-4 border-b border-outline-variant/40">
            <div>
              <h3 class="font-headline-sm text-headline-sm text-on-surface">Historial de Copias de Seguridad</h3>
              <p class="font-body-sm text-body-sm text-on-surface-variant">
                Registro cronológico de respaldos almacenados en el sistema.
              </p>
            </div>
          </div>

          <div class="overflow-x-auto">
            <table class="w-full text-left border-collapse">
              <thead>
                <tr class="bg-surface-container-low border-b border-outline-variant/40">
                  <th class="px-6 py-3.5 font-label-sm text-label-sm text-on-surface-variant tracking-wider">
                    ARCHIVO DE RESPALDO
                  </th>
                  <th class="px-6 py-3.5 font-label-sm text-label-sm text-on-surface-variant tracking-wider">
                    FECHA Y HORA
                  </th>
                  <th class="px-6 py-3.5 font-label-sm text-label-sm text-on-surface-variant tracking-wider">
                    TIPO
                  </th>
                  <th class="px-6 py-3.5 font-label-sm text-label-sm text-on-surface-variant tracking-wider">
                    TAMAÑO
                  </th>
                  <th class="px-6 py-3.5 font-label-sm text-label-sm text-on-surface-variant tracking-wider">
                    ESTADO
                  </th>
                  <th class="px-6 py-3.5 font-label-sm text-label-sm text-on-surface-variant tracking-wider text-right">
                    ACCIONES
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-outline-variant/30">
                <tr v-if="isLoading && backups.length === 0">
                  <td colspan="6" class="px-6 py-8 text-center font-body-md text-body-md text-on-surface-variant">
                    Cargando copias de seguridad...
                  </td>
                </tr>
                <tr
                  v-for="item in backups"
                  :key="item.filename"
                  class="hover:bg-surface-container-low/60 transition-colors"
                >
                  <td class="px-6 py-4">
                    <div class="font-citation-code text-citation-code text-on-surface font-medium">
                      {{ item.filename }}
                    </div>
                    <div v-if="item.note" class="font-body-sm text-body-sm text-on-surface-variant mt-0.5">
                      {{ item.note }}
                    </div>
                  </td>
                  <td class="px-6 py-4 font-body-sm text-body-sm text-on-surface-variant">
                    {{ formatDateLabel(item.createdAtUtc) }}
                  </td>
                  <td class="px-6 py-4">
                    <span
                      :class="[
                        'px-2.5 py-1 rounded-full font-label-sm text-label-sm',
                        item.type === 'Automático'
                          ? 'bg-primary-fixed text-primary'
                          : 'bg-secondary-fixed/70 text-on-secondary-fixed-variant',
                      ]"
                    >
                      {{ item.type }}
                    </span>
                  </td>
                  <td class="px-6 py-4 font-body-sm text-body-sm text-on-surface">
                    {{ formatBytes(item.sizeBytes) }}
                  </td>
                  <td class="px-6 py-4">
                    <span class="px-2.5 py-1 rounded-full font-label-sm text-label-sm bg-tertiary-fixed/60 text-on-tertiary-fixed-variant">
                      {{ item.status }}
                    </span>
                  </td>
                  <td class="px-6 py-4 text-right">
                    <div class="inline-flex items-center gap-1.5">
                      <button
                        type="button"
                        class="p-1.5 rounded-lg text-primary hover:bg-primary-fixed/50 transition-colors cursor-pointer"
                        title="Descargar"
                        @click="downloadBackup(item.filename)"
                      >
                        <span class="material-symbols-outlined text-[18px]">download</span>
                      </button>
                      <button
                        type="button"
                        class="p-1.5 rounded-lg text-secondary hover:bg-secondary-fixed/50 transition-colors cursor-pointer"
                        title="Restaurar"
                        @click="openRestoreModal(item.filename)"
                      >
                        <span class="material-symbols-outlined text-[18px]">restore</span>
                      </button>
                      <button
                        type="button"
                        :disabled="deletingFilename === item.filename"
                        class="p-1.5 rounded-lg text-error hover:bg-error-container/50 transition-colors cursor-pointer disabled:opacity-50"
                        title="Eliminar"
                        @click="deleteBackup(item)"
                      >
                        <span class="material-symbols-outlined text-[18px]">delete</span>
                      </button>
                    </div>
                  </td>
                </tr>
                <tr v-if="!isLoading && backups.length === 0">
                  <td colspan="6" class="px-6 py-8 text-center font-body-md text-body-md text-on-surface-variant">
                    Aún no hay copias de seguridad registradas. Genera tu primer respaldo arriba.
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </section>
      </div>
    </main>

    <!-- Modal de Confirmación de Restauración -->
    <div
      v-if="restoreModalFilename"
      class="fixed inset-0 z-50 flex items-center justify-center p-4 bg-primary/50 backdrop-blur-xs"
      @click.self="closeRestoreModal"
    >
      <div class="w-full max-w-md rounded-2xl bg-surface-container-lowest border border-outline-variant/60 shadow-2xl overflow-hidden">
        <div class="bg-primary px-6 py-4 flex items-center justify-between">
          <div class="flex items-center gap-2.5 text-on-primary">
            <span class="material-symbols-outlined text-secondary-container">warning</span>
            <h4 class="font-headline-sm text-headline-sm">Confirmar Restauración</h4>
          </div>
          <button
            type="button"
            :disabled="isRestoring"
            class="text-on-primary-container hover:text-on-primary transition-colors cursor-pointer"
            @click="closeRestoreModal"
          >
            <span class="material-symbols-outlined">close</span>
          </button>
        </div>

        <div class="p-6 flex flex-col gap-4">
          <p class="font-body-md text-body-md text-on-surface">
            Está a punto de restaurar la base de datos del sistema utilizando el siguiente archivo:
          </p>
          <div class="px-3.5 py-2.5 rounded-xl bg-surface-container-low border border-outline-variant/50 font-citation-code text-citation-code text-primary font-semibold break-all">
            {{ restoreModalFilename }}
          </div>
          <p class="font-body-sm text-body-sm text-error bg-error-container/30 p-3 rounded-xl border border-error/20">
            Advertencia: Esta acción sobrescribirá los registros actuales posteriores a la fecha del respaldo seleccionado.
          </p>
          <div class="flex items-center justify-end gap-3 pt-2">
            <button
              type="button"
              :disabled="isRestoring"
              class="px-4 h-10 rounded-lg border border-outline-variant text-on-surface hover:bg-surface-container-low font-label-lg text-label-lg transition-colors cursor-pointer"
              @click="closeRestoreModal"
            >
              Cancelar
            </button>
            <button
              type="button"
              :disabled="isRestoring"
              class="px-4 h-10 rounded-lg bg-primary hover:bg-primary-container text-on-primary border-b-2 border-secondary-container font-label-lg text-label-lg transition-colors cursor-pointer disabled:opacity-70"
              @click="confirmRestore"
            >
              {{ isRestoring ? 'Restaurando...' : 'Confirmar Restauración' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Notificación Toast -->
    <div
      v-if="showToastBanner"
      :class="[
        'fixed bottom-6 right-6 z-50 flex items-center gap-3 px-4 py-3 rounded-xl shadow-lg border-l-4',
        toastIsError
          ? 'bg-error text-on-error border-error-container'
          : 'bg-primary text-on-primary border-secondary-container',
      ]"
    >
      <span
        :class="[
          'material-symbols-outlined',
          toastIsError ? 'text-on-error' : 'text-secondary-container',
        ]"
      >
        {{ toastIsError ? 'error' : 'check_circle' }}
      </span>
      <span class="font-label-lg text-label-lg">{{ toastMessage }}</span>
    </div>
  </div>
</template>

<style scoped>
.ambient-card {
  box-shadow: 0px 1px 3px rgba(27, 57, 106, 0.04), 0px 4px 12px rgba(27, 57, 106, 0.03);
}
.ambient-card:hover {
  box-shadow: 0px 4px 12px rgba(27, 57, 106, 0.08), 0px 12px 28px rgba(27, 57, 106, 0.06);
}

.backups-kpi-grid,
.backups-panels-grid,
.backups-selects-grid {
  display: grid;
  grid-template-columns: repeat(1, minmax(0, 1fr));
  gap: 1.25rem;
}

.backups-selects-grid {
  gap: 1rem;
}

@media (min-width: 640px) {
  .backups-kpi-grid,
  .backups-selects-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (min-width: 1024px) {
  .backups-panels-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 1.5rem;
  }
}

@media (min-width: 1280px) {
  .backups-kpi-grid {
    grid-template-columns: repeat(4, minmax(0, 1fr));
    gap: 1.5rem;
  }
}
</style>
