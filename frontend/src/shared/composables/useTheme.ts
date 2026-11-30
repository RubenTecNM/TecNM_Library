import { ref, watch } from 'vue'

const STORAGE_KEY = 'tecnm-theme'

function resolveInitialDark(): boolean {
  try {
    const saved = window.localStorage.getItem(STORAGE_KEY)
    if (saved === 'dark') return true
    if (saved === 'light') return false
  } catch {
    // Ignore storage access errors
  }
  return window.matchMedia?.('(prefers-color-scheme: dark)').matches ?? false
}

const dark = ref<boolean>(resolveInitialDark())

watch(
  dark,
  (value) => {
    document.documentElement.classList.toggle('dark', value)
    document.documentElement.dataset.theme = value ? 'dark' : 'light'
    try {
      window.localStorage.setItem(STORAGE_KEY, value ? 'dark' : 'light')
    } catch {
      // Ignore storage access errors
    }
  },
  { immediate: true },
)

export function useTheme() {
  function toggleTheme() {
    dark.value = !dark.value
  }

  return { dark, toggleTheme }
}
