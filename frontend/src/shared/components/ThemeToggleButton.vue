<script setup lang="ts">
import { useTheme } from '../composables/useTheme'

withDefaults(
  defineProps<{
    compact?: boolean
  }>(),
  {
    compact: false,
  },
)

const { dark, toggleTheme } = useTheme()
</script>

<template>
  <button
    type="button"
    :aria-label="dark ? 'Cambiar a modo claro' : 'Cambiar a modo oscuro'"
    :title="dark ? 'Cambiar a modo claro' : 'Cambiar a modo oscuro'"
    :class="[
      'theme-toggle-btn flex items-center gap-2 rounded-full border transition-all shadow-sm cursor-pointer select-none',
      compact ? 'px-2.5 py-1.5' : 'px-3.5 py-1.5',
      dark
        ? 'bg-[#1b2842] border-slate-700 text-slate-100 hover:bg-[#243658]'
        : 'bg-surface-container-low border-outline-variant/40 text-on-surface hover:bg-surface-container',
    ]"
    @click="toggleTheme"
  >
    <span
      :class="[
        'material-symbols-outlined text-[18px]',
        dark ? 'text-amber-300' : 'text-amber-500',
      ]"
    >
      {{ dark ? 'light_mode' : 'dark_mode' }}
    </span>
    <span v-if="!compact" class="font-label-sm text-label-sm font-semibold whitespace-nowrap">
      {{ dark ? 'Modo Claro' : 'Modo Oscuro' }}
    </span>
  </button>
</template>
