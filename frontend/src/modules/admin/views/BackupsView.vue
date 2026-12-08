<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import InstitutionalHeader from '../../../shared/components/InstitutionalHeader.vue'

type BackupType = 'Automático' | 'Manual'

interface BackupRecord {
  id: number
  filename: string
  dateLabel: string
  type: BackupType
  sizeLabel: string
  status: 'Completado'
}

const backups = ref<BackupRecord[]>([
  {
    id: 1,
    filename: 'backup_tecnm_2025_05_14.sql.gz',
    dateLabel: '14 May 2025, 03:00 AM',
    type: 'Automático',
    sizeLabel: '214 MB',
    status: 'Completado',
  },
  {
    id: 2,
    filename: 'backup_tecnm_2025_05_13_cierre.sql.gz',
    dateLabel: '13 May 2025, 05:42 PM',
    type: 'Manual',
    sizeLabel: '212 MB',
    status: 'Completado',
  },
  {
    id: 3,
    filename: 'backup_tecnm_2025_05_13.sql.gz',
    dateLabel: '13 May 2025, 03:00 AM',
    type: 'Automático',
    sizeLabel: '211 MB',
    status: 'Completado',
  },
])

const lastBackupLabel = ref('Hoy, 03:00 AM')
const totalBackupsCount = ref(24)
const storageUsedLabel = ref('4.8 GB')

const backupNote = ref('')
const isGenerating = ref(false)
const progressPercent = ref(0)

const autoConfig = reactive({
  enabled: true,
  frequency: 'Diario',
  time: '03:00 AM',
})

const autoBackupKpi = computed(() => (autoConfig.enabled ? autoConfig.frequency : 'Desactivado'))

const restoreModalFilename = ref<string | null>(null)
const toastMessage = ref('')
const showToastBanner = ref(false)

let progressInterval: ReturnType<typeof setInterval> | null = null
let finishTimeout: ReturnType<typeof setTimeout> | null = null
let toastTimeout: ReturnType<typeof setTimeout> | null = null

function showToast(message: string) {
  toastMessage.value = message
  showToastBanner.value = true
  if (toastTimeout !== null) clearTimeout(toastTimeout)
  toastTimeout = setTimeout(() => {
    showToastBanner.value = false
  }, 3500)
}

function formatNowForFilename(note: string): string {
  const now = new Date()
  const yyyy = now.getFullYear()
  const mm = String(now.getMonth() + 1).padStart(2, '0')
  const dd = String(now.getDate()).padStart(2, '0')
  const slug = note
    .trim()
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_|_$/g, '')
    .slice(0, 24)
  return slug ? `backup_tecnm_${yyyy}_${mm}_${dd}_${slug}.sql.gz` : `backup_tecnm_${yyyy}_${mm}_${dd}_manual.sql.gz`
}

function formatNowLabel(): string {
  const now = new Date()
  const time = now.toLocaleTimeString('es-MX', { hour: '2-digit', minute: '2-digit', hour12: true })
  return `Hoy, ${time}`
}

function triggerManualBackup() {
  if (isGenerating.value) return
  isGenerating.value = true
  progressPercent.value = 0

  progressInterval = setInterval(() => {
    progressPercent.value = Math.min(100, progressPercent.value + 25)
    if (progressPercent.value >= 100) {
      if (progressInterval !== null) {
        clearInterval(progressInterval)
        progressInterval = null
      }
      finishTimeout = setTimeout(() => {
        const filename = formatNowForFilename(backupNote.value)
        const nowLabel = formatNowLabel()
        backups.value.unshift({
          id: Date.now(),
          filename,
          dateLabel: nowLabel,
          type: 'Manual',
          sizeLabel: '215 MB',
          status: 'Completado',
        })
        totalBackupsCount.value += 1
        lastBackupLabel.value = nowLabel
        backupNote.value = ''
        isGenerating.value = false
        progressPercent.value = 0
        showToast('Copia de seguridad manual generada y almacenada exitosamente.')
      }, 350)
    }
  }, 250)
}

function saveAutoConfig() {
  showToast('Configuración de respaldo automático guardada correctamente.')
}

function downloadBackup(filename: string) {
  showToast(`Descargando ${filename}...`)
}

function openRestoreModal(filename: string) {
  restoreModalFilename.value = filename
}

function closeRestoreModal() {
  restoreModalFilename.value = null
}

function confirmRestore() {
  if (!restoreModalFilename.value) return
  const filename = restoreModalFilename.value
  closeRestoreModal()
  showToast(`Restauración iniciada desde ${filename}`)
}

function deleteBackup(item: BackupRecord) {
  backups.value = backups.value.filter((b) => b.id !== item.id)
  totalBackupsCount.value = Math.max(0, totalBackupsCount.value - 1)
  showToast('Respaldo eliminado del historial.')
}

function handleEscape(event: KeyboardEvent) {
  if (event.key === 'Escape' && restoreModalFilename.value) {
    closeRestoreModal()
  }
}

onMounted(() => {
  window.addEventListener('keydown', handleEscape)
})

onBeforeUnmount(() => {
  window.removeEventListener('keydown', handleEscape)
  if (progressInterval !== null) clearInterval(progressInterval)
  if (finishTimeout !== null) clearTimeout(finishTimeout)
  if (toastTimeout !== null) clearTimeout(toastTimeout)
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
                  placeholder="Ej. Cierre de semestre Enero-Junio 2025"
                  class="w-full h-10 px-3 rounded-lg border border-outline-variant bg-surface-container-lowest text-on-surface placeholder:text-outline font-body-md text-body-md focus:border-primary focus:outline-none focus:ring-1 focus:ring-primary"
                >
              </div>

              <div v-if="isGenerating" class="flex flex-col gap-1.5">
                <div class="flex justify-between font-label-sm text-label-sm text-primary">
                  <span>Generando paquete cifrado (.sql.gz)...</span>
                  <span>{{ progressPercent }}%</span>
                </div>
                <div class="w-full h-2 rounded-full bg-surface-container overflow-hidden">
                  <div
                    class="h-full bg-primary transition-all duration-300"
                    :style="{ width: `${progressPercent}%` }"
                  />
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
              <span>Generar Copia de Seguridad Ahora</span>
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
                  <select
                    id="time-select"
                    v-model="autoConfig.time"
                    class="w-full h-10 px-3 rounded-lg border border-outline-variant bg-surface-container-lowest text-on-surface font-body-md text-body-md focus:border-primary focus:outline-none focus:ring-1 focus:ring-primary"
                  >
                    <option value="03:00 AM">03:00 AM</option>
                    <option value="01:00 AM">01:00 AM</option>
                    <option value="11:30 PM">11:30 PM</option>
                  </select>
                </div>
              </div>
            </div>

            <button
              type="button"
              class="w-full h-11 px-5 rounded-lg border border-primary text-primary hover:bg-primary/5 font-label-lg text-label-lg flex items-center justify-center gap-2 transition-all duration-200 active:scale-[0.99] cursor-pointer"
              @click="saveAutoConfig"
            >
              <span class="material-symbols-outlined text-[20px]">save</span>
              <span>Guardar Configuración</span>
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
                <tr
                  v-for="item in backups"
                  :key="item.id"
                  class="hover:bg-surface-container-low/60 transition-colors"
                >
                  <td class="px-6 py-4 font-citation-code text-citation-code text-on-surface font-medium">
                    {{ item.filename }}
                  </td>
                  <td class="px-6 py-4 font-body-sm text-body-sm text-on-surface-variant">
                    {{ item.dateLabel }}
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
                    {{ item.sizeLabel }}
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
                        class="p-1.5 rounded-lg text-error hover:bg-error-container/50 transition-colors cursor-pointer"
                        title="Eliminar"
                        @click="deleteBackup(item)"
                      >
                        <span class="material-symbols-outlined text-[18px]">delete</span>
                      </button>
                    </div>
                  </td>
                </tr>
                <tr v-if="backups.length === 0">
                  <td colspan="6" class="px-6 py-8 text-center font-body-md text-body-md text-on-surface-variant">
                    No hay copias de seguridad registradas en el historial.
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
              class="px-4 h-10 rounded-lg border border-outline-variant text-on-surface hover:bg-surface-container-low font-label-lg text-label-lg transition-colors cursor-pointer"
              @click="closeRestoreModal"
            >
              Cancelar
            </button>
            <button
              type="button"
              class="px-4 h-10 rounded-lg bg-primary hover:bg-primary-container text-on-primary border-b-2 border-secondary-container font-label-lg text-label-lg transition-colors cursor-pointer"
              @click="confirmRestore"
            >
              Confirmar Restauración
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Notificación Toast -->
    <div
      v-if="showToastBanner"
      class="fixed bottom-6 right-6 z-50 flex items-center gap-3 px-4 py-3 rounded-xl bg-primary text-on-primary shadow-lg border-l-4 border-secondary-container"
    >
      <span class="material-symbols-outlined text-secondary-container">check_circle</span>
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
