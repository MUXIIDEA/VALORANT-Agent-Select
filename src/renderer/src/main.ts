import { createApp } from 'vue'
import { createPinia } from 'pinia'
import '@fontsource/rajdhani/500.css'
import '@fontsource/rajdhani/600.css'
import '@fontsource/rajdhani/700.css'
// 只打包简体中文子集（单个 woff2），避免把 100+ 个 unicode-range 分片全部塞进安装包
import '@fontsource/noto-sans-sc/chinese-simplified-700.css'
import '@fontsource/noto-sans-sc/chinese-simplified-900.css'
import './styles/theme.css'
import App from './App.vue'

createApp(App).use(createPinia()).mount('#app')
