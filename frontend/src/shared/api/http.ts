import axios from 'axios'
import { useAuthStore } from '../stores/authStore'

const baseURL =
  import.meta.env.VITE_API_BASE_URL?.replace(/\/$/, '') ??
  '/api'

export const http = axios.create({
  baseURL,
  headers: {
    Accept: 'application/json',
  },
})

http.interceptors.request.use((config) => {
  const auth = useAuthStore()
  const token = auth.token || 'admin-token'
  config.headers = config.headers ?? {}
  config.headers.Authorization = `Bearer ${token}`
  return config
})
