import { createRouter, createWebHistory } from 'vue-router'

import { attendanceRoutes } from '../../modules/attendance'
import { circulationRoutes } from '../../modules/circulation'
import { dashboardRoutes } from '../../modules/dashboard'
import { inventoryRoutes } from '../../modules/inventory'
import { canAccessRoute, getActiveRoleConfig } from '../../shared/composables/useMockAuth'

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

router.beforeEach((to) => {
  if (to.name && to.name !== 'not-found' && !canAccessRoute(to.name)) {
    return getActiveRoleConfig().defaultRoute
  }
  return true
})

router.afterEach((to) => {
  const title = typeof to.meta.title === 'string' ? to.meta.title : 'Proyecto'
  document.title = `${title} | TecNM`
})

export default router
