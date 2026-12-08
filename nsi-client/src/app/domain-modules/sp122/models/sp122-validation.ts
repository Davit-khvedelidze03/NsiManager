import { AbstractControl, ValidationErrors, ValidatorFn, Validators } from '@angular/forms';
import { FieldDef, FieldKind } from './sp122-fields';

export const PATTERNS: Record<Exclude<FieldKind, 'text'>, RegExp> = {
  wagon: /^[1-9]\d{7}$/,
  decimal: /^-?\d{1,8}([.,]\d{1,2})?$/,
  integer: /^\d{1,10}$/,
  numericText: /^-?\d+([.,]\d+)?$/,
};

const DESCRIPTION_PATTERNS = {
  nazGr: /^[\u10d0-\u10fa\u10fd-\u10ff\u1c90-\u1cba\u1cbd-\u1cbf0-9\p{P}\p{Zs}]*$/u,
  nazRus: /^[А-Яа-яЁё0-9\p{P}\p{Zs}]*$/u,
};

export function rangeValidator(group: AbstractControl): ValidationErrors | null {
  const ng = group.get('ng')?.value as string;
  const vg = group.get('vg')?.value as string;
  const utv = group.get('utv')?.value as string;
  const errors: ValidationErrors = {};
  if (PATTERNS.wagon.test(ng) && PATTERNS.wagon.test(vg) && Number(ng) >= Number(vg))
    errors['range'] = true;
  if (PATTERNS.wagon.test(ng) && utv && PATTERNS.numericText.test(utv)) {
    const number = Number(ng);
    const length =
      (number >= 39000000 && number <= 39999999) || (number >= 50000000 && number <= 59999999)
        ? 4
        : 3;
    // STR(Value) in the legacy form discards leading zeros and has zero decimals.
    const code = Number(utv.replace(',', '.'));
    const normalized = (Math.sign(code) * Math.floor(Math.abs(code) + 0.5)).toString();
    if (normalized.length !== length) errors['utvLength'] = length;
  }
  return Object.keys(errors).length ? errors : null;
}

export function validatorsFor(field: FieldDef): ValidatorFn[] {
  const validators: ValidatorFn[] = [];
  if (field.required) validators.push(Validators.required);
  if (field.maxLength) validators.push(Validators.maxLength(field.maxLength));
  if (field.kind !== 'text') validators.push(Validators.pattern(PATTERNS[field.kind]));
  if (field.key === 'nazGr' || field.key === 'nazRus') {
    const pattern = DESCRIPTION_PATTERNS[field.key];
    validators.push((control) =>
      pattern.test(String(control.value ?? '').trim()) ? null : { descriptionLanguage: true },
    );
  }
  const maxIntegerDigits = field.maxIntegerDigits;
  if (maxIntegerDigits !== undefined) {
    validators.push((control) => {
      const integer = /^-?([0-9]+)/.exec(String(control.value))?.[1];
      return integer && integer.length > maxIntegerDigits ? { maxIntegerDigits: true } : null;
    });
  }
  if (['kol', 'ves', 'udl', 'dm', 'rod', 'utv'].includes(field.key)) {
    validators.push((control) =>
      control.value !== '' && Number(String(control.value).replace(',', '.')) === 0
        ? { nonzero: true }
        : null,
    );
  }
  if (field.key === 'ng' || field.key === 'vg') {
    validators.push((control) =>
      control.value && !String(control.value).endsWith(field.key === 'ng' ? '0' : '9')
        ? { ending: true }
        : null,
    );
  }
  return validators;
}

/** Count Unicode code points so trimming cannot leave half of a surrogate pair. */
export function trimName(value: string): string {
  return Array.from(value.trim()).slice(0, 70).join('').trim();
}
