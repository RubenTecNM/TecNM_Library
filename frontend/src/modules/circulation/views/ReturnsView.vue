<script setup lang="ts">
import InstitutionalHeader from '../../../shared/components/InstitutionalHeader.vue'
</script>

<template>
  <div class="flex flex-col flex-1 min-h-screen bg-background">
    <InstitutionalHeader />

    <main class="w-full flex-1 px-4 sm:px-8 py-8 flex items-center justify-center">
      <section class="max-w-lg w-full bg-surface-container-lowest rounded-2xl p-8 shadow-sm border border-surface-container-high/60 text-center flex flex-col items-center gap-3">
        <div class="w-12 h-12 rounded-xl bg-surface-container-low text-primary flex items-center justify-center">
          <span class="material-symbols-outlined text-[28px]">assignment_return</span>
        </div>
        <h2 class="font-headline-sm text-headline-sm text-primary font-bold">
          Módulo de Devolución
        </h2>
        <p class="font-body-md text-body-md text-on-surface-variant">
          Vista lista para integrar el diseño definitivo de devoluciones.
        </p>
      </section>
    </main>
  </div>
</template>
