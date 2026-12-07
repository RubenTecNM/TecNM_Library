import { http } from './http'

export interface SessionUser {
  id: string
  name: string
  email: string
  role: string
}

export interface SessionResponse {
  user: SessionUser
  expiresAt: string
}

export async function getSession(): Promise<SessionResponse> {
  const { data } = await http.get<SessionResponse>('/session', {
    withCredentials: true,
  })
  return data
}

export async function logoutSession(): Promise<void> {
  await http.post('/session/logout', undefined, {
    withCredentials: true,
  })
}

export function startRemoteLogin(): void {
  window.location.assign('/auth/remote-login')
}
