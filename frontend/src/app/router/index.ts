import { createRouter, createWebHistory } from 'vue-router'

import { attendanceRoutes } from '../../modules/attendance'
import { circulationRoutes } from '../../modules/circulation'
import { dashboardRoutes } from '../../modules/dashboard'
import { inventoryRoutes } from '../../modules/inventory'
import { canAccessRoute, fetchCurrentUser, getDefaultRoute, loginUrl } from '../../shared/composables/useAuth'

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes: [
    {
      path: '/',
      component: () => import('../layouts/MainLayout.vue'),
      children: [
        {
          path: '',
          redirect: '/inventory',
        },
        ...inventoryRoutes,
        ...circulationRoutes,
        {
          path: 'returns',
          name: 'returns',
          component: () => import('../../modules/circulation/views/ReturnsView.vue'),
          meta: { title: 'Devolución' },
        },
        ...attendanceRoutes,
        ...dashboardRoutes,
        {
          path: 'admin',
          name: 'admin',
          component: () => import('../../modules/admin/views/AdminPanelView.vue'),
          meta: { title: 'Panel de control' },
        },
        {
          path: 'admin/backups',
          name: 'admin-backups',
          component: () => import('../../modules/admin/views/BackupsView.vue'),
          meta: { title: 'Copias de Seguridad' },
        },
      ],
    },
    {
      path: '/:pathMatch(.*)*',
      name: 'not-found',
      component: () => import('../../shared/views/NotFoundView.vue'),
    },
  ],
  scrollBehavior(to, _from, savedPosition) {
    return savedPosition ?? (to.hash ? { el: to.hash, top: 24 } : { top: 0 })
  },
})

const AUTH_REDIRECT_FLAG = 'tecnm-auth-redirect'

router.beforeEach(async (to) => {
  if (to.name === 'not-found') {
    return true
  }

  const user = await fetchCurrentUser()

  if (!user) {
    // Si el canje con LoginControl falló, deja renderizar la app para mostrar el error
    // en lugar de entrar en un ciclo de redirecciones.
    if (to.query.session === 'error') {
      return true
    }

    if (typeof window !== 'undefined' && !window.sessionStorage.getItem(AUTH_REDIRECT_FLAG)) {
      window.sessionStorage.setItem(AUTH_REDIRECT_FLAG, '1')
      window.location.assign(loginUrl)
      return false
    }

    return true
  }

  if (typeof window !== 'undefined') {
    window.sessionStorage.removeItem(AUTH_REDIRECT_FLAG)
  }

  if (to.name && !canAccessRoute(to.name)) {
    return getDefaultRoute()
  }

  return true
})

router.afterEach((to) => {
  const title = typeof to.meta.title === 'string' ? to.meta.title : 'Proyecto'
  document.title = `${title} | TecNM`
})

export default router
