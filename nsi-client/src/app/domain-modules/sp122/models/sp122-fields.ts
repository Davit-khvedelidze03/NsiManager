import { Sp122Field } from './sp122';

/**
 * ველის ტიპი:
 *   wagon   — 8-ნიშნა ვაგონის ნომერი
 *   decimal — რიცხვი, მაქს. 2 ათწილადით
 *   integer — მთელი რიცხვი
 *   text    — ტექსტი
 */
export type FieldKind = 'wagon' | 'decimal' | 'integer' | 'numericText' | 'text';

export interface FieldDef {
  key: Sp122Field;
  label: string;
  kind: FieldKind;
  required?: boolean;
  maxLength?: number;
  maxIntegerDigits?: number;
  /** ფორმაში ორი სვეტის სიგანე */
  wide?: boolean;
}

/** ველები იმ თანმიმდევრობით, როგორც ფორმასა და ცხრილში ჩანს. */
export const SP122_FIELDS: FieldDef[] = [
  { key: 'ng', label: 'ვაგონის ნომრის ქვედა ზღვარი', kind: 'wagon', required: true, maxLength: 8 },
  { key: 'vg', label: 'ვაგონის ნომრის ზედა ზღვარი', kind: 'wagon', required: true, maxLength: 8 },
  { key: 'kol', label: 'ღერძების რაოდენობა', kind: 'numericText', required: true, maxLength: 10, maxIntegerDigits: 2 },
  { key: 'ves', label: 'ტარას წონა', kind: 'decimal', required: true, maxIntegerDigits: 4 },
  { key: 'udl', label: 'პირობითი სიგრძე', kind: 'numericText', required: true, maxLength: 10, maxIntegerDigits: 3 },
  { key: 'dm', label: 'ფიზიკური სიგრძე (მმ)', kind: 'numericText', required: true, maxLength: 10, maxIntegerDigits: 5 },
  { key: 'prg', label: 'ტვირთამწეობის ზღვარი', kind: 'integer', maxIntegerDigits: 4 },
  {
    key: 'utv',
    label: 'ვაგონის პირობითი ტიპის კოდი',
    kind: 'numericText',
    required: true,
    maxLength: 10,
  },
  { key: 'rod', label: 'ვაგონის სახეობა', kind: 'numericText', required: true, maxLength: 10, maxIntegerDigits: 2 },
  { key: 'spec', label: 'სპეციალიზაცია', kind: 'integer', maxIntegerDigits: 3 },
  { key: 'negab', label: 'არაგაბარიტულობა', kind: 'integer', maxIntegerDigits: 2 },
  { key: 'nSlujb', label: 'მომსახურების ვადა', kind: 'integer', maxIntegerDigits: 4 },
  { key: 'nazGr', label: 'დამატებითი მახასიათებელი (ქართულად)', kind: 'text', wide: true },
  { key: 'nazRus', label: 'დამატებითი მახასიათებელი (რუსულად)', kind: 'text', wide: true },
];
