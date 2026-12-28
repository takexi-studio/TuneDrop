import type { TuneDropAPI } from '@shared/types'

declare global {
  interface Window {
    tunedrop: TuneDropAPI
  }
}

export {}
