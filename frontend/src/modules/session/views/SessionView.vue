<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import tecnmIsologo from '../../../shared/assets/tecnm-isologo.svg'
import { startRemoteLogin } from '../../../shared/api/sessionApi'
import { useTheme } from '../../../shared/composables/useTheme'
import { useAuthStore } from '../../../shared/stores/authStore'

const route = useRoute()
const router = useRouter()
const auth = useAuthStore()
useTheme()

const checkingSession = ref(true)
const redirecting = ref(false)

const hasSessionError = computed(() => route.query.session === 'error')

function handleRemoteLogin() {
  redirecting.value = true
  startRemoteLogin()
}

onMounted(async () => {
  const authenticated = await auth.hydrateSession()
  if (authenticated) {
    await router.replace('/')
    return
  }
  checkingSession.value = false
})
</script>

<template>
  <main class="min-h-screen bg-[#0c1f3f] dark:bg-[#060e1d] text-white flex items-center justify-center p-6">
    <section
      class="w-full max-w-md rounded-2xl bg-white/5 backdrop-blur-md border border-white/10 shadow-2xl p-8 flex flex-col items-center text-center gap-6"
    >
      <div class="flex flex-col items-center gap-3">
        <img
          :src="tecnmIsologo"
          alt="Tecnológico Nacional de México"
          class="h-16 w-auto object-contain"
        >
        <div
          class="flex flex-col items-center uppercase font-bold leading-[1.18] tracking-[0.03em]"
          style="font-family: 'Century Gothic', 'Jost', sans-serif;"
        >
          <span class="text-sm text-white">TECNOLÓGICO</span>
          <span class="text-sm text-white">NACIONAL DE MÉXICO</span>
        </div>
        <div class="h-0.5 w-16 bg-[#C5A059] rounded-full mt-1" aria-hidden="true" />
      </div>

      <div class="space-y-2">
        <h1 class="text-xl font-semibold text-white">
          Sistema de Gestión Bibliotecaria
        </h1>
        <p class="text-sm text-[#b9c9e3]">
          El acceso se realiza mediante autenticación institucional centralizada.
        </p>
      </div>

      <div
        v-if="hasSessionError"
        role="alert"
        class="w-full rounded-xl bg-red-500/15 border border-red-400/40 px-4 py-3 text-left flex items-start gap-3 text-sm text-red-100"
      >
        <span class="material-symbols-outlined text-[20px] text-red-300 shrink-0 mt-0.5">
          error
        </span>
        <div>
          <p class="font-semibold text-white">No se pudo iniciar sesión</p>
          <p class="text-red-100/90 mt-0.5">
            La autenticación con LoginControl falló o fue cancelada. Inténtalo nuevamente.
          </p>
        </div>
      </div>

      <div v-if="checkingSession" class="py-3 text-sm text-[#8ba2c8] flex items-center gap-2">
        <span class="material-symbols-outlined text-[18px] animate-spin">progress_activity</span>
        <span>Verificando sesión activa...</span>
      </div>

      <button
        v-else
        type="button"
        :disabled="redirecting"
        class="w-full inline-flex items-center justify-center gap-2.5 rounded-xl bg-[#1b396a] hover:bg-[#244a88] active:bg-[#16305a] disabled:opacity-60 disabled:cursor-not-allowed text-white font-semibold px-5 py-3.5 shadow-lg shadow-black/25 border border-[#C5A059]/40 transition-colors cursor-pointer"
        @click="handleRemoteLogin"
      >
        <span class="material-symbols-outlined text-[20px] text-[#C5A059]">login</span>
        <span>{{ redirecting ? 'Redirigiendo a LoginControl...' : 'Iniciar sesión con LoginControl' }}</span>
      </button>

      <p class="text-xs text-[#8ba2c8]">
        Serás redirigido al servicio institucional de autenticación LoginControl.
      </p>
    </section>
  </main>
</template>
