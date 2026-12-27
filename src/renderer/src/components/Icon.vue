<script setup lang="ts">
import { computed } from 'vue'

const ICONS: Record<string, { d: string[]; fill?: boolean }> = {
  spin: { d: ['M20 12a8 8 0 1 1-2.34-5.66', 'M20 4v4h-4'] },
  reset: { d: ['M4 12a8 8 0 1 0 2.34-5.66', 'M4 4v4h4'] },
  triple: { d: ['M4.5 6h4v12h-4z', 'M10 6h4v12h-4z', 'M15.5 6h4v12h-4z'] },
  dice: {
    d: ['M4.5 4.5h15v15h-15z', 'M9 9h.01', 'M15 9h.01', 'M12 12h.01', 'M9 15h.01', 'M15 15h.01']
  },
  cards: { d: ['M8 4h11v14H8z', 'M5 7v13h11'] },
  radar: {
    d: [
      'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z',
      'M12 7a5 5 0 1 0 0 10 5 5 0 0 0 0-10z',
      'M12 12l5.5-5.5',
      'M12 12h.01'
    ]
  },
  pin: { d: ['M9 3h6v5l3 4v2H6v-2l3-4z', 'M12 14v7'] },
  grid: { d: ['M4 4h7v7H4z', 'M13 4h7v7h-7z', 'M4 13h7v7H4z', 'M13 13h7v7h-7z'] },
  speaker: { d: ['M4 9v6h4l5 4V5L8 9z', 'M16.5 9a4 4 0 0 1 0 6', 'M19 6.5a7.5 7.5 0 0 1 0 11'] },
  speakerMute: { d: ['M4 9v6h4l5 4V5L8 9z', 'M16 9.5l5 5', 'M21 9.5l-5 5'] },
  expand: { d: ['M4 9V4h5', 'M20 9V4h-5', 'M4 15v5h5', 'M20 15v5h-5'] },
  help: {
    d: ['M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z', 'M9.6 9.4a2.5 2.5 0 1 1 3.6 2.3c-.8.5-1.2 1-1.2 1.9', 'M12 17h.01']
  },
  settings: { d: ['M4 7h9', 'M17 7h3', 'M4 17h3', 'M11 17h9', 'M15 5v4', 'M9 15v4'] },
  shuffle: { d: ['M3 7h3.5l10 10H21', 'M3 17h3.5l2.6-2.6', 'M15.5 7H21', 'M18.5 4.5L21 7l-2.5 2.5', 'M18.5 14.5L21 17l-2.5 2.5'] },
  history: { d: ['M4 12a8 8 0 1 0 2.4-5.7', 'M4 4v4h4', 'M12 8v4.5l3 1.8'] },
  check: { d: ['M5 12.5l4.5 4.5L19 7.5'] },
  close: { d: ['M6 6l12 12', 'M18 6L6 18'] },
  star: { d: ['M12 3.5l2.7 5.6 6.1.8-4.5 4.2 1.1 6-5.4-3-5.4 3 1.1-6L3.2 9.9l6.1-.8z'] },
  lock: { d: ['M6 11h12v9H6z', 'M9 11V8a3 3 0 0 1 6 0v3'] },
  trash: { d: ['M5 7h14', 'M9 7V5h6v2', 'M7 7l1 13h8l1-13'] },
  duelist: { d: ['M5 5l14 14', 'M19 5L5 19', 'M5 5h4', 'M19 5h-4'] },
  initiator: { d: ['M4 12h13', 'M13 6l6 6-6 6'] },
  controller: { d: ['M7 18a4 4 0 0 1 .6-7.96A5.2 5.2 0 0 1 17.4 11 3.5 3.5 0 0 1 17 18z'] },
  sentinel: { d: ['M12 3l7 3v6c0 4-3 7-7 9-4-2-7-5-7-9V6z'] },
  vmark: { d: ['M2.5 5h6.2l3.3 8.6 3.3-8.6h6.2L13.8 19h-3.6z'], fill: true }
}

const props = withDefaults(defineProps<{ name: string; size?: number | string }>(), {
  size: 18
})

const icon = computed(() => ICONS[props.name] ?? ICONS.help)
</script>

<template>
  <svg
    class="icon"
    :width="size"
    :height="size"
    viewBox="0 0 24 24"
    :fill="icon.fill ? 'currentColor' : 'none'"
    stroke="currentColor"
    stroke-width="1.8"
    stroke-linecap="round"
    stroke-linejoin="round"
    aria-hidden="true"
  >
    <path v-for="(d, i) in icon.d" :key="i" :d="d" />
  </svg>
</template>

<style scoped>
.icon {
  flex: none;
  display: block;
}
</style>
