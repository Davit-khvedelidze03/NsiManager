import { FormControl, FormGroup } from '@angular/forms';
import { SP122_FIELDS } from './sp122-fields';
import { rangeValidator, trimName, validatorsFor } from './sp122-validation';

function form(ng = '20000000', vg = '20999999', utv = '123') {
  return new FormGroup(
    { ng: new FormControl(ng), vg: new FormControl(vg), utv: new FormControl(utv) },
    rangeValidator,
  );
}
function field(key: string, value: string) {
  return new FormControl(value, validatorsFor(SP122_FIELDS.find((f) => f.key === key)!));
}

describe('SP122 business validation', () => {
  it('requires eight digits and correct endings', () => {
    expect(field('ng', '20000000').valid).toBe(true);
    expect(field('vg', '20999999').valid).toBe(true);
    for (const value of ['20000001', '2000000', 'abcdefgh', '00000000', ''])
      expect(field('ng', value).valid).toBe(false);
    expect(field('vg', '20999998').valid).toBe(false);
  });
  it('requires strict ordering and revalidates when bounds change', () => {
    const group = form();
    expect(group.valid).toBe(true);
    group.controls.vg.setValue('20000000');
    expect(group.hasError('range')).toBe(true);
    group.controls.vg.setValue('19999999');
    expect(group.hasError('range')).toBe(true);
    group.controls.vg.setValue('20999999');
    expect(group.valid).toBe(true);
  });
  it('does not impose digit-by-digit ordering', () => {
    expect(form('20009000', '20010009').valid).toBe(true);
  });
  it('requires nonzero numbers without imposing positivity', () => {
    for (const key of ['kol', 'ves', 'udl', 'dm', 'rod', 'utv']) {
      for (const value of ['', '0', '0.00', 'abc']) expect(field(key, value).valid).toBe(false);
      expect(field(key, '-2').valid).toBe(true);
    }
  });
  it('uses inclusive special-number ranges for code length', () => {
    for (const ng of ['39000000', '39999999', '50000000', '59999999']) {
      expect(form(ng, '99999999', '1234').hasError('utvLength')).toBe(false);
      expect(form(ng, '99999999', '123').hasError('utvLength')).toBe(true);
    }
    for (const ng of ['38999999', '40000000', '49999999', '60000000']) {
      expect(form(ng, '99999999', '123').hasError('utvLength')).toBe(false);
      expect(form(ng, '99999999', '1234').hasError('utvLength')).toBe(true);
    }
  });
  it('uses numeric STR semantics, including zeros, rounding and sign', () => {
    expect(form('20000000', '20999999', '00123').valid).toBe(true);
    expect(form('20000000', '20999999', '012').hasError('utvLength')).toBe(true);
    expect(form('20000000', '20999999', '99.5').valid).toBe(true);
    expect(form('20000000', '20999999', '-12').valid).toBe(true);
    const group = form();
    group.controls.ng.setValue('39000000');
    expect(group.hasError('utvLength')).toBe(true);
  });
  it('trims names to 70 Unicode characters after trimming spaces', () => {
    expect(trimName('  ' + 'ა'.repeat(71) + '  ')).toBe('ა'.repeat(70));
    expect(trimName('ა'.repeat(69) + '🚂ბ')).toBe('ა'.repeat(69) + '🚂');
    expect(trimName('  სახელი  ')).toBe('სახელი');
  });
  it('limits integer digits while preserving supported decimals and signs', () => {
    for (const [key, valid, invalid] of [
      ['kol', '-99.5', '100'], ['ves', '-9999,99', '10000'],
      ['udl', '999.5', '1000'], ['dm', '99999', '100000'], ['rod', '99', '100'],
      ['prg', '9999', '10000'], ['spec', '999', '1000'],
      ['negab', '99', '100'], ['nSlujb', '9999', '10000'],
    ]) {
      expect(field(key, valid).valid).toBe(true);
      expect(field(key, invalid).hasError('maxIntegerDigits')).toBe(true);
    }
    expect(field('prg', 'abc').valid).toBe(false);
    expect(field('ves', '0.001').valid).toBe(false);
  });
  it('validates both description alphabets and permits numbers and punctuation', () => {
    expect(field('nazGr', '4-ღერძიანი ცისტერნა (ᲒᲐᲖᲘ)').valid).toBe(true);
    expect(field('nazRus', '4-осные цистерны, объём 20').valid).toBe(true);
    for (const [key, value] of [
      ['nazGr', 'ცისტერნა А'], ['nazGr', '4-ЩДТ. ЭЙУФДТНА'],
      ['nazRus', 'цистерна ა'], ['nazRus', 'цистерна A'], ['nazRus', 'цистерна і'],
      ['nazGr', 'ა'.repeat(70) + 'A'],
    ]) {
      expect(field(key, value).hasError('descriptionLanguage')).toBe(true);
    }
  });
  it('keeps fields without required rules optional', () => {
    for (const key of ['prg', 'spec', 'negab', 'nSlujb', 'nazGr', 'nazRus'])
      expect(field(key, '').valid).toBe(true);
  });
});
