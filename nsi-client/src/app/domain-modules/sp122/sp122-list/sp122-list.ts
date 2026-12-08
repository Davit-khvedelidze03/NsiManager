import { LanguageService } from '../../../core/services/language.service';
import { Component, DestroyRef, OnInit, effect, inject, signal, untracked } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import {
  FormControl,
  NonNullableFormBuilder,
  ReactiveFormsModule,
  ValidatorFn,
} from '@angular/forms';
import { RouterLink } from '@angular/router';
import { debounceTime, distinctUntilChanged, finalize, switchMap } from 'rxjs';
import { RoleService } from '../../../core/services/role.service';
import { AlertService } from '../../../shared/alert/alert.service';
import { ConfirmService } from '../../../shared/confirm-dialog/confirm.service';
import { Sp122, Sp122Field, Sp122Request } from '../models/sp122';
import { FieldDef, SP122_FIELDS } from '../models/sp122-fields';
import { Sp122ApiService } from '../services/sp122-api.service';
import { Sp122FormService } from '../services/sp122-form.service';

import { rangeValidator, trimName, validatorsFor } from '../models/sp122-validation';

@Component({
  selector: 'app-sp122-list',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './sp122-list.html',
  styleUrl: './sp122-list.css',
})
export class Sp122List implements OnInit {
  protected readonly lang = inject(LanguageService);
  protected readonly store = inject(Sp122FormService);
  protected readonly roles = inject(RoleService);
  private readonly api = inject(Sp122ApiService);
  private readonly alerts = inject(AlertService);
  private readonly confirm = inject(ConfirmService);
  private readonly destroyRef = inject(DestroyRef);
  private readonly fb = inject(NonNullableFormBuilder);

  protected readonly fields = SP122_FIELDS;
  protected readonly saving = signal(false);
  protected readonly exporting = signal(false);
  protected readonly searchControl = new FormControl('', { nonNullable: true });

  protected readonly form = this.fb.group(
    Object.fromEntries(SP122_FIELDS.map((f) => [f.key, ['', validatorsFor(f)]])) as Record<
      Sp122Field,
      [string, ValidatorFn[]]
    >,
    { validators: rangeValidator },
  );

  constructor() {
    // მომხმარებლის რეჟიმში ფორმა დამალულია — მონიშვნაც და შეუნახავი ცვლილებებიც უქმდება
    effect(() => {
      if (!this.roles.isAdmin()) {
        untracked(() => this.clear());
      }
    });
  }

  ngOnInit(): void {
    this.searchControl.setValue(this.store.searchTerm(), { emitEvent: false });
    this.searchControl.valueChanges
      .pipe(debounceTime(300), distinctUntilChanged(), takeUntilDestroyed(this.destroyRef))
      .subscribe((term) => this.store.search(term));

    const selected = this.store.selected();
    if (selected) {
      this.form.reset(toFormValue(selected));
    }
    this.store.load();
  }

  /** ხაზზე დაჭერა: ფორმაში ჩატვირთვა; იმავე ხაზზე მეორედ დაჭერა — მონიშვნის მოხსნა. */
  protected select(row: Sp122): void {
    if (!this.roles.isAdmin()) {
      return;
    }
    if (this.store.selected()?.prkey === row.prkey) {
      this.clear();
      return;
    }
    this.store.select(row);
    this.form.reset(toFormValue(row));
  }

  protected clear(): void {
    this.store.deselect();
    this.form.reset(emptyFormValue());
  }

  /** „დამატება“ (ახალი) ან „შენახვა“ (მონიშნული ჩანაწერის რედაქტირება). */
  protected save(): void {
    if (!this.roles.isAdmin() || this.saving()) {
      return;
    }
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      this.alerts.error(this.lang.text('შეამოწმეთ წითლად მონიშნული ველები', 'Проверьте поля, выделенные красным'));
      return;
    }

    const request = toRequest(this.form.getRawValue());
    const selected = this.store.selected();
    const operation = selected
      ? this.api.update(selected.prkey, request)
      : this.api.insert(request);

    this.saving.set(true);
    this.api
      .checkOverlap(request.ng!, request.vg!, selected?.prkey)
      .pipe(
        switchMap((overlap) => {
          if (overlap) this.alerts.info(this.lang.text('დიაპაზონის განმეორებითი შეყვანა — დიაპაზონები იკვეთება', 'Диапазон пересекается с существующей записью'));
          return operation;
        }),
        finalize(() => this.saving.set(false)),
      )
      .subscribe({
        next: (row) => {
          if (selected) {
            this.alerts.success(this.lang.text('ცვლილება შენახულია', 'Изменения сохранены'));
            this.store.select(row);
            this.form.reset(toFormValue(row));
          } else {
            this.alerts.success(this.lang.text('ჩანაწერი დამატებულია', 'Запись добавлена'));
            this.clear();
          }
          this.store.load();
        },
        // შეცდომას errorInterceptor-ი უკვე აჩვენებს
        error: () => undefined,
      });
  }

  protected exportExcel(): void {
    if (this.exporting()) return;

    this.exporting.set(true);
    this.api.exportExcel(this.searchControl.value.trim()).pipe(
      takeUntilDestroyed(this.destroyRef),
      finalize(() => this.exporting.set(false)),
    ).subscribe({
      next: (file) => {
        const url = URL.createObjectURL(file);
        const link = document.createElement('a');
        link.href = url;
        link.download = 'SP-122.xlsx';
        link.click();
        setTimeout(() => URL.revokeObjectURL(url), 1000);
      },
      error: () => undefined, // The HTTP error interceptor shows the message.
    });
  }

  protected async remove(): Promise<void> {
    const selected = this.store.selected();
    if (!selected || !this.roles.isAdmin()) {
      return;
    }

    const confirmed = await this.confirm.ask(this.lang.text(`წაიშალოს ჩანაწერი ${selected.ng} – ${selected.vg}?`, `Удалить запись ${selected.ng} – ${selected.vg}?`), this.lang.text('წაშლა', 'Удалить'));
    if (!confirmed) {
      return;
    }

    this.api.delete(selected.prkey).subscribe({
      next: () => {
        this.alerts.success(this.lang.text('ჩანაწერი წაშლილია', 'Запись удалена'));
        this.clear();
        this.store.load();
      },
      error: () => undefined,
    });
  }

  protected isSelected(row: Sp122): boolean {
    return this.store.selected()?.prkey === row.prkey;
  }

  protected showError(key: Sp122Field): boolean {
    const control = this.form.controls[key];
    const touched = control.touched || control.dirty;
    if (control.invalid && touched) {
      return true;
    }
    return (
      touched &&
      ((key === 'vg' && this.form.hasError('range')) ||
        (key === 'utv' && this.form.hasError('utvLength')))
    );
  }

  protected errorText(field: FieldDef): string {
    const control = this.form.controls[field.key];
    if (control.hasError('descriptionLanguage')) {
      return field.key === 'nazGr'
        ? this.lang.text('გამოიყენეთ მხოლოდ ქართული ასოები', 'Используйте только грузинские буквы')
        : this.lang.text('გამოიყენეთ მხოლოდ რუსული ასოები', 'Используйте только русские буквы');
    }
    if (control.hasError('required')) {
      return this.lang.text('სავალდებულო ველი', 'Обязательное поле');
    }
    if (control.hasError('nonzero')) return this.lang.text('შეიყვანეთ ნულისგან განსხვავებული რიცხვი', 'Введите ненулевое число');
    if (control.hasError('ending'))
      return field.key === 'ng'
        ? this.lang.text('ქვედა ზღვარი უნდა მთავრდებოდეს 0-ით', 'Нижняя граница должна оканчиваться на 0')
        : this.lang.text('ზედა ზღვარი უნდა მთავრდებოდეს 9-ით', 'Верхняя граница должна оканчиваться на 9');
    if (field.key === 'utv' && this.form.hasError('utvLength'))
      return this.lang.text(
        `ტიპის კოდი ამ ნომრისთვის უნდა იყოს ${this.form.getError('utvLength')}-ნიშნა`,
        `Код типа для этого номера должен содержать ${this.form.getError('utvLength')} цифры`,
      );
    if (control.hasError('maxIntegerDigits'))
      return this.lang.text(`მთელ ნაწილში მაქსიმუმ ${field.maxIntegerDigits} ციფრი`, `Максимум ${field.maxIntegerDigits} цифр в целой части`);
    if (control.hasError('maxlength')) {
      return this.lang.text(`მაქსიმუმ ${field.maxLength} სიმბოლო`, `Максимум ${field.maxLength} символов`);
    }
    if (control.hasError('pattern')) {
      switch (field.kind) {
        case 'wagon':
          return this.lang.text('უნდა იყოს 8-ნიშნა რიცხვი', 'Введите восьмизначное число');
        case 'decimal':
          return this.lang.text('რიცხვი, მაქსიმუმ 2 ათწილადით', 'Число с максимум двумя знаками после запятой');
        case 'numericText':
          return this.lang.text('შეიყვანეთ რიცხვი', 'Введите число');
        default:
          return this.lang.text('მხოლოდ მთელი რიცხვი', 'Введите целое число');
      }
    }
    if (field.key === 'vg' && this.form.hasError('range')) {
      return this.lang.text('ზედა ზღვარი უნდა აღემატებოდეს ქვედას', 'Верхняя граница должна быть больше нижней');
    }
    return '';
  }

  protected inputMode(field: FieldDef): string | null {
    switch (field.kind) {
      case 'text':
        return null;
      case 'decimal':
      case 'numericText':
        return 'decimal';
      default:
        return 'numeric';
    }
  }
}

type FormValue = Record<Sp122Field, string>;

function emptyFormValue(): FormValue {
  return Object.fromEntries(SP122_FIELDS.map((f) => [f.key, ''])) as FormValue;
}

function toFormValue(row: Sp122): FormValue {
  return Object.fromEntries(
    SP122_FIELDS.map((f) => [f.key, row[f.key]?.toString() ?? '']),
  ) as FormValue;
}

/** ფორმის ტექსტები → API-ის მოთხოვნა: ცარიელი → null, რიცხვები → number. */
function toRequest(value: FormValue): Sp122Request {
  const entries = SP122_FIELDS.map((f) => {
    const raw = value[f.key].trim();
    if (raw === '') {
      return [f.key, null];
    }
    if (f.kind === 'text') return [f.key, trimName(raw)];
    return [
      f.key,
      f.kind === 'numericText' || f.key === 'prg'
        ? raw
        : Number(raw.replace(',', '.')),
    ];
  });
  return Object.fromEntries(entries) as Sp122Request;
}
