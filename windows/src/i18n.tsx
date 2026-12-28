import React, { createContext, useContext, useMemo } from 'react'
import { type AppLanguage, resolveIsEnglish } from '@shared/types'

interface I18nContextValue {
  languagePref: AppLanguage
  isEn: boolean
  t: (zh: string, en: string) => string
}

const I18nContext = createContext<I18nContextValue>({
  languagePref: 'system',
  isEn: false,
  t: (zh) => zh,
})

export const I18nProvider: React.FC<{
  language: AppLanguage | undefined
  children: React.ReactNode
}> = ({ language = 'system', children }) => {
  const value = useMemo<I18nContextValue>(() => {
    const sysLocale =
      (typeof navigator !== 'undefined' && (navigator.language || navigator.languages?.[0])) ||
      'en-US'
    const isEn = resolveIsEnglish(language, sysLocale)
    return {
      languagePref: language,
      isEn,
      t: (zh: string, en: string) => (isEn ? en : zh),
    }
  }, [language])

  return <I18nContext.Provider value={value}>{children}</I18nContext.Provider>
}

export function useI18n() {
  return useContext(I18nContext)
}
