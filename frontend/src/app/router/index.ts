import { createRouter, createWebHistory } from 'vue-router'

import { attendanceRoutes } from '../../modules/attendance'
import { circulationRoutes } from '../../modules/circulation'
import { dashboardRoutes } from '../../modules/dashboard'
import { inventoryRoutes } from '../../modules/inventory'

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes: [
    {
      path: '/login',
      name: 'login',
      component: () => import('../../modules/session/views/SessionView.vue'),
      meta: { title: 'Iniciar sesión', public: true },
    },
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

// Guardia de autenticación pausada temporalmente para pruebas libres de módulos
router.afterEach((to) => {
  const title = typeof to.meta.title === 'string' ? to.meta.title : 'Proyecto'
  document.title = `${title} | TecNM`
})

export default router
