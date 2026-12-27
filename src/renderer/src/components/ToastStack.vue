<script setup lang="ts">
import { useSessionStore } from '@/stores/session'

const session = useSessionStore()
</script>

<template>
  <div class="toasts">
    <div
      v-for="item in session.toasts"
      :key="item.id"
      class="toast"
      :class="`toast--${item.kind}`"
    >
      {{ item.text }}
    </div>
  </div>
</template>
