import { LanguageService } from '../../../core/services/language.service';
import { TestBed } from '@angular/core/testing';
import { FormGroup } from '@angular/forms';
import { signal } from '@angular/core';
import { defer, of, throwError } from 'rxjs';
import { vi } from 'vitest';
import { Sp122List } from './sp122-list';
import { Sp122ApiService } from '../services/sp122-api.service';
import { Sp122FormService } from '../services/sp122-form.service';
import { RoleService } from '../../../core/services/role.service';
import { AlertService } from '../../../shared/alert/alert.service';
import { ConfirmService } from '../../../shared/confirm-dialog/confirm.service';
import { Sp122 } from '../models/sp122';

const row: Sp122 = {
  prkey: 7,
  ng: 20000000,
  vg: 20999999,
  kol: '4',
  ves: 22,
  udl: '12',
  dm: '12000',
  rod: '6',
  utv: '123',
  prg: null,
  spec: null,
  negab: null,
  nSlujb: null,
  nazGr: null,
  nazRus: null,
};

describe('SP122 save validation', () => {
  const persisted = vi.fn();
  const api = {
    checkOverlap: vi.fn(() => of(true)),
    insert: vi.fn(() =>
      defer(() => {
        persisted();
        return of(row);
      }),
    ),
    update: vi.fn(() =>
      defer(() => {
        persisted();
        return of(row);
      }),
    ),
  };
  const alerts = { info: vi.fn(), success: vi.fn(), error: vi.fn() };
  const store = {
    selected: signal<Sp122 | null>(null),
    deselect: vi.fn(),
    select: vi.fn(),
    load: vi.fn(),
  };

  function component() {
    TestBed.configureTestingModule({
      imports: [Sp122List],
      providers: [
        { provide: Sp122ApiService, useValue: api },
        { provide: Sp122FormService, useValue: store },
        { provide: RoleService, useValue: { isAdmin: signal(true) } },
        { provide: AlertService, useValue: alerts },
        { provide: ConfirmService, useValue: {} },
      ],
    }).overrideComponent(Sp122List, { set: { template: '' } });
    const instance = TestBed.createComponent(Sp122List).componentInstance as unknown as {
      form: FormGroup;
      save(): void;
      saving(): boolean;
    };
    instance.form.patchValue({
      ng: '20000000',
      vg: '20999999',
      kol: '4',
      ves: '22',
      udl: '12',
      dm: '12000',
      rod: '6',
      utv: '123',
    });
    return instance;
  }

  beforeEach(() => {
    vi.clearAllMocks();
    store.selected.set(null);
  });

  it('preserves unsaved form values when switching to Russian and back', () => {
    const instance = component();
    const language = TestBed.inject(LanguageService);
    const values = instance.form.getRawValue();
    try {
      language.setLanguage('ru');
      expect(language.text('წაშლა', 'Удалить')).toBe('Удалить');
      expect(document.documentElement.lang).toBe('ru');
      expect(instance.form.getRawValue()).toEqual(values);
      language.setLanguage('ka');
      expect(instance.form.getRawValue()).toEqual(values);
    } finally {
      language.setLanguage('ka');
    }
  });

  it('warns about overlap and still saves', () => {
    const instance = component();
    instance.save();
    expect(alerts.info).toHaveBeenCalled();
    expect(persisted).toHaveBeenCalledOnce();
    expect(instance.saving()).toBe(false);
  });

  it('excludes the selected row and trims names on update', () => {
    store.selected.set(row);
    const instance = component();
    instance.form.patchValue({ nazGr: '  ' + 'ა'.repeat(71) + '  ' });
    instance.save();
    expect(api.checkOverlap).toHaveBeenCalledWith(20000000, 20999999, 7);
    expect(api.update).toHaveBeenCalledWith(7, expect.objectContaining({ nazGr: 'ა'.repeat(70) }));
    expect(persisted).toHaveBeenCalledOnce();
  });

  it('does not save when a required numeric value is zero', () => {
    const instance = component();
    instance.form.patchValue({ kol: '0' });
    instance.save();
    expect(api.checkOverlap).not.toHaveBeenCalled();
    expect(persisted).not.toHaveBeenCalled();
    expect(alerts.error).toHaveBeenCalled();
  });

  it('does not silently ignore an overlap query failure', () => {
    api.checkOverlap.mockReturnValueOnce(throwError(() => new Error('database unavailable')));
    const instance = component();
    instance.save();
    expect(persisted).not.toHaveBeenCalled();
    expect(instance.saving()).toBe(false);
  });
});
