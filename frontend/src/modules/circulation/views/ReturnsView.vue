<script setup lang="ts">
import ThemeToggleButton from '../../../shared/components/ThemeToggleButton.vue'
</script>

<template>
  <div class="flex flex-col flex-1 min-h-screen bg-background">
    <header class="w-full px-4 sm:px-8 pt-6 pb-4 bg-surface-container-lowest shadow-[0_1px_8px_rgba(0,0,0,0.04)] border-b border-surface-container-high/60">
      <div class="max-w-[1520px] w-full mx-auto flex items-center justify-between gap-3">
        <div class="flex flex-col">
          <span class="font-label-sm text-label-sm text-secondary uppercase font-semibold tracking-wider">
            Tecnológico Nacional de México • Campus Monclova
          </span>
          <h1 class="font-headline-lg !text-[24px] sm:!text-[28px] text-primary font-bold tracking-tight">
            Devolución de Ejemplares
          </h1>
        </div>
        <ThemeToggleButton />
      </div>
    </header>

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
