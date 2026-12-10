<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { RouterLink, RouterView, useRoute } from 'vue-router'
import ThemeToggleButton from '../../shared/components/ThemeToggleButton.vue'
import { useAuth } from '../../shared/composables/useAuth'
import { useTheme } from '../../shared/composables/useTheme'
import tecnmIsologo from '../../shared/assets/tecnm-isologo.svg'
import { startLibraryRealtime } from '../../shared/realtime/libraryRealtime'

interface NavItem {
  label: string
  icon: string
  to?: string
  routeName?: string
}

const route = useRoute()
const mobileMenuOpen = ref(false)
useTheme()
const { userName, roleSubtitle, canAccessRoute, logout } = useAuth()

const navItems: NavItem[] = [
  {
    label: 'Inventario',
    icon: 'shelves',
    to: '/inventory',
    routeName: 'inventory',
  },
  {
    label: 'Préstamos',
    icon: 'sync_alt',
    to: '/circulation',
    routeName: 'circulation',
  },
  {
    label: 'Devolución',
    icon: 'assignment_return',
    to: '/returns',
    routeName: 'returns',
  },
  {
    label: 'Asistencia',
    icon: 'person_check',
    to: '/attendance',
    routeName: 'attendance',
  },
  {
    label: 'Panel',
    icon: 'grid_view',
    to: '/dashboard',
    routeName: 'dashboard',
  },
  {
    label: 'Panel de control',
    icon: 'admin_panel_settings',
    to: '/admin',
    routeName: 'admin',
  },
  {
    label: 'Copias de Seguridad',
    icon: 'backup',
    to: '/admin/backups',
    routeName: 'admin-backups',
  },
]

const visibleNavItems = computed(() =>
  navItems.filter((item) => !item.routeName || canAccessRoute(item.routeName)),
)

async function handleLogout() {
  await logout()
  window.location.assign('/auth/remote-login')
}

function isActive(item: NavItem): boolean {
  if (!item.routeName) return false
  return route.name === item.routeName
}

function closeMobileMenu() {
  mobileMenuOpen.value = false
}

function handleEscape(event: KeyboardEvent) {
  if (event.key === 'Escape' && mobileMenuOpen.value) {
    mobileMenuOpen.value = false
  }
}

const realtimeMessage = ref('')
let realtimeTimer: ReturnType<typeof setTimeout> | null = null
let stopRealtime: (() => void) | null = null

function showRealtimeMessage(message: string) {
  realtimeMessage.value = message
  if (realtimeTimer) clearTimeout(realtimeTimer)
  realtimeTimer = setTimeout(() => {
    realtimeMessage.value = ''
  }, 5000)
}

onMounted(() => {
  window.addEventListener('keydown', handleEscape)
  stopRealtime = startLibraryRealtime(showRealtimeMessage)
})

onBeforeUnmount(() => {
  window.removeEventListener('keydown', handleEscape)
  stopRealtime?.()
  if (realtimeTimer) clearTimeout(realtimeTimer)
})
</script>

<template>
  <div class="min-h-screen bg-background font-body-md text-body-md text-on-surface antialiased selection:bg-tecnm-gold/30 selection:text-primary">
    <!-- Barra superior móvil (< lg) -->
    <div class="lg:hidden sticky top-0 z-40 bg-primary text-on-primary px-4 py-3 flex items-center justify-between shadow-md">
      <div class="flex items-center gap-2.5">
        <img
          :src="tecnmIsologo"
          alt="Tecnológico Nacional de México"
          class="h-9 w-auto object-contain shrink-0"
        >
        <div
          class="flex flex-col items-center text-center text-on-primary uppercase font-bold leading-[1.15] tracking-[0.02em]"
          style="font-family: 'Century Gothic', 'Jost', sans-serif;"
        >
          <span class="text-[11px] whitespace-nowrap">TECNOLÓGICO</span>
          <span class="text-[11px] whitespace-nowrap">NACIONAL DE MÉXICO</span>
        </div>
      </div>
      <div class="flex items-center gap-2">
        <ThemeToggleButton compact />
        <button
          type="button"
          class="p-2 rounded-lg bg-primary-container text-on-primary"
          aria-label="Abrir menú de navegación"
          @click="mobileMenuOpen = !mobileMenuOpen"
        >
          <span class="material-symbols-outlined text-[22px]">
            {{ mobileMenuOpen ? 'close' : 'menu' }}
          </span>
        </button>
      </div>
    </div>

    <!-- Fondo del menú móvil -->
    <div
      v-if="mobileMenuOpen"
      class="fixed inset-0 z-40 bg-[#001838]/60 backdrop-blur-xs lg:hidden"
      @click="closeMobileMenu"
    />

    <!-- Menú de navegación lateral persistente -->
    <aside
      :class="[
        'fixed left-0 top-0 bottom-0 w-72 bg-[#0c1f3f] dark:bg-[#060e1d] text-white z-50 flex flex-col justify-between p-6 shadow-2xl border-r border-white/10 transition-transform duration-200',
        mobileMenuOpen ? 'translate-x-0' : '-translate-x-full lg:translate-x-0',
      ]"
    >
      <div class="flex flex-col gap-space-lg">
        <div class="flex items-center justify-center gap-3 pb-space-md border-b border-white/10">
          <img
            :src="tecnmIsologo"
            alt="Tecnológico Nacional de México"
            class="h-12 w-auto object-contain shrink-0"
          >
          <div
            class="flex flex-col items-center text-center text-on-primary uppercase font-bold leading-[1.18] tracking-[0.02em]"
            style="font-family: 'Century Gothic', 'Jost', sans-serif;"
          >
            <span class="text-[13px] whitespace-nowrap">TECNOLÓGICO</span>
            <span class="text-[13px] whitespace-nowrap">NACIONAL DE MÉXICO</span>
          </div>
        </div>

        <div class="px-2">
          <span class="text-[11px] font-bold text-[#8ba2c8] uppercase tracking-widest">
            Módulos de Gestión
          </span>
        </div>

        <nav class="flex flex-col gap-1.5" aria-label="Módulos de Gestión">
          <template v-for="item in visibleNavItems" :key="item.label">
            <RouterLink
              v-if="item.to"
              :to="item.to"
              :aria-current="isActive(item) ? 'page' : undefined"
              :class="[
                'group flex items-center gap-3.5 px-4 py-3 rounded-xl transition-all text-sm relative overflow-hidden',
                isActive(item)
                  ? 'bg-[#1b396a] text-white font-semibold shadow-md shadow-black/20'
                  : 'text-[#8ba2c8] font-medium hover:text-white hover:bg-white/5',
              ]"
              @click="closeMobileMenu"
            >
              <span
                v-if="isActive(item)"
                class="absolute left-0 top-1.5 bottom-1.5 w-1 bg-[#C5A059] rounded-r-full shadow-sm"
                aria-hidden="true"
              />
              <span
                :class="[
                  'material-symbols-outlined text-[20px] transition-colors',
                  isActive(item) ? 'text-[#C5A059]' : 'text-[#8ba2c8] group-hover:text-white',
                ]"
              >
                {{ item.icon }}
              </span>
              <span>{{ item.label }}</span>
            </RouterLink>
            <a
              v-else
              href="#registro-de-asistencia"
              class="flex items-center gap-space-md px-space-md py-space-sm rounded-lg text-on-primary-container hover:bg-primary-container hover:text-on-primary transition-colors font-label-lg text-label-lg"
              title="Módulo próximamente disponible"
              @click.prevent="closeMobileMenu"
            >
              <span class="material-symbols-outlined text-[20px]">{{ item.icon }}</span>
              <span>{{ item.label }}</span>
            </a>
          </template>
        </nav>
      </div>

      <div class="pt-space-md border-t border-on-primary/10 flex flex-col gap-space-sm">
        <ThemeToggleButton class="w-full justify-center" />
        <div class="flex items-center gap-space-sm">
          <div class="w-9 h-9 rounded-full bg-primary-container flex items-center justify-center text-on-primary border border-on-primary/20">
            <span class="material-symbols-outlined text-[18px]">account_circle</span>
          </div>
          <div class="flex flex-col overflow-hidden">
            <span class="font-label-md text-label-md text-on-primary font-medium truncate">
              {{ userName }}
            </span>
            <span class="font-label-sm text-label-sm text-primary-fixed-dim truncate">
              {{ roleSubtitle }}
            </span>
          </div>
        </div>
        <div class="flex items-center justify-between text-primary-fixed-dim font-label-sm text-label-sm pt-space-xs">
          <span class="flex items-center gap-1">
            <span class="w-2 h-2 rounded-full bg-emerald-400"></span>
            En línea
          </span>
          <button
            type="button"
            class="flex items-center gap-1 hover:text-on-primary transition-colors cursor-pointer"
            @click="handleLogout"
          >
            <span class="material-symbols-outlined text-[16px]">logout</span>
            Salir
          </button>
        </div>
      </div>
    </aside>

    <!-- Contenedor principal de vistas -->
    <div class="lg:pl-72 flex flex-col min-h-screen">
      <RouterView />
    </div>

    <!-- Aviso en tiempo real (SignalR) -->
    <div
      v-if="realtimeMessage"
      class="fixed bottom-6 right-6 z-[70] bg-primary text-white px-4 py-3 rounded-xl shadow-xl flex items-center gap-2.5 max-w-sm"
      role="status"
    >
      <span class="material-symbols-outlined text-secondary-fixed text-[22px]">notifications_active</span>
      <span class="text-sm font-medium">{{ realtimeMessage }}</span>
    </div>
  </div>
</template>
