import { Location } from '@angular/common';
import { RouterLink } from '@angular/router';
import { LanguageService } from '../../../core/services/language.service';
import { DatePipe } from '@angular/common';
import { HttpClient, HttpParams } from '@angular/common/http';
import { Component, DestroyRef, inject, OnInit, computed, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { FormControl, ReactiveFormsModule } from '@angular/forms';
import { Subscription, debounceTime, finalize } from 'rxjs';
import { API_URL } from '../../../core/api';
import { Sp122Request } from '../models/sp122';
import { SP122_FIELDS } from '../models/sp122-fields';

interface HistoryEntry {
  auditId: string;
  prkey: number;
  operation: 'INSERT' | 'UPDATE' | 'DELETE';
  changedAtUtc: string;
  before: Sp122Request | null;
  after: Sp122Request | null;
}

interface HistoryPage {
  page: number;
  totalPages: number;
  items: HistoryEntry[];
}

@Component({
  imports: [DatePipe, ReactiveFormsModule, RouterLink],
  templateUrl: './sp122-history.html',
  styles: [`
    .table-scroll { overflow-x: auto; }
    .comparison { margin-top: .75rem; }
    .comparison td { white-space: normal; overflow-wrap: anywhere; }
    .changed { font-weight: 600; }
    summary { cursor: pointer; }
    .history-search { margin: 0 0 1rem; }
    .pager { flex-wrap: wrap; }
  `],
})
export class Sp122History implements OnInit {
  protected readonly lang = inject(LanguageService);
  private readonly http = inject(HttpClient);
  private readonly destroyRef = inject(DestroyRef);
  protected readonly fields = SP122_FIELDS;
  private request?: Subscription;
  private filter = new HttpParams();
  protected readonly search = new FormControl('', { nonNullable: true });
  protected readonly invalidSearch = signal(false);
  protected readonly result = signal<HistoryPage>({ page: 1, totalPages: 0, items: [] });
  protected readonly pageNumbers = computed(() => {
    const { page, totalPages } = this.result();
    const nearby = [page - 2, page - 1, page, page + 1, page + 2];
    return [...new Set([1, ...nearby, totalPages])]
      .filter((number) => number > 0 && number <= totalPages)
      .sort((a, b) => a - b);
  });

  private readonly location = inject(Location);

  protected goBack(): void {
    this.location.back();
  }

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
    this.search.valueChanges.pipe(
      debounceTime(300),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe(() => this.submitSearch());
    this.load(1);
  }

  protected submitSearch(): void {
    const query = this.search.value.trim();
    let filter = new HttpParams();
    if (/^[0-9]{1,10}$/.test(query)) {
      filter = filter.set('recordIdPrefix', query);
    } else if (query) {
      const dayFirst = /^([0-9]{1,2})[./]([0-9]{1,2})[./]([0-9]{4})$/.exec(query);
      const yearFirst = /^([0-9]{4})-([0-9]{2})-([0-9]{2})$/.exec(query);
      const parts = dayFirst ? [dayFirst[3], dayFirst[2], dayFirst[1]] : yearFirst?.slice(1);
      const [year, month, day] = parts?.map(Number) ?? [];
      const start = new Date(0);
      start.setFullYear(year, month - 1, day);
      start.setHours(0, 0, 0, 0);
      if (year < 1 || year > 9998 || start.getFullYear() !== year ||
          start.getMonth() !== month - 1 || start.getDate() !== day) {
        this.request?.unsubscribe();
        this.invalidSearch.set(true);
        return;
      }
      const end = new Date(start);
      end.setDate(end.getDate() + 1);
      end.setHours(0, 0, 0, 0);
      filter = filter.set('from', start.toISOString()).set('until', end.toISOString());
    }
    const wasInvalid = this.invalidSearch();
    this.invalidSearch.set(false);
    if (!wasInvalid && !this.failed() && this.filter.toString() === filter.toString() &&
        this.result().page === 1) return;
    this.filter = filter;
    this.load(1);
  }

  protected load(page: number): void {
    this.request?.unsubscribe();
    this.loading.set(true);
    this.failed.set(false);
    this.request = this.http.get<HistoryPage>(`${API_URL}/sp122/history`, {
      params: this.filter.set('page', page),
    }).pipe(
      takeUntilDestroyed(this.destroyRef),
      finalize(() => this.loading.set(false)),
    ).subscribe({
      next: (result) => this.result.set(result),
      error: () => {
        this.result.set({ page: 1, totalPages: 0, items: [] });
        this.failed.set(true);
      },
    });
  }
}
