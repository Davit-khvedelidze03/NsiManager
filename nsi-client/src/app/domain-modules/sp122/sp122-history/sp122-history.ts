import { LanguageService } from '../../../core/services/language.service';
import { DatePipe } from '@angular/common';
import { HttpClient, HttpParams } from '@angular/common/http';
import { Component, DestroyRef, inject, OnInit, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { finalize } from 'rxjs';
import { API_URL } from '../../../core/api';
import { Sp122Request } from '../models/sp122';
import { SP122_FIELDS } from '../models/sp122-fields';

interface HistoryEntry {
  auditId: string;
  prkey: number;
  operation: 'INSERT' | 'UPDATE' | 'DELETE';
  changedAtUtc: string;
  sqlLogin: string;
  before: Sp122Request | null;
  after: Sp122Request | null;
}

interface HistoryPage {
  page: number;
  hasNext: boolean;
  items: HistoryEntry[];
}

@Component({
  imports: [DatePipe],
  templateUrl: './sp122-history.html',
  styles: [`
    .table-scroll { overflow-x: auto; }
    .comparison { margin-top: .75rem; }
    .comparison td { white-space: normal; overflow-wrap: anywhere; }
    .changed { font-weight: 600; }
    summary { cursor: pointer; }
    .history-controls { display: flex; align-items: center; gap: .75rem; margin-top: 1rem; }
  `],
})
export class Sp122History implements OnInit {
  protected readonly lang = inject(LanguageService);
  private readonly http = inject(HttpClient);
  private readonly destroyRef = inject(DestroyRef);
  protected readonly fields = SP122_FIELDS;
  protected readonly result = signal<HistoryPage>({ page: 1, hasNext: false, items: [] });
  protected readonly loading = signal(false);
  protected readonly failed = signal(false);
  protected operationLabel(operation: HistoryEntry['operation']): string {
    const labels = {
      INSERT: ['დამატება', 'Добавление'],
      UPDATE: ['შეცვლა', 'Изменение'],
      DELETE: ['წაშლა', 'Удаление'],
    } as const;
    const [ka, ru] = labels[operation];
    return this.lang.text(ka, ru);
  }

  ngOnInit(): void {
    this.load(1);
  }

  protected load(page: number): void {
    this.loading.set(true);
    this.failed.set(false);
    this.http.get<HistoryPage>(`${API_URL}/sp122/history`, {
      params: new HttpParams().set('page', page),
    }).pipe(
      takeUntilDestroyed(this.destroyRef),
      finalize(() => this.loading.set(false)),
    ).subscribe({
      next: (result) => this.result.set(result),
      error: () => this.failed.set(true),
    });
  }
}
