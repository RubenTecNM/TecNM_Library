import axios from 'axios'
import { getActiveAuthToken } from '../composables/useMockAuth'

const baseURL =
  import.meta.env.VITE_API_BASE_URL?.replace(/\/$/, '') ??
  '/api'

export const http = axios.create({
  baseURL,
  headers: {
    Accept: 'application/json',
  },
})

// shortcut: token mock temporal mientras se integra el JWT real de TecNM_LoginControl
http.interceptors.request.use((config) => {
  if (!config.headers.Authorization) {
    config.headers.Authorization = `Bearer ${getActiveAuthToken()}`
  }
  return config
})
