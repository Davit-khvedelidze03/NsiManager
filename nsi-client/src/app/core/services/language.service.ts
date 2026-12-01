import { DOCUMENT, Injectable, inject, signal } from '@angular/core';

type Language = 'ka' | 'ru';
const STORAGE_KEY = 'nsi.language';

@Injectable({ providedIn: 'root' })
export class LanguageService {
  private readonly document = inject(DOCUMENT);
  private readonly current = signal<Language>(this.restore());
  readonly language = this.current.asReadonly();

  constructor() {
    this.document.documentElement.lang = this.current();
  }

  setLanguage(language: Language): void {
    this.current.set(language);
    this.document.documentElement.lang = language;
    try {
      this.document.defaultView?.localStorage.setItem(STORAGE_KEY, language);
    } catch {
      // The current language remains available when storage is blocked.
    }
  }

  text(ka: string, ru: string): string {
    return this.current() === 'ru' ? ru : ka;
  }

  private restore(): Language {
    try {
      return this.document.defaultView?.localStorage.getItem(STORAGE_KEY) === 'ru' ? 'ru' : 'ka';
    } catch {
      return 'ka';
    }
  }
}
