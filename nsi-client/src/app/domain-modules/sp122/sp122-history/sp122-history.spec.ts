import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { vi } from 'vitest';
import { Sp122History } from './sp122-history';

describe('SP-122 history search', () => {
  it('filters while typing, renders matching rows and restores all rows when cleared', () => {
    vi.useFakeTimers();
    try {
      TestBed.configureTestingModule({
        imports: [Sp122History],
        providers: [provideHttpClient(), provideHttpClientTesting()],
      });
      const fixture = TestBed.createComponent(Sp122History);
      const http = TestBed.inject(HttpTestingController);
      const row = {
        auditId: '1', prkey: 123, operation: 'INSERT', changedAtUtc: '2026-12-08T06:00:00Z',
        before: null, after: null,
      };
      const otherRow = { ...row, auditId: '2', prkey: 127 };
      const response = { page: 1, totalPages: 1 };
      fixture.detectChanges();
      http.expectOne('/api/sp122/history?page=1').flush({ ...response, items: [row, otherRow] });

      const input = fixture.nativeElement.querySelector('input') as HTMLInputElement;
      const setSearch = (value: string) => {
        input.value = value;
        input.dispatchEvent(new Event('input'));
        vi.advanceTimersByTime(300);
      };

      for (const prefix of ['1', '12']) {
        setSearch(prefix);
        http.expectOne('/api/sp122/history?recordIdPrefix=' + prefix + '&page=1')
          .flush({ ...response, items: [row, otherRow] });
        fixture.detectChanges();
        expect(fixture.nativeElement.querySelectorAll('.table-scroll > table > tbody > tr')).toHaveLength(2);
      }
      setSearch('123');
      http.expectOne('/api/sp122/history?recordIdPrefix=123&page=1').flush({ ...response, items: [row] });
      fixture.detectChanges();
      expect(fixture.nativeElement.querySelectorAll('.table-scroll > table > tbody > tr')).toHaveLength(1);

      setSearch('8/12/2026');
      http.expectOne((request) =>
        request.params.get('from') === new Date(2026, 11, 8).toISOString() &&
        request.params.get('until') === new Date(2026, 11, 9).toISOString() &&
        request.params.get('page') === '1',
      ).flush({ ...response, items: [row] });

      setSearch('');
      http.expectOne('/api/sp122/history?page=1').flush({ ...response, items: [row, otherRow] });
      fixture.detectChanges();
      expect(fixture.nativeElement.querySelectorAll('.table-scroll > table > tbody > tr')).toHaveLength(2);
      http.verify();
    } finally {
      vi.useRealTimers();
    }
  });
});
